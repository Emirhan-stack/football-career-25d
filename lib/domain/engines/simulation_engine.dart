import 'dart:math' as math;

import '../../core/config/game_config.dart';
import '../models/match.dart';
import '../models/player.dart';
import '../models/team.dart';

/// Deterministic/seeded 90-minute match simulator powered by the exact same
/// team strength, player ratings, tactics, form, morale, and fatigue model.
class SimulationEngine {
  final math.Random _rng;

  SimulationEngine({math.Random? random}) : _rng = random ?? math.Random();

  MatchResult simulateMatch({
    required Team homeTeam,
    required Team awayTeam,
    double homeFatigue = 0.0, // 0.0 fresh .. 0.35 exhausted
    double awayFatigue = 0.0,
  }) {
    final homeStrength =
        homeTeam.computeStrength(fatigueMultiplier: 1.0 - homeFatigue * 0.4);
    final awayStrength =
        awayTeam.computeStrength(fatigueMultiplier: 1.0 - awayFatigue * 0.4);

    final midTotal = homeStrength.midfield + awayStrength.midfield;
    final homePossShare = midTotal <= 0
        ? 0.5
        : (homeStrength.midfield / midTotal).clamp(0.32, 0.68);

    final stats = MatchStatistics(
      homePossessionTime: homePossShare * 100.0,
      awayPossessionTime: (1.0 - homePossShare) * 100.0,
    );
    final events = <MatchEvent>[];
    var homeScore = 0;
    var awayScore = 0;

    final homeFive = homeTeam.startingFive;
    final awayFive = awayTeam.startingFive;

    for (var minute = 1; minute <= GameConfig.simulatedMatchMinutes; minute++) {
      // Fatigue grows subtly in the last 25 minutes
      final lateFatigue = minute > 65 ? 0.94 : 1.0;

      final homeChanceProb = (0.055 +
              (homeStrength.attack - awayStrength.defense) * 0.0014) *
          lateFatigue *
          (0.85 + homePossShare * 0.3);
      final awayChanceProb = (0.050 +
              (awayStrength.attack - homeStrength.defense) * 0.0014) *
          lateFatigue *
          (0.85 + (1.0 - homePossShare) * 0.3);

      if (_rng.nextDouble() < homeChanceProb.clamp(0.015, 0.16)) {
        stats.homeShots += 1;
        final onTargetProb =
            (0.45 + (homeStrength.attack - awayStrength.defense) * 0.004)
                .clamp(0.28, 0.72);
        if (_rng.nextDouble() < onTargetProb) {
          stats.homeShotsOnTarget += 1;
          final goalProb =
              (0.28 + (homeStrength.attack - awayStrength.goalkeeper) * 0.006)
                  .clamp(0.12, 0.50);
          if (_rng.nextDouble() < goalProb) {
            homeScore += 1;
            final scorer = _pickScorer(homeFive);
            events.add(
              MatchEvent(
                minute: minute,
                side: MatchSide.home,
                type: MatchEventType.goal,
                playerName: scorer.name,
                description: '$minute\' — ${homeTeam.name} gol (${scorer.name})',
              ),
            );
          } else if (_rng.nextDouble() < 0.35) {
            stats.homeCorners += 1;
          }
        }
      }

      if (_rng.nextDouble() < awayChanceProb.clamp(0.015, 0.16)) {
        stats.awayShots += 1;
        final onTargetProb =
            (0.44 + (awayStrength.attack - homeStrength.defense) * 0.004)
                .clamp(0.28, 0.72);
        if (_rng.nextDouble() < onTargetProb) {
          stats.awayShotsOnTarget += 1;
          final goalProb =
              (0.27 + (awayStrength.attack - homeStrength.goalkeeper) * 0.006)
                  .clamp(0.12, 0.50);
          if (_rng.nextDouble() < goalProb) {
            awayScore += 1;
            final scorer = _pickScorer(awayFive);
            events.add(
              MatchEvent(
                minute: minute,
                side: MatchSide.away,
                type: MatchEventType.goal,
                playerName: scorer.name,
                description: '$minute\' — ${awayTeam.name} gol (${scorer.name})',
              ),
            );
          } else if (_rng.nextDouble() < 0.35) {
            stats.awayCorners += 1;
          }
        }
      }
    }

    return MatchResult(
      homeTeam: homeTeam,
      awayTeam: awayTeam,
      homeScore: homeScore,
      awayScore: awayScore,
      events: List.unmodifiable(events),
      statistics: stats,
    );
  }

  Player _pickScorer(List<Player> lineup) {
    final outfield = lineup.where((p) => !p.isGoalkeeper).toList();
    if (outfield.isEmpty) return lineup.first;

    final weights = outfield
        .map((p) => math.max(1.0, (p.shooting * 1.4 - 50).toDouble()))
        .toList();
    final total = weights.reduce((a, b) => a + b);
    var roll = _rng.nextDouble() * total;
    for (var i = 0; i < outfield.length; i++) {
      roll -= weights[i];
      if (roll <= 0) return outfield[i];
    }
    return outfield.last;
  }
}
