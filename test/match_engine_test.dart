import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:football_career_25d/career/career_manager.dart';
import 'package:football_career_25d/career/fixture_manager.dart';
import 'package:football_career_25d/core/config/game_config.dart';
import 'package:football_career_25d/core/constants/pitch_constants.dart';
import 'package:football_career_25d/core/math/iso.dart';
import 'package:football_career_25d/core/math/rng.dart';
import 'package:football_career_25d/core/math/vec2.dart';
import 'package:football_career_25d/core/storage/storage_service.dart';
import 'package:football_career_25d/data/repositories/club_repository.dart';
import 'package:football_career_25d/domain/engines/match_engine.dart';
import 'package:football_career_25d/domain/engines/simulation_engine.dart';
import 'package:football_career_25d/domain/models/match.dart';

Future<LeagueDataset> _loadSplitDataset() async {
  final repo = ClubRepository();
  return repo.parseSplitJson(
    leaguesJson: await File('assets/data/leagues.json').readAsString(),
    clubsJson: await File('assets/data/clubs.json').readAsString(),
    playersJson: await File('assets/data/players.json').readAsString(),
    tuningJson: await File('assets/data/tuning.json').readAsString(),
    narrationJson: await File('assets/data/narration_tr.json').readAsString(),
  );
}

void main() {
  test('IsoTransform groundToScreen and screenToGround round-trip error < 0.001 m', () {
    const iso = IsoTransform(
      cameraTarget: PitchConstants.center,
      viewportCenter: Offset(450, 240),
      scale: 16.0,
    );

    const samples = [
      Vec2(-20, -10),
      Vec2(0, 0),
      Vec2(20, 10),
      Vec2(-12.5, 7.8),
      Vec2(17.2, -4.4),
    ];

    for (final pt in samples) {
      final screen = iso.groundToScreen(pt);
      final recovered = iso.screenToGround(screen);
      expect((recovered - pt).length, lessThan(0.001));
    }
  });

  test('ClubRepository loads split Section 9.2 JSON assets (10 clubs, 90 players)', () async {
    final dataset = await _loadSplitDataset();
    expect(dataset.teams.length, 10);
    expect(dataset.allPlayers.length, 90);
    expect(dataset.tuning['simulation'], isNotNull);
    expect(dataset.narrationTr['goal'], isNotNull);

    for (final team in dataset.teams) {
      expect(team.startingFive.length, 5);
      expect(team.startingFive.first.isGoalkeeper, isTrue);
    }
  });

  test('Deterministic Rng produces identical MatchEngine and SimulationEngine runs', () async {
    final dataset = await _loadSplitDataset();
    final home = dataset.teams[0];
    final away = dataset.teams[1];

    final simA = SimulationEngine(seed: 999).simulateMatch(homeTeam: home, awayTeam: away, seed: 999);
    final simB = SimulationEngine(seed: 999).simulateMatch(homeTeam: home, awayTeam: away, seed: 999);

    expect(
      Rng.deriveMatchSeed(2026, 1, 1, home.id, away.id),
      Rng.deriveMatchSeed(2026, 1, 1, home.id, away.id),
    );
    expect(simA.homeScore, simB.homeScore);
    expect(simA.awayScore, simB.awayScore);
    expect(simA.statistics.homeShots, simB.statistics.homeShots);
    expect(simA.events.length, simB.events.length);

    final engA = MatchEngine.create(seed: 777);
    final stA = engA.createMatch(homeTeam: home, awayTeam: away, seed: 777);
    final engB = MatchEngine.create(seed: 777);
    final stB = engB.createMatch(homeTeam: home, awayTeam: away, seed: 777);

    for (var i = 0; i < 300; i++) {
      engA.step(stA, GameConfig.fixedDt);
      engB.step(stB, GameConfig.fixedDt);
    }
    expect(stA.ball.position, stB.ball.position);
    expect(stA.homeScore, stB.homeScore);
  });

  test('MatchEngine contextual tap rules and 45m halftime transition work cleanly', () async {
    final dataset = await _loadSplitDataset();
    final home = dataset.teams[0];
    final away = dataset.teams[1];

    final engine = MatchEngine.create(seed: 42);
    final state = engine.createMatch(homeTeam: home, awayTeam: away, seed: 42);
    expect(state.players.length, 10);

    // Advance past kickoff timer (0.85s -> ~55 ticks)
    for (var i = 0; i < 60; i++) {
      engine.step(state, GameConfig.fixedDt);
    }
    expect(state.phase, MatchPhase.playing);

    // Tap empty pitch -> move
    final selected = state.selectedPlayer;
    engine.handleFieldTap(state, const Vec2(5.0, 3.0));
    expect(selected.moveTarget, isNotNull);

    // Give ball to selected and tap opp goal -> shoot
    state.ball.ownerPlayerId = selected.player.id;
    engine.handleFieldTap(state, PitchConstants.rightGoalCenter);
    expect(state.ball.ownerPlayerId, isNull);
    expect(state.statistics.homeShots, 1);

    // Give ball to opponent and tap opp goal -> press instead of shoot
    final opp = state.players.firstWhere((p) => p.side == MatchSide.away && !p.isGoalkeeper);
    state.ball.ownerPlayerId = opp.player.id;
    engine.handleFieldTap(state, PitchConstants.rightGoalCenter);
    expect(state.selectedPlayer.isPressingGoal, isTrue);

    // Fast-forward to halftime (90s real time + stoppages)
    for (var i = 0; i < 12000; i++) {
      engine.step(state, GameConfig.fixedDt);
      if (state.phase == MatchPhase.halfTime) break;
    }
    expect(state.phase, MatchPhase.halfTime);
    expect(state.displayMinute, 45);
  });

  test('CareerManager and InMemoryStorageService handle full 18-week season and atomic backup', () async {
    final dataset = await _loadSplitDataset();
    final fixtures = FixtureManager().generateDoubleRoundRobin(
      dataset.teams.map((t) => t.id).toList(),
    );
    expect(fixtures.length, 90);

    final careerMgr = CareerManager();
    final career = careerMgr.startNewCareer(
      teams: dataset.teams,
      userClubId: dataset.teams.first.id,
    );
    for (var w = 1; w <= 18; w++) {
      careerMgr.advanceWeek(career);
    }
    expect(career.currentWeek, 19);
    final table = careerMgr.computeStandings(career.teams, career.playedResults);
    expect(table.length, 10);
    expect(table.first.played, 18);

    final storage = InMemoryStorageService();
    await storage.saveJson('career_slot1', {'version': 1, 'week': 5});
    await storage.saveJson('career_slot1', {'version': 1, 'week': 6});
    final loaded = await storage.loadJson('career_slot1');
    expect(loaded?['week'], 6);
  });
}
