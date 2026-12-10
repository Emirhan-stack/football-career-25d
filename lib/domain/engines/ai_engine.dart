import 'dart:math' as math;

import '../../core/config/game_config.dart';
import '../../core/constants/pitch_constants.dart';
import '../../core/math/vec2.dart';
import '../models/match.dart';
import '../models/team.dart';
import 'physics_engine.dart';

/// Autonomous AI for goalkeepers, off-ball teammates, and the full opposing 5v5 team.
class AiEngine {
  final PhysicsEngine _physics;
  final math.Random _rng;
  double _decisionClock = 0.0;

  AiEngine(this._physics, {math.Random? random})
      : _rng = random ?? math.Random();

  void update(MatchState state, double dt) {
    _decisionClock += dt;
    final owner = state.ballOwner;

    // 1. Goalkeepers (both sides)
    for (final p in state.players) {
      if (p.isGoalkeeper) {
        _updateGoalkeeper(state, p);
      }
    }

    // 2. Determine closest presser per side when opponent/loose ball
    final homePresser = _findClosestOutfielder(state, MatchSide.home);
    final awayPresser = _findClosestOutfielder(state, MatchSide.away);

    // 3. Outfield AI
    for (final p in state.players) {
      if (p.isGoalkeeper) continue;

      if (p.side == MatchSide.home) {
        if (p.player.id == state.selectedHomePlayerId) {
          _updateSelectedUserAssist(state, p);
        } else {
          _updateHomeTeammate(state, p, owner, homePresser);
        }
      } else {
        _updateAwayPlayer(state, p, owner, awayPresser);
      }
    }
  }

  void _updateSelectedUserAssist(MatchState state, MatchPlayerState selected) {
    final owner = state.ballOwner;
    if (selected.isPressingGoal && owner != null && owner.side == MatchSide.away) {
      selected.moveTarget = owner.position;
      if (selected.position.distanceTo(owner.position) <= GameConfig.tackleRange) {
        _physics.attemptTackle(state, selected, owner);
      }
    }
  }

  void _updateGoalkeeper(MatchState state, MatchPlayerState gk) {
    final isHome = gk.side == MatchSide.home;
    final goalX = isHome ? 1.35 : PitchConstants.length - 1.35;
    final ballXY = state.ball.position.xy;

    // If GK has the ball, distribute quickly to an open outfield teammate
    if (state.ball.ownerPlayerId == gk.player.id) {
      gk.moveTarget = Vec2(goalX, PitchConstants.halfWidth);
      if (gk.kickCooldown <= 0.0) {
        final target = _bestPassTarget(state, gk, minAdvanceX: 0.0);
        if (target != null) {
          _physics.passBall(state, gk, target);
          if (isHome) {
            state.selectedHomePlayerId = target.player.id;
          }
        }
      }
      return;
    }

    // Track ball Y clamped inside goalposts, step out slightly when ball is near box
    final distToGoal = (ballXY.x - (isHome ? 0.0 : PitchConstants.length)).abs();
    final stepOut = distToGoal < 8.0 ? 1.1 : 0.0;
    final targetX = isHome ? goalX + stepOut : goalX - stepOut;
    final targetY = ballXY.y.clamp(
      PitchConstants.goalMinY + 0.45,
      PitchConstants.goalMaxY - 0.45,
    );
    gk.moveTarget = Vec2(targetX, targetY);

    // If an opponent enters goal area with the ball, challenge
    final owner = state.ballOwner;
    if (owner != null &&
        owner.side != gk.side &&
        owner.position.distanceTo(gk.position) < 2.6) {
      gk.moveTarget = owner.position;
      _physics.attemptTackle(state, gk, owner);
    }
  }

  void _updateHomeTeammate(
    MatchState state,
    MatchPlayerState p,
    MatchPlayerState? owner,
    MatchPlayerState? closestPresser,
  ) {
    final teamHasBall = owner?.side == MatchSide.home;
    final ballXY = state.ball.position.xy;

    if (teamHasBall) {
      // Support runs ahead of ball according to 1-2-1 role
      final tacticShift = _tacticForwardBias(state.homeTeam.tactic);
      final targetX = (p.homePosition.x + (ballXY.x - PitchConstants.halfLength) * 0.45 + tacticShift)
          .clamp(4.0, PitchConstants.length - 3.5);
      final targetY = (p.homePosition.y * 0.7 + ballXY.y * 0.3)
          .clamp(2.2, PitchConstants.width - 2.2);
      p.moveTarget = Vec2(targetX, targetY);
      return;
    }

    // Ball is loose or owned by away team: closest teammate (if not user) presses lightly
    if (closestPresser?.player.id == p.player.id &&
        state.selectedPlayer.position.distanceTo(ballXY) >
            p.position.distanceTo(ballXY) + 3.0) {
      p.moveTarget = ballXY;
      if (owner != null && owner.side == MatchSide.away) {
        _physics.attemptTackle(state, p, owner);
      }
      return;
    }

    // Hold compact 1-2-1 defensive shape
    final shiftX = ((ballXY.x - PitchConstants.halfLength) * 0.35)
        .clamp(-6.5, 4.5);
    final shiftY = ((ballXY.y - PitchConstants.halfWidth) * 0.35);
    p.moveTarget = Vec2(
      (p.homePosition.x + shiftX).clamp(3.5, PitchConstants.length - 6.0),
      (p.homePosition.y + shiftY).clamp(2.0, PitchConstants.width - 2.0),
    );
  }

  void _updateAwayPlayer(
    MatchState state,
    MatchPlayerState p,
    MatchPlayerState? owner,
    MatchPlayerState? closestPresser,
  ) {
    final ballXY = state.ball.position.xy;

    // Case 1: This away player has the ball
    if (owner?.player.id == p.player.id) {
      _driveAwayBallCarrier(state, p);
      return;
    }

    // Case 2: Away teammate has the ball -> support attack toward home goal (x = 0)
    if (owner != null && owner.side == MatchSide.away) {
      final tacticShift = -_tacticForwardBias(state.awayTeam.tactic);
      final targetX = (p.homePosition.x + (ballXY.x - PitchConstants.halfLength) * 0.45 + tacticShift)
          .clamp(3.5, PitchConstants.length - 4.0);
      final spreadY = p.role == PitchRole.leftDef
          ? 5.0
          : (p.role == PitchRole.rightDef ? PitchConstants.width - 5.0 : p.homePosition.y);
      final targetY = (spreadY * 0.65 + (PitchConstants.width - ballXY.y) * 0.35)
          .clamp(2.2, PitchConstants.width - 2.2);
      p.moveTarget = Vec2(targetX, targetY);
      return;
    }

    // Case 3: Home team has ball or ball is loose -> press with closest player
    final pressAggression = state.awayTeam.tactic == TacticStyle.highPress ? 1.35 : 1.0;
    if (closestPresser?.player.id == p.player.id) {
      p.moveTarget = owner != null ? owner.position : ballXY;
      if (owner != null && owner.side == MatchSide.home) {
        _physics.attemptTackle(state, p, owner);
      }
      return;
    }

    // Other away outfielders hold 1-2-1 defensive block
    final shiftX = ((ballXY.x - PitchConstants.halfLength) * 0.38 * pressAggression)
        .clamp(-5.5, 6.5);
    final shiftY = (ballXY.y - PitchConstants.halfWidth) * 0.35;
    p.moveTarget = Vec2(
      (p.homePosition.x + shiftX).clamp(5.5, PitchConstants.length - 3.5),
      (p.homePosition.y + shiftY).clamp(2.0, PitchConstants.width - 2.0),
    );
  }

  void _driveAwayBallCarrier(MatchState state, MatchPlayerState carrier) {
    final targetGoal = PitchConstants.leftGoalCenter;
    final distToGoal = carrier.position.distanceTo(targetGoal);

    // Shoot if within realistic 5v5 range
    if (distToGoal < 13.5 && carrier.kickCooldown <= 0.0) {
      final shootChance = carrier.position.x < 9.5 ? 0.85 : 0.38;
      if ((_decisionClock * 100).floor() % 5 == 0 && _rng.nextDouble() < shootChance) {
        final cornerY = _rng.nextBool()
            ? PitchConstants.goalMinY + 0.65
            : PitchConstants.goalMaxY - 0.65;
        _physics.shootBall(state, carrier, Vec2(0.0, cornerY));
        return;
      }
    }

    // Check if pressured by home defender -> pass to open teammate further forward
    final nearestOpponent = _nearestOpponent(state, carrier);
    if (nearestOpponent != null &&
        nearestOpponent.position.distanceTo(carrier.position) < 2.9 &&
        carrier.kickCooldown <= 0.0) {
      final passTarget = _bestPassTarget(state, carrier, minAdvanceX: -1.5);
      if (passTarget != null) {
        _physics.passBall(state, carrier, passTarget);
        return;
      }
    }

    // Dribble toward goal with slight lateral weave around nearest defender
    var aim = targetGoal;
    if (nearestOpponent != null &&
        nearestOpponent.position.distanceTo(carrier.position) < 4.5) {
      final dodgeY = nearestOpponent.position.y > carrier.position.y ? -3.2 : 3.2;
      aim = Vec2(
        math.max(3.0, carrier.position.x - 5.0),
        (carrier.position.y + dodgeY).clamp(2.5, PitchConstants.width - 2.5),
      );
    }
    carrier.moveTarget = aim;
  }

  MatchPlayerState? _bestPassTarget(
    MatchState state,
    MatchPlayerState passer, {
    required double minAdvanceX,
  }) {
    final attackDir = passer.side == MatchSide.home ? 1.0 : -1.0;
    MatchPlayerState? best;
    var bestScore = -999.0;

    for (final candidate in state.players) {
      if (candidate.side != passer.side) continue;
      if (candidate.player.id == passer.player.id) continue;
      if (candidate.isGoalkeeper) continue;

      final progress = (candidate.position.x - passer.position.x) * attackDir;
      if (progress < minAdvanceX) continue;

      final nearestOpp = _nearestOpponent(state, candidate);
      final space = nearestOpp == null
          ? 8.0
          : nearestOpp.position.distanceTo(candidate.position);
      final dist = candidate.position.distanceTo(passer.position);
      final score = progress * 1.1 + space * 1.4 - dist * 0.25;
      if (score > bestScore) {
        bestScore = score;
        best = candidate;
      }
    }
    return best;
  }

  MatchPlayerState? _findClosestOutfielder(MatchState state, MatchSide side) {
    final ballXY = state.ball.position.xy;
    MatchPlayerState? closest;
    var bestDist = double.infinity;

    for (final p in state.players) {
      if (p.side != side || p.isGoalkeeper) continue;
      final d = p.position.distanceTo(ballXY);
      if (d < bestDist) {
        bestDist = d;
        closest = p;
      }
    }
    return closest;
  }

  MatchPlayerState? _nearestOpponent(MatchState state, MatchPlayerState self) {
    MatchPlayerState? closest;
    var bestDist = double.infinity;
    for (final p in state.players) {
      if (p.side == self.side) continue;
      final d = p.position.distanceTo(self.position);
      if (d < bestDist) {
        bestDist = d;
        closest = p;
      }
    }
    return closest;
  }

  double _tacticForwardBias(TacticStyle tactic) {
    return switch (tactic) {
      TacticStyle.attacking => 3.5,
      TacticStyle.highPress => 2.5,
      TacticStyle.balanced => 0.5,
      TacticStyle.counterAttack => -1.5,
      TacticStyle.defensive => -3.0,
    };
  }
}
