import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:football_career_25d/career/career_manager.dart';
import 'package:football_career_25d/career/fixture_manager.dart';
import 'package:football_career_25d/core/config/game_config.dart';
import 'package:football_career_25d/core/constants/pitch_constants.dart';
import 'package:football_career_25d/core/math/iso.dart';
import 'package:football_career_25d/core/math/rng.dart';
import 'package:football_career_25d/core/math/vec2.dart';
import 'package:football_career_25d/core/math/vec3.dart';
import 'package:football_career_25d/core/storage/storage_service.dart';
import 'package:football_career_25d/data/repositories/club_repository.dart';
import 'package:football_career_25d/domain/engines/commentary_engine.dart';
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
  test('IsoTransform broadcast & isometric30 inverses have error < 0.001 m', () {
    for (final mode in CameraPerspectiveMode.values) {
      final iso = IsoTransform(
        mode: mode,
        cameraTarget: PitchConstants.center,
        viewportCenter: const Offset(450, 240),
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

    expect(
      Rng.deriveMatchSeed(2026, 1, 1, home.id, away.id),
      Rng.deriveMatchSeed(2026, 1, 1, home.id, away.id),
    );

    final simA = SimulationEngine(seed: 999).simulateMatch(homeTeam: home, awayTeam: away, seed: 999);
    final simB = SimulationEngine(seed: 999).simulateMatch(homeTeam: home, awayTeam: away, seed: 999);
    expect(simA.homeScore, simB.homeScore);
    expect(simA.awayScore, simB.awayScore);
    expect(simA.statistics.homeShots, simB.statistics.homeShots);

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

  test('MatchEngine handles tap, swipe shoot, sprint burst, commentary, and halftime', () async {
    final dataset = await _loadSplitDataset();
    final home = dataset.teams[0];
    final away = dataset.teams[1];

    final engine = MatchEngine.create(seed: 42);
    final state = engine.createMatch(homeTeam: home, awayTeam: away, seed: 42);
    final commentary = CommentaryEngine()..reset(state);
    expect(state.players.length, 10);

    for (var i = 0; i < 60; i++) {
      engine.step(state, GameConfig.fixedDt);
    }
    expect(state.phase, MatchPhase.playing);

    // Sprint burst & thumb drag steering
    engine.triggerSprintBurst(state);
    expect(state.selectedPlayer.sprintTimer, greaterThan(0.0));
    engine.steerSelectedToward(state, const Vec2(8.0, 2.0));
    expect(state.selectedPlayer.moveTarget, const Vec2(8.0, 2.0));

    // One-touch queued shot when ball is nearby and loose
    final selected = state.selectedPlayer;
    selected.kickCooldown = 0.0;
    state.ball.ownerPlayerId = null;
    state.ball.velocity = Vec3.zero;
    state.ball.position = Vec3(selected.position.x, selected.position.y, 0.0);
    engine.handleFieldTap(state, PitchConstants.rightGoalCenter);
    expect(state.queuedShotTarget, isNotNull);
    engine.step(state, GameConfig.fixedDt);
    expect(state.statistics.homeShots, greaterThanOrEqualTo(1));

    // Swipe shoot
    state.ball.ownerPlayerId = selected.player.id;
    engine.swipeShootOrPass(
      state,
      targetWorld: PitchConstants.rightGoalCenter,
      powerRatio: 0.9,
    );
    expect(state.ball.ownerPlayerId, isNull);
    expect(state.statistics.homeShots, greaterThanOrEqualTo(2));
    expect(commentary.updateFromState(state), isNotNull);

    // Opponent goal press check
    final opp = state.players.firstWhere((p) => p.side == MatchSide.away && !p.isGoalkeeper);
    state.ball.ownerPlayerId = opp.player.id;
    engine.handleFieldTap(state, PitchConstants.rightGoalCenter);
    expect(state.selectedPlayer.isPressingGoal, isTrue);

    for (var i = 0; i < 12000; i++) {
      engine.step(state, GameConfig.fixedDt);
      if (state.phase == MatchPhase.halfTime) break;
    }
    expect(state.phase, MatchPhase.halfTime);
    expect(state.displayMinute, 45);
  });

  test('CareerManager full season, attribute boost, save/load, and season rollover', () async {
    final dataset = await _loadSplitDataset();
    final fixtures = FixtureManager().generateDoubleRoundRobin(
      dataset.teams.map((t) => t.id).toList(),
    );
    expect(fixtures.length, 90);

    final careerMgr = CareerManager();
    final storage = InMemoryStorageService();
    final career = careerMgr.startNewCareer(
      teams: dataset.teams,
      userClubId: dataset.teams.first.id,
      manager: const ManagerProfile(firstName: 'Arda', lastName: 'Kaya'),
    );

    final firstPlayerId = career.userClub.squad.first.id;
    careerMgr.autoDistributePoints(career, firstPlayerId);
    expect(career.skillPointsAvailable, 0);

    for (var w = 1; w <= 18; w++) {
      careerMgr.advanceWeek(career);
    }
    expect(career.currentWeek, 19);

    await careerMgr.saveCareer(storage, career);
    final loaded = await careerMgr.loadCareer(storage);
    expect(loaded, isNotNull);
    expect(loaded!.manager.fullName, 'Arda Kaya');
    expect(loaded.currentWeek, 19);

    final table = careerMgr.computeStandingsFromFixtures(loaded.teams, loaded.fixtures);
    expect(table.length, 10);
    expect(table.first.played, 18);

    careerMgr.startNextSeason(loaded);
    expect(loaded.season, 2);
    expect(loaded.currentWeek, 1);
  });
}
