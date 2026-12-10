import 'dart:math' as math;

import '../../core/math/rng.dart';
import '../models/match.dart';
import '../models/player.dart';
import '../models/team.dart';
import 'physics_engine.dart';

/// Deterministic 60-turn possession-chain simulator calibrated to match the
/// playable 5v5 engine and sharing [PhysicsEngine.computeSaveProbability].
class SimulationEngine {
  final Rng _rng;

  SimulationEngine({int seed = 42, Rng? rng}) : _rng = rng ?? Rng(seed);

  MatchResult simulateMatch({
    required Team homeTeam,
    required Team awayTeam,
    int? seed,
    double? homeFatigueOverride,
    double? awayFatigueOverride,
  }) {
    final rng = seed != null ? Rng(seed) : _rng;

    final homeStr = homeTeam.computeStrength(overrideFatigue: homeFatigueOverride);
    final awayStr = awayTeam.computeStrength(overrideFatigue: awayFatigueOverride);

    // Section 7.3 rock-paper-scissors subtle adjustments
    var homeMid = homeStr.midfield;
    var awayMid = awayStr.midfield;
    var homeGk = homeStr.goalkeeper;
    var awayGk = awayStr.goalkeeper;

    if (homeTeam.tactic == TacticStyle.highPress &&
        awayTeam.tactic == TacticStyle.counterAttack) {
      homeMid *= 0.98;
    }
    if (awayTeam.tactic == TacticStyle.highPress &&
        homeTeam.tactic == TacticStyle.counterAttack) {
      awayMid *= 0.98;
    }
    if (homeTeam.tactic == TacticStyle.defensive &&
        awayTeam.tactic == TacticStyle.attacking) {
      homeGk *= 1.02;
    }
    if (awayTeam.tactic == TacticStyle.defensive &&
        homeTeam.tactic == TacticStyle.attacking) {
      awayGk *= 1.02;
    }

    final stats = MatchStatistics();
    final events = <MatchEvent>[];
    var homeScore = 0;
    var awayScore = 0;
    var homeInMatchMoraleMod = 1.0;
    var awayInMatchMoraleMod = 1.0;

    final homeFive = homeTeam.startingFive;
    final awayFive = awayTeam.startingFive;

    const totalTurns = 60;
    for (var turn = 0; turn < totalTurns; turn++) {
      final baseMinute = ((turn + 0.5) * 1.5).round().clamp(1, 90);
      final isHomeTurn = _rollPossession(rng, homeMid, awayMid);

      if (isHomeTurn) {
        stats.homePossessionTime += 1.5;
        final atk = homeStr.attack * homeInMatchMoraleMod;
        final def = awayStr.defense * awayInMatchMoraleMod;
        final pChance = (0.42 * math.pow(atk / math.max(1.0, def), 0.90))
            .toDouble()
            .clamp(0.10, 0.80);

        if (rng.nextDouble() < pChance) {
          final shooter = _pickShooter(rng, homeFive);
          stats.homeShots += 1;
          stats.homePasses += 2 + rng.nextInt(3);

          final pOnTarget =
              (0.50 + (shooter.atkRating - 75.0) / 200.0).clamp(0.25, 0.75);
          if (rng.nextDouble() < pOnTarget) {
            stats.homeShotsOnTarget += 1;
            final pSave = PhysicsEngine.computeSaveProbability(
              gkRating: awayGk,
              shooterAtk: shooter.atkRating,
            );

            if (rng.nextDouble() >= pSave) {
              homeScore += 1;
              events.add(
                MatchEvent(
                  minute: baseMinute,
                  side: MatchSide.home,
                  type: MatchEventType.goal,
                  playerName: shooter.name,
                  description: "$baseMinute' — ${shooter.name} (${homeTeam.shortName}) topu ağlarla buluşturdu!",
                ),
              );
              if (baseMinute <= 20) {
                awayInMatchMoraleMod = 0.97;
              }
            } else {
              stats.awaySaves += 1;
              if (rng.nextDouble() < 0.20) {
                stats.homeCorners += 1;
              }
            }
          }
        }
      } else {
        stats.awayPossessionTime += 1.5;
        final atk = awayStr.attack * awayInMatchMoraleMod;
        final def = homeStr.defense * homeInMatchMoraleMod;
        final pChance = (0.42 * math.pow(atk / math.max(1.0, def), 0.90))
            .toDouble()
            .clamp(0.10, 0.80);

        if (rng.nextDouble() < pChance) {
          final shooter = _pickShooter(rng, awayFive);
          stats.awayShots += 1;
          stats.awayPasses += 2 + rng.nextInt(3);

          final pOnTarget =
              (0.50 + (shooter.atkRating - 75.0) / 200.0).clamp(0.25, 0.75);
          if (rng.nextDouble() < pOnTarget) {
            stats.awayShotsOnTarget += 1;
            final pSave = PhysicsEngine.computeSaveProbability(
              gkRating: homeGk,
              shooterAtk: shooter.atkRating,
            );

            if (rng.nextDouble() >= pSave) {
              awayScore += 1;
              events.add(
                MatchEvent(
                  minute: baseMinute,
                  side: MatchSide.away,
                  type: MatchEventType.goal,
                  playerName: shooter.name,
                  description: "$baseMinute' — ${shooter.name} (${awayTeam.shortName}) topu ağlarla buluşturdu!",
                ),
              );
              if (baseMinute <= 20) {
                homeInMatchMoraleMod = 0.97;
              }
            } else {
              stats.homeSaves += 1;
              if (rng.nextDouble() < 0.20) {
                stats.awayCorners += 1;
              }
            }
          }
        }
      }
    }

    events.sort((a, b) => a.minute.compareTo(b.minute));
    return MatchResult(
      homeTeam: homeTeam,
      awayTeam: awayTeam,
      homeScore: homeScore,
      awayScore: awayScore,
      events: List.unmodifiable(events),
      statistics: stats,
    );
  }

  bool _rollPossession(Rng rng, double homeMid, double awayMid) {
    final total = homeMid + awayMid;
    final pHome = total <= 0 ? 0.52 : ((homeMid / total) + 0.02).clamp(0.25, 0.75);
    return rng.nextDouble() < pHome;
  }

  /// Section 7.4 weights: forward/mid 55%, each defender 22.5%.
  Player _pickShooter(Rng rng, List<Player> five) {
    if (five.length < 5) return five.last;
    final r = rng.nextDouble();
    if (r < 0.225) return five[1]; // DEF1
    if (r < 0.450) return five[2]; // DEF2
    if (r < 0.650) return five[3]; // MID
    return five[4]; // FWD
  }
}
