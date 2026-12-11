import 'dart:math' as math;

import '../../core/config/game_config.dart';
import '../../core/constants/pitch_constants.dart';
import '../../core/math/rng.dart';
import '../../core/math/vec2.dart';
import '../models/match.dart';
import '../models/team.dart';
import 'physics_engine.dart';

class _UtilityChoice {
  final String label;
  final double utility;
  final void Function() execute;

  const _UtilityChoice(this.label, this.utility, this.execute);
}

/// 3-Layer Hierarchical AI (Section 5):
/// - Layer 1 (2 Hz): Team tactical phase w/ 0.8s hysteresis
/// - Layer 2 (5 Hz): Player role anchor & 2x2m off-ball space map
/// - Layer 3 (10 Hz / difficulty-scaled): Utility-scored actions + GK behavior
class AiEngine {
  final PhysicsEngine _physics;
  final Rng _rng;

  AiEngine(this._physics, this._rng);

  void update(MatchState state, double dt) {
    state.homePhaseHoldTimer = math.max(0.0, state.homePhaseHoldTimer - dt);
    state.awayPhaseHoldTimer = math.max(0.0, state.awayPhaseHoldTimer - dt);

    // Layer 1: Team tactical phase (2 Hz)
    if (state.tickCount % GameConfig.tacticUpdateTicks == 0) {
      _updateTeamPhase(state, MatchSide.home);
      _updateTeamPhase(state, MatchSide.away);
    }

    // Layer 2: Role positioning & 2x2m off-ball space targets (5 Hz)
    if (state.tickCount % GameConfig.roleUpdateTicks == 0) {
      _updateRoleAssignments(state);
    }

    // Goalkeepers update every frame for smooth shot tracking + reaction timer
    for (final p in state.players) {
      if (p.isGoalkeeper) {
        _updateGoalkeeper(state, p, dt);
      }
    }

    // Selected player goal-pressing chase
    final selected = state.selectedPlayer;
    final owner = state.ballOwner;
    if (selected.isPressingGoal && owner != null && owner.side == MatchSide.away) {
      selected.moveTarget = owner.position;
      if (selected.position.distanceTo(owner.position) <= GameConfig.tackleRange) {
        _physics.attemptTackle(state, selected, owner);
      }
    }

    // Layer 3: Instant action utility decisions (difficulty-scaled Hz)
    final decisionInterval = state.difficulty.decisionTickInterval;
    if (state.tickCount % decisionInterval == 0) {
      _updateOutfieldDecisions(state);
    }
  }

  void _updateTeamPhase(MatchState state, MatchSide side) {
    final owner = state.ballOwner;
    final ballX = state.ball.position.x;
    final current = side == MatchSide.home ? state.homeTacticalPhase : state.awayTacticalPhase;
    final hold = side == MatchSide.home ? state.homePhaseHoldTimer : state.awayPhaseHoldTimer;
    if (hold > 0.0) return;

    final weOwnBall = owner?.side == side;
    final inOppHalf = side == MatchSide.home ? ballX > 0.0 : ballX < 0.0;

    TeamTacticalPhase desired;
    if (weOwnBall) {
      desired = inOppHalf
          ? TeamTacticalPhase.attacking
          : TeamTacticalPhase.transitionAttack;
    } else if (owner != null) {
      desired = inOppHalf
          ? TeamTacticalPhase.transitionDefense
          : TeamTacticalPhase.defending;
    } else {
      desired = current == TeamTacticalPhase.attacking
          ? TeamTacticalPhase.transitionDefense
          : TeamTacticalPhase.defending;
    }

    if (desired != current) {
      if (side == MatchSide.home) {
        state.homeTacticalPhase = desired;
        state.homePhaseHoldTimer = 0.8;
      } else {
        state.awayTacticalPhase = desired;
        state.awayPhaseHoldTimer = 0.8;
      }
    }
  }

  void _updateRoleAssignments(MatchState state) {
    final owner = state.ballOwner;
    final ballXY = state.ball.position.xy;

    for (final p in state.players) {
      if (p.isGoalkeeper) continue;
      if (p.side == MatchSide.home && p.player.id == state.selectedHomePlayerId) {
        continue;
      }

      final team = p.side == MatchSide.home ? state.homeTeam : state.awayTeam;
      final phase = p.side == MatchSide.home
          ? state.homeTacticalPhase
          : state.awayTacticalPhase;

      // If this player owns the ball (away AI), Layer 3 handles movement
      if (owner?.player.id == p.player.id) continue;

      final anchor = _computeRoleTarget(state, p, team.tactic, phase, ballXY);
      p.aiTarget = anchor;
      p.moveTarget = anchor;
      p.aiActionLabel = phase.name;
    }
  }

  Vec2 _computeRoleTarget(
    MatchState state,
    MatchPlayerState p,
    TacticStyle tactic,
    TeamTacticalPhase phase,
    Vec2 ballXY,
  ) {
    final dir = p.side == MatchSide.home ? 1.0 : -1.0;
    final tacticShift = switch (tactic) {
      TacticStyle.attacking => 3.5,
      TacticStyle.highPress => 2.5,
      TacticStyle.balanced => 0.5,
      TacticStyle.counterAttack => -1.8,
      TacticStyle.defensive => -3.2,
    };

    final phaseShift = switch (phase) {
      TeamTacticalPhase.attacking => 4.2,
      TeamTacticalPhase.transitionAttack => 2.2,
      TeamTacticalPhase.transitionDefense => -1.5,
      TeamTacticalPhase.defending => -3.5,
    };

    var baseX = p.homeAnchor.x + (tacticShift + phaseShift) * dir;
    var baseY = p.homeAnchor.y + (ballXY.y - p.homeAnchor.y) * 0.25;

    // Make aggressive overlapping runs ahead of ball when our team owns possession
    if (p.side == MatchSide.home &&
        (phase == TeamTacticalPhase.attacking ||
            phase == TeamTacticalPhase.transitionAttack)) {
      if (p.role == PitchRole.fwd) {
        baseX = math.max(baseX, ballXY.x + 6.5);
        baseY = ballXY.y > 0 ? -4.2 : 4.2;
      } else if (p.role == PitchRole.mid) {
        baseX = math.max(baseX, ballXY.x + 3.0);
        baseY = ballXY.y > 0 ? 4.8 : -4.8;
      }
    }

    // For forward/midfielder in attack, scan local 2x2m space cells to find open lane
    if ((phase == TeamTacticalPhase.attacking || phase == TeamTacticalPhase.transitionAttack) &&
        (p.role == PitchRole.fwd || p.role == PitchRole.mid)) {
      final openSpot = _bestOpenCellNear(state, p, Vec2(baseX, baseY));
      baseX = openSpot.x;
      baseY = openSpot.y;
    }

    return Vec2(
      baseX.clamp(PitchConstants.minX + 2.5, PitchConstants.maxX - 2.5),
      baseY.clamp(PitchConstants.minY + 1.5, PitchConstants.maxY - 1.5),
    );
  }

  /// Section 5.5: lightweight 2x2m local space scoring for off-ball attacking runs.
  Vec2 _bestOpenCellNear(MatchState state, MatchPlayerState self, Vec2 center) {
    final attackDir = self.side == MatchSide.home ? 1.0 : -1.0;
    var best = center;
    var bestScore = -999.0;

    for (var dx = -2.0; dx <= 2.0; dx += 2.0) {
      for (var dy = -2.0; dy <= 2.0; dy += 2.0) {
        final cand = Vec2(
          (center.x + dx).clamp(PitchConstants.minX + 3.0, PitchConstants.maxX - 2.5),
          (center.y + dy).clamp(PitchConstants.minY + 1.5, PitchConstants.maxY - 1.5),
        );
        var minOppDist = 12.0;
        for (final other in state.players) {
          if (other.side == self.side) continue;
          minOppDist = math.min(minOppDist, other.position.distanceTo(cand));
        }
        final danger = cand.x * attackDir * 0.25;
        final score = minOppDist * 1.4 + danger;
        if (score > bestScore) {
          bestScore = score;
          best = cand;
        }
      }
    }
    return best;
  }

  void _updateGoalkeeper(MatchState state, MatchPlayerState gk, double dt) {
    final isHome = gk.side == MatchSide.home;
    final goalCenter = isHome ? PitchConstants.leftGoalCenter : PitchConstants.rightGoalCenter;
    final ballXY = state.ball.position.xy;

    // 1. Distribution after 1.5s hold (Section 5.6)
    if (state.ball.ownerPlayerId == gk.player.id) {
      gk.gkHoldTimer = math.max(0.0, gk.gkHoldTimer - dt);
      gk.moveTarget = Vec2(isHome ? PitchConstants.minX + 1.5 : PitchConstants.maxX - 1.5, 0.0);
      gk.aiActionLabel = 'top dağıtıyor';
      if (gk.gkHoldTimer <= 0.0 && gk.kickCooldown <= 0.0) {
        final target = _bestOpenTeammate(state, gk);
        if (target != null) {
          _physics.passBall(state, gk, target);
          if (isHome) {
            state.selectedHomePlayerId = target.player.id;
          }
        }
      }
      return;
    }

    // 2. React to incoming shot after reaction delay = 0.35 - reflex * 0.002
    final ballVel2 = Vec2(state.ball.velocity.x, state.ball.velocity.y);
    final movingTowardGoal = isHome ? ballVel2.x < -7.5 : ballVel2.x > 7.5;
    if (movingTowardGoal && ballXY.distanceTo(goalCenter) < 16.0) {
      if (gk.gkReactionTimer <= 0.0) {
        final reflex = gk.player.gk?.reflexes ?? gk.player.overall;
        gk.gkReactionTimer = (0.35 - reflex * 0.002 + state.difficulty.reactionDelaySeconds)
            .clamp(0.02, 0.50);
      } else {
        gk.gkReactionTimer = math.max(0.0, gk.gkReactionTimer - dt);
      }

      if (gk.gkReactionTimer <= 0.05 && ballVel2.x.abs() > 0.5) {
        final t = (gk.position.x - ballXY.x) / ballVel2.x;
        if (t > 0 && t < 1.2) {
          final interceptY = (ballXY.y + ballVel2.y * t).clamp(
            PitchConstants.goalMinY - 0.3,
            PitchConstants.goalMaxY + 0.3,
          );
          gk.moveTarget = Vec2(gk.position.x, interceptY);
          gk.aiActionLabel = 'şut karşılıyor';
          return;
        }
      }
    } else {
      gk.gkReactionTimer = 0.0;
    }

    // 3. Bisector positioning up to 3m in front of goal center (Section 5.6)
    final toBall = ballXY - goalCenter;
    final dist = toBall.length;
    final stepOut = dist < 14.0 ? (2.8 - (dist / 14.0) * 1.4).clamp(1.1, 3.0) : 1.1;
    final dir = dist > 0.1 ? toBall / dist : Vec2(isHome ? 1 : -1, 0);
    final pos = goalCenter + dir * stepOut;
    gk.moveTarget = Vec2(
      pos.x.clamp(PitchConstants.minX + 0.7, PitchConstants.maxX - 0.7),
      pos.y.clamp(PitchConstants.goalMinY - 0.3, PitchConstants.goalMaxY + 0.3),
    );
    gk.aiActionLabel = 'açı kapatıyor';

    // Challenge loose/carried ball inside 6m arc
    final owner = state.ballOwner;
    if (owner != null &&
        owner.side != gk.side &&
        owner.position.distanceTo(goalCenter) < PitchConstants.penaltyArcRadius * 0.75) {
      gk.moveTarget = owner.position;
      _physics.attemptTackle(state, gk, owner);
    }
  }

  void _updateOutfieldDecisions(MatchState state) {
    final owner = state.ballOwner;
    final ballXY = state.ball.position.xy;

    // Away AI ball carrier uses Section 5.4 utility scoring U(a)
    if (owner != null && owner.side == MatchSide.away && !owner.isGoalkeeper) {
      _scoreAndExecuteCarrierAction(state, owner);
    }

    // Pressers for both sides (only non-selected home players + away players)
    final awayPresser = _closestOutfielder(state, MatchSide.away, ballXY);
    if (awayPresser != null && owner?.side != MatchSide.away) {
      awayPresser.moveTarget = owner != null ? owner.position : ballXY;
      awayPresser.aiActionLabel = 'baskı';
      if (owner != null && owner.side == MatchSide.home) {
        _physics.attemptTackle(state, awayPresser, owner);
      }
    }

    final homePresser = _closestOutfielder(
      state,
      MatchSide.home,
      ballXY,
      excludeId: state.selectedHomePlayerId,
    );
    if (homePresser != null &&
        owner?.side != MatchSide.home &&
        state.selectedPlayer.position.distanceTo(ballXY) >
            homePresser.position.distanceTo(ballXY) + 2.8) {
      homePresser.moveTarget = owner != null ? owner.position : ballXY;
      homePresser.aiActionLabel = 'destek baskı';
      if (owner != null && owner.side == MatchSide.away) {
        _physics.attemptTackle(state, homePresser, owner);
      }
    }
  }

  /// Section 5.4: U(a) = w_g*G(a) + w_s*S(a) - w_r*R(a) + w_t*T(a)
  void _scoreAndExecuteCarrierAction(MatchState state, MatchPlayerState carrier) {
    if (carrier.kickCooldown > 0.0) {
      carrier.moveTarget = PitchConstants.leftGoalCenter;
      return;
    }

    final tactic = state.awayTeam.tactic;
    final wg = tactic == TacticStyle.attacking ? 1.45 : 1.25;
    final ws = tactic == TacticStyle.counterAttack ? 1.30 : 1.00;
    final wr = tactic == TacticStyle.defensive ? 1.25 : 0.90;
    const wt = 0.80;

    final choices = <_UtilityChoice>[];
    const targetGoal = PitchConstants.leftGoalCenter;
    final distToGoal = carrier.position.distanceTo(targetGoal);

    // Option 1: Shoot
    if (distToGoal < 16.0) {
      final angleQuality = 1.0 - (carrier.position.y.abs() / 10.0).clamp(0.0, 0.7);
      final g = ((16.0 - distToGoal) / 16.0) * angleQuality * 1.4;
      const s = 0.4;
      final r = (distToGoal / 20.0) * 0.6;
      final t = tactic == TacticStyle.attacking ? 0.35 : 0.1;
      final u = wg * g + ws * s - wr * r + wt * t;

      final aimY = _rng.nextBool()
          ? PitchConstants.goalMinY + 0.4
          : PitchConstants.goalMaxY - 0.4;
      choices.add(
        _UtilityChoice('şut', u, () {
          _physics.shootBall(state, carrier, Vec2(PitchConstants.minX, aimY));
        }),
      );
    }

    // Option 2: Pass to each outfield teammate
    for (final mate in state.players) {
      if (mate.side != MatchSide.away ||
          mate.isGoalkeeper ||
          mate.player.id == carrier.player.id) {
        continue;
      }
      final advance = (carrier.position.x - mate.position.x) / 20.0; // + is toward home goal
      final mateGoalDist = mate.position.distanceTo(targetGoal);
      final g = (1.0 - (mateGoalDist / 28.0).clamp(0.0, 1.0)) * 0.75;
      final s = advance.clamp(-0.3, 1.0);
      final laneRisk = _laneInterceptionRisk(state, carrier.position, mate.position, MatchSide.away);
      final t = tactic == TacticStyle.highPress ? 0.2 : 0.15;
      final u = wg * g + ws * s - wr * laneRisk + wt * t;

      choices.add(
        _UtilityChoice('pas->${mate.player.name.split(" ").last}', u, () {
          _physics.passBall(state, carrier, mate);
        }),
      );
    }

    // Option 3: Dribble forward
    final nearestOpp = _nearestOpponent(state, carrier);
    final oppDist = nearestOpp == null ? 10.0 : nearestOpp.position.distanceTo(carrier.position);
    final dribbleRisk = oppDist < 2.2 ? 0.95 : 0.25;
    final dribbleGain = (1.0 - (distToGoal / 35.0).clamp(0.0, 1.0)) * 0.7;
    final dribbleU = wg * dribbleGain + ws * 0.65 - wr * dribbleRisk + wt * 0.2;

    choices.add(
      _UtilityChoice('dripling', dribbleU, () {
        var aim = targetGoal;
        if (nearestOpp != null && oppDist < 3.6) {
          final dodgeY = nearestOpp.position.y > carrier.position.y ? -2.8 : 2.8;
          aim = Vec2(
            math.max(PitchConstants.minX + 2.0, carrier.position.x - 4.5),
            (carrier.position.y + dodgeY).clamp(PitchConstants.minY + 1.5, PitchConstants.maxY - 1.5),
          );
        }
        carrier.moveTarget = aim;
      }),
    );

    choices.sort((a, b) => b.utility.compareTo(a.utility));
    final best = choices.first;

    // Difficulty noise (Section 5.7): pick runner-up occasionally on lower difficulties
    var chosen = best;
    if (choices.length > 1 && _rng.nextDouble() < state.difficulty.errorNoise) {
      chosen = choices[1];
    }

    carrier.aiActionLabel = chosen.label;
    carrier.aiUtilityScore = chosen.utility;
    chosen.execute();
  }

  double _laneInterceptionRisk(
    MatchState state,
    Vec2 from,
    Vec2 to,
    MatchSide passingSide,
  ) {
    final seg = to - from;
    final len = seg.length;
    if (len < 0.5) return 0.1;
    final dir = seg / len;
    var maxRisk = 0.15;

    for (final opp in state.players) {
      if (opp.side == passingSide) continue;
      final proj = (opp.position - from).dot(dir);
      if (proj > 0.4 && proj < len - 0.3) {
        final perp = (opp.position - (from + dir * proj)).length;
        if (perp < 1.6) {
          maxRisk = math.max(maxRisk, (1.6 - perp) * 0.65);
        }
      }
    }
    return maxRisk;
  }

  MatchPlayerState? _bestOpenTeammate(MatchState state, MatchPlayerState gk) {
    MatchPlayerState? best;
    var bestScore = -999.0;
    for (final p in state.players) {
      if (p.side != gk.side || p.isGoalkeeper) continue;
      final opp = _nearestOpponent(state, p);
      final space = opp == null ? 10.0 : opp.position.distanceTo(p.position);
      final score = space * 1.4 - p.position.distanceTo(gk.position) * 0.15;
      if (score > bestScore) {
        bestScore = score;
        best = p;
      }
    }
    return best;
  }

  MatchPlayerState? _closestOutfielder(
    MatchState state,
    MatchSide side,
    Vec2 point, {
    String? excludeId,
  }) {
    MatchPlayerState? best;
    var bestDist = double.infinity;
    for (final p in state.players) {
      if (p.side != side || p.isGoalkeeper || p.player.id == excludeId) continue;
      final d = p.position.distanceTo(point);
      if (d < bestDist) {
        bestDist = d;
        best = p;
      }
    }
    return best;
  }

  MatchPlayerState? _nearestOpponent(MatchState state, MatchPlayerState self) {
    MatchPlayerState? best;
    var bestDist = double.infinity;
    for (final p in state.players) {
      if (p.side == self.side) continue;
      final d = p.position.distanceTo(self.position);
      if (d < bestDist) {
        bestDist = d;
        best = p;
      }
    }
    return best;
  }
}
