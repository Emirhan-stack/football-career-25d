import 'dart:math' as math;

import '../../core/config/game_config.dart';
import '../../core/constants/pitch_constants.dart';
import '../../core/math/vec2.dart';
import '../models/match.dart';
import 'physics_engine.dart';

enum _BallContext {
  withMe,
  withTeammate,
  withOpponent,
  loose,
}

enum _TapTargetKind {
  oppGoal,
  ownGoal,
  self,
  teammate,
  opponent,
  emptyPitch,
}

/// Section 4 contextual touch decision table: maps screen->pitch coordinates
/// + current match state into player commands with <50ms visual feedback.
class ControlResolver {
  final PhysicsEngine _physics;

  ControlResolver(this._physics);

  void resolveFieldTap(MatchState state, Vec2 worldPos) {
    if (state.phase == MatchPhase.halfTime || state.phase == MatchPhase.fullTime) {
      return;
    }

    // Section 4.5: double-tap debounce (150ms) - latest wins, cancel old move target
    final isRapidTap =
        (state.elapsedSeconds - state.lastTapClockSeconds) < GameConfig.doubleTapWindowSeconds;
    state.lastTapClockSeconds = state.elapsedSeconds;

    final clamped = Vec2(
      worldPos.x.clamp(PitchConstants.minX + 0.25, PitchConstants.maxX - 0.25),
      worldPos.y.clamp(PitchConstants.minY + 0.25, PitchConstants.maxY - 0.25),
    );

    // Dead-ball kick-in / corner / goal-kick / kickoff tap execution (Section 4.5)
    if (state.phase == MatchPhase.kickIn ||
        state.phase == MatchPhase.corner ||
        state.phase == MatchPhase.goalKick) {
      if (state.restartSide == MatchSide.home) {
        _executeRestartTap(state, clamped);
      }
      return;
    }

    final selected = state.selectedPlayer;
    if (isRapidTap) {
      selected.moveTarget = null;
    }
    selected.holdPosition = false;

    final owner = state.ballOwner;
    final context = _classifyBallContext(selected, owner);
    final (targetKind, targetPlayer) = _classifyTarget(state, selected, clamped);

    switch ((targetKind, context)) {
      // 1. Empty pitch
      case (_TapTargetKind.emptyPitch, _BallContext.withMe):
        selected.moveTarget = clamped;
        selected.isPressingGoal = false;
        _addFeedback(state, clamped, TapFeedbackKind.moveRing);

      case (_TapTargetKind.emptyPitch, _BallContext.withTeammate):
        selected.moveTarget = clamped;
        selected.isPressingGoal = false;
        _addFeedback(state, clamped, TapFeedbackKind.moveRing);

      case (_TapTargetKind.emptyPitch, _BallContext.withOpponent):
        selected.moveTarget = clamped;
        selected.isPressingGoal = false;
        _addFeedback(state, clamped, TapFeedbackKind.moveRing);

      case (_TapTargetKind.emptyPitch, _BallContext.loose):
        selected.moveTarget = clamped;
        selected.isPressingGoal = false;
        _addFeedback(state, clamped, TapFeedbackKind.moveRing);

      // 2. Teammate tapped
      case (_TapTargetKind.teammate, _BallContext.withMe):
        if (targetPlayer != null) {
          _physics.passBall(state, selected, targetPlayer);
          _addFeedback(state, targetPlayer.position, TapFeedbackKind.passHighlight);
          if (_canManuallySelect(targetPlayer)) {
            state.selectedHomePlayerId = targetPlayer.player.id;
            state.selectionLockTimer = GameConfig.selectionLockSeconds;
          }
        }

      case (_TapTargetKind.teammate, _BallContext.loose):
        if (targetPlayer != null) {
          if (selected.position.distanceTo(state.ball.position.xy) <= 3.5) {
            selected.moveTarget = state.ball.position.xy;
            state.queuedPassTargetId = targetPlayer.player.id;
            state.queuedShotTarget = null;
            state.queuedActionTimer = 0.85;
            _addFeedback(state, targetPlayer.position, TapFeedbackKind.passHighlight);
          } else if (_canManuallySelect(targetPlayer)) {
            state.selectedHomePlayerId = targetPlayer.player.id;
            state.selectionLockTimer = GameConfig.selectionLockSeconds;
            _addFeedback(state, targetPlayer.position, TapFeedbackKind.passHighlight);
          }
        }

      case (_TapTargetKind.teammate, _):
        if (targetPlayer != null && _canManuallySelect(targetPlayer)) {
          state.selectedHomePlayerId = targetPlayer.player.id;
          state.selectionLockTimer = GameConfig.selectionLockSeconds;
          _addFeedback(state, targetPlayer.position, TapFeedbackKind.passHighlight);
        }

      // 3. Opponent goal tapped
      case (_TapTargetKind.oppGoal, _BallContext.withMe):
        final aimY = clamped.y.clamp(
          PitchConstants.goalMinY + 0.25,
          PitchConstants.goalMaxY - 0.25,
        );
        final aimPoint = Vec2(PitchConstants.maxX, aimY);
        _physics.shootBall(state, selected, aimPoint);
        _addFeedback(state, aimPoint, TapFeedbackKind.goalFlash);

      case (_TapTargetKind.oppGoal, _BallContext.withTeammate):
        selected.moveTarget = Vec2(
          PitchConstants.maxX - 4.5,
          clamped.y.clamp(-4.0, 4.0),
        );
        selected.isPressingGoal = false;
        _addFeedback(state, PitchConstants.rightGoalCenter, TapFeedbackKind.goalFlash);

      case (_TapTargetKind.oppGoal, _BallContext.withOpponent):
        selected.moveTarget = clamped;
        selected.isPressingGoal = true;
        _addFeedback(state, PitchConstants.rightGoalCenter, TapFeedbackKind.tackleRing);

      case (_TapTargetKind.oppGoal, _BallContext.loose):
        final aimY = clamped.y.clamp(
          PitchConstants.goalMinY + 0.25,
          PitchConstants.goalMaxY - 0.25,
        );
        final aimPoint = Vec2(PitchConstants.maxX, aimY);
        selected.moveTarget = state.ball.position.xy;
        selected.isPressingGoal = false;
        if (selected.position.distanceTo(state.ball.position.xy) <= 4.0) {
          state.queuedShotTarget = aimPoint;
          state.queuedPassTargetId = null;
          state.queuedActionTimer = 0.85;
          _addFeedback(state, aimPoint, TapFeedbackKind.goalFlash);
        } else {
          _addFeedback(state, state.ball.position.xy, TapFeedbackKind.moveRing);
        }

      // 4. Opponent tapped
      case (_TapTargetKind.opponent, _BallContext.withMe):
        // Short dribble dodge past opponent
        if (targetPlayer != null) {
          final dodgeY = targetPlayer.position.y > selected.position.y ? -2.2 : 2.2;
          final dodgeTarget = Vec2(
            math.min(PitchConstants.maxX - 1.5, selected.position.x + 3.2),
            (selected.position.y + dodgeY).clamp(PitchConstants.minY + 1.0, PitchConstants.maxY - 1.0),
          );
          selected.moveTarget = dodgeTarget;
          _addFeedback(state, dodgeTarget, TapFeedbackKind.moveRing);
        }

      case (_TapTargetKind.opponent, _BallContext.withOpponent):
        if (targetPlayer != null) {
          selected.moveTarget = targetPlayer.position;
          selected.isPressingGoal = false;
          _physics.attemptTackle(state, selected, targetPlayer);
          _addFeedback(state, targetPlayer.position, TapFeedbackKind.tackleRing);
        }

      case (_TapTargetKind.opponent, _):
        if (targetPlayer != null) {
          selected.moveTarget = targetPlayer.position;
          _addFeedback(state, targetPlayer.position, TapFeedbackKind.tackleRing);
        }

      // 5. Own goal tapped
      case (_TapTargetKind.ownGoal, _BallContext.withMe):
        final gk = state.players.firstWhere((p) => p.side == MatchSide.home && p.isGoalkeeper);
        _physics.passBall(state, selected, gk);
        _addFeedback(state, gk.position, TapFeedbackKind.passHighlight);

      case (_TapTargetKind.ownGoal, _):
        final blockPoint = Vec2(
          PitchConstants.minX + 3.8,
          clamped.y.clamp(-3.5, 3.5),
        );
        selected.moveTarget = blockPoint;
        selected.isPressingGoal = false;
        _addFeedback(state, blockPoint, TapFeedbackKind.moveRing);

      // 6. Self tapped
      case (_TapTargetKind.self, _BallContext.withMe):
        selected.moveTarget = null;
        selected.holdPosition = true;
        _addFeedback(state, selected.position, TapFeedbackKind.passHighlight);

      case (_TapTargetKind.self, _):
        // Switch to next closest home outfielder to the ball
        final next = _nextOutfielderNearBall(state, excludeId: selected.player.id);
        if (next != null) {
          state.selectedHomePlayerId = next.player.id;
          state.selectionLockTimer = GameConfig.selectionLockSeconds;
          _addFeedback(state, next.position, TapFeedbackKind.passHighlight);
        }
    }
  }

  void _executeRestartTap(MatchState state, Vec2 worldPos) {
    final taker = state.ballOwner ??
        state.players.firstWhere((p) => p.side == MatchSide.home && !p.isGoalkeeper);
    final tappedTeammate = _nearestPlayer(
      state.players.where((p) => p.side == MatchSide.home && p.player.id != taker.player.id),
      worldPos,
      GameConfig.tapPlayerHitRadius * 1.4,
    );

    if (tappedTeammate != null) {
      _physics.passBall(state, taker, tappedTeammate);
      if (_canManuallySelect(tappedTeammate)) {
        state.selectedHomePlayerId = tappedTeammate.player.id;
      }
      _addFeedback(state, tappedTeammate.position, TapFeedbackKind.passHighlight);
    } else {
      _physics.passBallToPoint(state, taker, worldPos);
      _addFeedback(state, worldPos, TapFeedbackKind.moveRing);
    }

    state.phase = MatchPhase.playing;
    state.statusBanner = null;
  }

  _BallContext _classifyBallContext(
    MatchPlayerState selected,
    MatchPlayerState? owner,
  ) {
    if (owner == null) return _BallContext.loose;
    if (owner.player.id == selected.player.id) return _BallContext.withMe;
    if (owner.side == MatchSide.home) return _BallContext.withTeammate;
    return _BallContext.withOpponent;
  }

  (_TapTargetKind, MatchPlayerState?) _classifyTarget(
    MatchState state,
    MatchPlayerState selected,
    Vec2 worldPos,
  ) {
    // Priority 1: Goal mouths
    if (worldPos.distanceTo(PitchConstants.rightGoalCenter) <= GameConfig.tapGoalHitRadius ||
        (worldPos.x >= PitchConstants.maxX - 2.2 &&
            worldPos.y.abs() <= PitchConstants.goalHalfWidth + 1.2)) {
      return (_TapTargetKind.oppGoal, null);
    }
    if (worldPos.distanceTo(PitchConstants.leftGoalCenter) <= GameConfig.tapGoalHitRadius ||
        (worldPos.x <= PitchConstants.minX + 2.2 &&
            worldPos.y.abs() <= PitchConstants.goalHalfWidth + 1.2)) {
      return (_TapTargetKind.ownGoal, null);
    }

    // Priority 2: Closest player within 1.25m generous touch hitbox
    final nearest = _nearestPlayer(
      state.players,
      worldPos,
      GameConfig.tapPlayerHitRadius,
    );

    if (nearest != null) {
      if (nearest.player.id == selected.player.id) {
        return (_TapTargetKind.self, nearest);
      }
      if (nearest.side == MatchSide.home) {
        return (_TapTargetKind.teammate, nearest);
      }
      return (_TapTargetKind.opponent, nearest);
    }

    // Priority 3: Empty pitch
    return (_TapTargetKind.emptyPitch, null);
  }

  bool _canManuallySelect(MatchPlayerState player) {
    if (!player.isGoalkeeper) return true;
    // Section 4.5: GK is only selectable when outside 6m penalty arc
    return player.position.distanceTo(PitchConstants.leftGoalCenter) >
        PitchConstants.penaltyArcRadius;
  }

  MatchPlayerState? _nearestPlayer(
    Iterable<MatchPlayerState> candidates,
    Vec2 pt,
    double maxRadius,
  ) {
    MatchPlayerState? best;
    var bestDist = maxRadius;
    for (final p in candidates) {
      final d = p.position.distanceTo(pt);
      if (d <= bestDist) {
        bestDist = d;
        best = p;
      }
    }
    return best;
  }

  MatchPlayerState? _nextOutfielderNearBall(
    MatchState state, {
    required String excludeId,
  }) {
    final ballXY = state.ball.position.xy;
    MatchPlayerState? best;
    var bestDist = double.infinity;
    for (final p in state.players) {
      if (p.side != MatchSide.home || p.isGoalkeeper || p.player.id == excludeId) {
        continue;
      }
      final d = p.position.distanceTo(ballXY);
      if (d < bestDist) {
        bestDist = d;
        best = p;
      }
    }
    return best;
  }

  void _addFeedback(MatchState state, Vec2 pos, TapFeedbackKind kind) {
    state.tapFeedbacks.add(TapFeedback(worldPos: pos, kind: kind));
    if (state.tapFeedbacks.length > 6) {
      state.tapFeedbacks.removeAt(0);
    }
  }
}
