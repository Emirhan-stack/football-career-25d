import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';

import 'package:football_career_25d/career/fixture_manager.dart';
import 'package:football_career_25d/core/constants/pitch_constants.dart';
import 'package:football_career_25d/core/math/isometric_projection.dart';
import 'package:football_career_25d/core/math/vec2.dart';
import 'package:football_career_25d/data/repositories/club_repository.dart';
import 'package:football_career_25d/domain/engines/match_engine.dart';
import 'package:football_career_25d/domain/engines/simulation_engine.dart';
import 'package:football_career_25d/domain/models/match.dart';

void main() {
  test('IsometricProjection groundToScreen and screenToGround are exact inverses', () {
    const proj = IsometricProjection(
      cameraTarget: PitchConstants.center,
      viewportCenter: Offset(450, 240),
      zoom: 16.0,
    );

    const samples = [
      Vec2(0, 0),
      Vec2(20, 12),
      Vec2(40, 24),
      Vec2(12.5, 17.8),
      Vec2(37.2, 10.4),
    ];

    for (final pt in samples) {
      final screen = proj.groundToScreen(pt);
      final recovered = proj.screenToGround(screen);
      expect(recovered.x, closeTo(pt.x, 1e-6));
      expect(recovered.y, closeTo(pt.y, 1e-6));
    }
  });

  test('ClubRepository loads 10 clubs and 90 players from assets/data/league_data.json', () async {
    final jsonString = await File('assets/data/league_data.json').readAsString();
    final repo = ClubRepository();
    final dataset = repo.parseJsonString(jsonString);

    expect(dataset.teams.length, 10);
    final totalPlayers = dataset.teams.fold<int>(0, (sum, t) => sum + t.squad.length);
    expect(totalPlayers, 90);

    for (final team in dataset.teams) {
      expect(team.startingFive.length, 5);
      expect(team.startingFive.first.isGoalkeeper, isTrue);
    }
  });

  test('MatchEngine spawns 10 players and handles move, pass, shoot, and press taps', () async {
    final jsonString = await File('assets/data/league_data.json').readAsString();
    final dataset = ClubRepository().parseJsonString(jsonString);
    final home = dataset.teams[0];
    final away = dataset.teams[1];

    final engine = MatchEngine.create(random: math.Random(42));
    final state = engine.createMatch(homeTeam: home, awayTeam: away);

    expect(state.players.length, 10);

    // Advance past kickoff timer
    for (var i = 0; i < 60; i++) {
      engine.update(state, 1 / 60);
    }
    expect(state.phase, MatchPhase.playing);

    // Tap empty pitch to move selected player
    final selected = state.selectedPlayer;
    engine.handleFieldTap(state, const Vec2(25.0, 15.0));
    expect(selected.moveTarget, isNotNull);

    // Give ball to selected player and tap goal -> shoot
    state.ball.ownerPlayerId = selected.player.id;
    engine.handleFieldTap(state, PitchConstants.rightGoalCenter);
    expect(state.ball.ownerPlayerId, isNull);
    expect(state.statistics.homeShots, 1);

    // Give ball to opponent and tap away goal -> press instead of shooting
    final opponent = state.players.firstWhere((p) => p.side == MatchSide.away && !p.isGoalkeeper);
    state.ball.ownerPlayerId = opponent.player.id;
    engine.handleFieldTap(state, PitchConstants.rightGoalCenter);
    expect(state.selectedPlayer.isPressingGoal, isTrue);
  });

  test('SimulationEngine and FixtureManager produce consistent 18-week season data', () async {
    final jsonString = await File('assets/data/league_data.json').readAsString();
    final dataset = ClubRepository().parseJsonString(jsonString);

    final fixtures = FixtureManager().generateDoubleRoundRobin(
      dataset.teams.map((t) => t.id).toList(),
    );
    expect(fixtures.length, 90); // 10 teams * 9 opponents * 2 legs / 2 = 90 fixtures

    final simulator = SimulationEngine(random: math.Random(7));
    final result = simulator.simulateMatch(
      homeTeam: dataset.teams[0],
      awayTeam: dataset.teams[1],
    );
    expect(result.homeScore, greaterThanOrEqualTo(0));
    expect(result.awayScore, greaterThanOrEqualTo(0));
    expect(
      result.statistics.homePossessionPercent + result.statistics.awayPossessionPercent,
      100,
    );
  });
}
