import 'dart:math' as math;

import '../../core/config/game_config.dart';
import '../../core/constants/pitch_constants.dart';
import '../../core/math/vec2.dart';
import '../../core/math/vec3.dart';
import '../models/match.dart';
import '../models/team.dart';
import 'ai_engine.dart';
import 'physics_engine.dart';

/// Pure Dart 5v5 playable match coordinator (no Flutter UI dependencies).
class MatchEngine {
  final PhysicsEngine _physics;
  final AiEngine _ai;

  MatchEngine({PhysicsEngine? physics, AiEngine? ai})
      : _physics = physics ?? PhysicsEngine(),
        _ai = ai ?? AiEngine(physics ?? PhysicsEngine());

  factory MatchEngine.create({math.Random? random}) {
    final physics = PhysicsEngine(random: random);
    final ai = AiEngine(physics, random: random);
    return MatchEngine(physics: physics, ai: ai);
  }

  /// Creates an initial 5v5 1-2-1 match state.
  MatchState createMatch({
    required Team homeTeam,
    required Team awayTeam,
    double durationSeconds = 120.0,
  }) {
    final players = <MatchPlayerState>[
      ..._spawnFormation(homeTeam, MatchSide.home),
      ..._spawnFormation(awayTeam, MatchSide.away),
    ];

    final initialSelected = players.firstWhere(
      (p) => p.side == MatchSide.home && p.role == PitchRole.fwd,
      orElse: () => players.firstWhere((p) => p.side == MatchSide.home && !p.isGoalkeeper),
    );

    final state = MatchState(
      homeTeam: homeTeam,
      awayTeam: awayTeam,
      durationSeconds: durationSeconds,
      players: players,
      ball: BallState(position: Vec3(PitchConstants.halfLength, PitchConstants.halfWidth, 0.0)),
      selectedHomePlayerId: initialSelected.player.id,
      phase: MatchPhase.kickoff,
      phaseTimerSeconds: 0.9,
      statusBanner: '${homeTeam.shortName} vs ${awayTeam.shortName}',
    );

    _resetPositionsForKickoff(state, MatchSide.home);
    return state;
  }

  List<MatchPlayerState> _spawnFormation(Team team, MatchSide side) {
    final five = team.startingFive;
    final roles = [
      PitchRole.gk,
      PitchRole.leftDef,
      PitchRole.rightDef,
      PitchRole.mid,
      PitchRole.fwd,
    ];

    final anchors = side == MatchSide.home
        ? const [
            Vec2(1.5, PitchConstants.halfWidth),
            Vec2(8.5, PitchConstants.halfWidth - 5.2),
            Vec2(8.5, PitchConstants.halfWidth + 5.2),
            Vec2(14.0, PitchConstants.halfWidth),
            Vec2(18.5, PitchConstants.halfWidth),
          ]
        : const [
            Vec2(PitchConstants.length - 1.5, PitchConstants.halfWidth),
            Vec2(PitchConstants.length - 8.5, PitchConstants.halfWidth - 5.2),
            Vec2(PitchConstants.length - 8.5, PitchConstants.halfWidth + 5.2),
            Vec2(PitchConstants.length - 14.0, PitchConstants.halfWidth),
            Vec2(PitchConstants.length - 18.5, PitchConstants.halfWidth),
          ];

    final result = <MatchPlayerState>[];
    for (var i = 0; i < five.length && i < 5; i++) {
      result.add(
        MatchPlayerState(
          player: five[i],
          side: side,
          role: roles[i],
          homePosition: anchors[i],
          position: anchors[i],
        ),
      );
    }
    return result;
  }

  void _resetPositionsForKickoff(MatchState state, MatchSide kickoffSide) {
    for (final p in state.players) {
      if (p.role == PitchRole.fwd) {
        final offsetX = p.side == kickoffSide ? 0.6 : 3.8;
        final x = p.side == MatchSide.home
            ? PitchConstants.halfLength - offsetX
            : PitchConstants.halfLength + offsetX;
        p.position = Vec2(x, PitchConstants.halfWidth);
      } else {
        p.position = p.homePosition;
      }
      p.velocity = Vec2.zero;
      p.moveTarget = null;
      p.isPressingGoal = false;
      p.kickCooldown = 0.2;
    }

    state.ball.position = Vec3(PitchConstants.halfLength, PitchConstants.halfWidth, 0.0);
    state.ball.velocity = Vec3.zero;
    state.ball.ownerPlayerId = null;

    final kickoffFwd = state.players.firstWhere(
      (p) => p.side == kickoffSide && p.role == PitchRole.fwd,
      orElse: () => state.players.first,
    );
    if (kickoffSide == MatchSide.home) {
      state.selectedHomePlayerId = kickoffFwd.player.id;
    }
  }

  /// Advances the playable match by [dt] seconds.
  void update(MatchState state, double dt) {
    if (state.phase == MatchPhase.fullTime) return;

    final safeDt = dt.clamp(0.0, 0.05);

    if (state.phase == MatchPhase.kickoff) {
      state.phaseTimerSeconds -= safeDt;
      if (state.phaseTimerSeconds <= 0.0) {
        state.phase = MatchPhase.playing;
        state.statusBanner = null;
      }
      return;
    }

    if (state.phase == MatchPhase.goalScored) {
      state.phaseTimerSeconds -= safeDt;
      _physics.stepBall(state, safeDt);
      if (state.phaseTimerSeconds <= 0.0) {
        final nextKickoff = state.lastScoringSide == MatchSide.home
            ? MatchSide.away
            : MatchSide.home;
        _resetPositionsForKickoff(state, nextKickoff);
        state.phase = MatchPhase.kickoff;
        state.phaseTimerSeconds = 0.8;
        state.statusBanner = 'Santra';
      }
      return;
    }

    // Playing phase
    state.elapsedSeconds += safeDt;
    if (state.elapsedSeconds >= state.durationSeconds) {
      state.elapsedSeconds = state.durationSeconds;
      state.phase = MatchPhase.fullTime;
      state.statusBanner = 'Maç Sonu';
      return;
    }

    // Possession tracking
    final ownerSide = state.ballOwner?.side ?? state.ball.lastTouchSide;
    if (ownerSide == MatchSide.home) {
      state.statistics.homePossessionTime += safeDt;
    } else if (ownerSide == MatchSide.away) {
      state.statistics.awayPossessionTime += safeDt;
    }

    _ai.update(state, safeDt);
    _physics.stepPlayers(state, safeDt);
    final outcome = _physics.stepBall(state, safeDt);

    switch (outcome) {
      case BoundaryOutcome.homeGoal:
        _onGoal(state, MatchSide.home);
      case BoundaryOutcome.awayGoal:
        _onGoal(state, MatchSide.away);
      case BoundaryOutcome.cornerHome:
        state.statistics.homeCorners += 1;
        _placeCornerBall(state, MatchSide.home);
      case BoundaryOutcome.cornerAway:
        state.statistics.awayCorners += 1;
        _placeCornerBall(state, MatchSide.away);
      case BoundaryOutcome.none:
        break;
    }
  }

  void _onGoal(MatchState state, MatchSide scoringSide) {
    if (scoringSide == MatchSide.home) {
      state.homeScore += 1;
    } else {
      state.awayScore += 1;
    }

    final scorer = state.findPlayerById(state.ball.lastTouchPlayerId ?? '');
    final scorerName = (scorer != null && scorer.side == scoringSide)
        ? scorer.player.name
        : (scoringSide == MatchSide.home
            ? state.homeTeam.shortName
            : state.awayTeam.shortName);

    state.events.add(
      MatchEvent(
        minute: math.max(1, state.displayMinute),
        side: scoringSide,
        type: MatchEventType.goal,
        playerName: scorerName,
        description: '${math.max(1, state.displayMinute)}\' — $scorerName GOL!',
      ),
    );

    state.lastScoringSide = scoringSide;
    state.phase = MatchPhase.goalScored;
    state.phaseTimerSeconds = 1.65;
    state.statusBanner = 'GOL! $scorerName';
  }

  void _placeCornerBall(MatchState state, MatchSide attackingSide) {
    final x = attackingSide == MatchSide.home ? PitchConstants.length - 1.0 : 1.0;
    final y = state.ball.position.y < PitchConstants.halfWidth
        ? 1.0
        : PitchConstants.width - 1.0;
    state.ball.position = Vec3(x, y, 0.0);
    state.ball.velocity = Vec3.zero;
    state.ball.ownerPlayerId = null;
  }

  /// Context-sensitive touch handler implementing all 5 tap interactions:
  /// - Tap own player: pass (if selected player has ball) or switch controlled player
  /// - Tap opponent goal: shoot (if home owns ball) or press toward goal (if opponent owns)
  /// - Tap opponent: move & attempt tackle
  /// - Tap empty pitch: move selected player to that point
  void handleFieldTap(MatchState state, Vec2 worldPos) {
    if (state.phase != MatchPhase.playing && state.phase != MatchPhase.kickoff) {
      return;
    }

    final clamped = Vec2(
      worldPos.x.clamp(0.4, PitchConstants.length - 0.4),
      worldPos.y.clamp(0.4, PitchConstants.width - 0.4),
    );

    final selected = state.selectedPlayer;
    final owner = state.ballOwner;
    final selectedHasBall = owner?.player.id == selected.player.id;

    // 1. Check tap on own teammate
    final tappedHome = _nearestPlayer(
      state.players.where((p) => p.side == MatchSide.home),
      clamped,
      GameConfig.tapTeammateRadius,
    );

    if (tappedHome != null) {
      if (selectedHasBall && tappedHome.player.id != selected.player.id) {
        _physics.passBall(state, selected, tappedHome);
        if (!tappedHome.isGoalkeeper) {
          state.selectedHomePlayerId = tappedHome.player.id;
        }
        return;
      }
      if (!tappedHome.isGoalkeeper) {
        state.selectedHomePlayerId = tappedHome.player.id;
        tappedHome.isPressingGoal = false;
        return;
      }
    }

    // 2. Check tap on away goal area
    final distToAwayGoal = clamped.distanceTo(PitchConstants.rightGoalCenter);
    if (distToAwayGoal <= GameConfig.tapGoalRadius ||
        (clamped.x >= PitchConstants.length - 2.2 &&
            clamped.y >= PitchConstants.goalMinY - 1.5 &&
            clamped.y <= PitchConstants.goalMaxY + 1.5)) {
      if (owner != null && owner.side == MatchSide.home) {
        final aimY = clamped.y.clamp(
          PitchConstants.goalMinY + 0.35,
          PitchConstants.goalMaxY - 0.35,
        );
        _physics.shootBall(state, owner, Vec2(PitchConstants.length, aimY));
      } else {
        selected.moveTarget = clamped;
        selected.isPressingGoal = true;
      }
      return;
    }

    // 3. Check tap near an opponent
    final tappedOpponent = _nearestPlayer(
      state.players.where((p) => p.side == MatchSide.away),
      clamped,
      GameConfig.tapOpponentRadius,
    );

    if (tappedOpponent != null && !selectedHasBall) {
      selected.moveTarget = tappedOpponent.position;
      selected.isPressingGoal = false;
      _physics.attemptTackle(state, selected, tappedOpponent);
      return;
    }

    // 4. Empty pitch tap -> move selected player
    selected.moveTarget = clamped;
    selected.isPressingGoal = false;
  }

  /// Triggers an immediate pass to the best open teammate (quick-action button support).
  void quickPass(MatchState state) {
    final owner = state.ballOwner;
    if (owner == null || owner.side != MatchSide.home) return;

    MatchPlayerState? best;
    var bestScore = -999.0;
    for (final p in state.players) {
      if (p.side != MatchSide.home || p.player.id == owner.player.id || p.isGoalkeeper) {
        continue;
      }
      final score = p.position.x - p.position.distanceTo(owner.position) * 0.25;
      if (score > bestScore) {
        bestScore = score;
        best = p;
      }
    }
    if (best != null) {
      _physics.passBall(state, owner, best);
      state.selectedHomePlayerId = best.player.id;
    }
  }

  /// Triggers an immediate shot toward the opponent goal (quick-action button support).
  void quickShoot(MatchState state) {
    final owner = state.ballOwner;
    if (owner == null || owner.side != MatchSide.home) return;
    _physics.shootBall(state, owner, PitchConstants.rightGoalCenter);
  }

  MatchPlayerState? _nearestPlayer(
    Iterable<MatchPlayerState> candidates,
    Vec2 point,
    double maxRadius,
  ) {
    MatchPlayerState? nearest;
    var bestDist = maxRadius;
    for (final p in candidates) {
      final d = p.position.distanceTo(point);
      if (d <= bestDist) {
        bestDist = d;
        nearest = p;
      }
    }
    return nearest;
  }

  MatchResult toResult(MatchState state) {
    return MatchResult(
      homeTeam: state.homeTeam,
      awayTeam: state.awayTeam,
      homeScore: state.homeScore,
      awayScore: state.awayScore,
      events: List.unmodifiable(state.events),
      statistics: state.statistics,
    );
  }
}
