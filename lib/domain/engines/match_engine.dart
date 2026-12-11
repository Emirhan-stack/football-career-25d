import 'dart:math' as math;

import '../../core/config/game_config.dart';
import '../../core/constants/pitch_constants.dart';
import '../../core/math/rng.dart';
import '../../core/math/vec2.dart';
import '../../core/math/vec3.dart';
import '../models/match.dart';
import '../models/team.dart';
import 'ai_engine.dart';
import 'control_resolver.dart';
import 'physics_engine.dart';

/// Deterministic fixed-timestep (60 Hz) playable 5v5 match engine.
/// Produces [MatchSnapshot] and [MatchEvent] streams independent of Flutter UI.
class MatchEngine {
  final PhysicsEngine _physics;
  final AiEngine _ai;
  final ControlResolver _controls;

  MatchEngine({
    required PhysicsEngine physics,
    required AiEngine ai,
    required ControlResolver controls,
  })  : _physics = physics,
        _ai = ai,
        _controls = controls;

  factory MatchEngine.create({int seed = 1337}) {
    final rng = Rng(seed);
    final physics = PhysicsEngine(rng);
    final ai = AiEngine(physics, rng);
    final controls = ControlResolver(physics);
    return MatchEngine(physics: physics, ai: ai, controls: controls);
  }

  MatchState createMatch({
    required Team homeTeam,
    required Team awayTeam,
    int seed = 1337,
    DifficultyLevel difficulty = DifficultyLevel.normal,
  }) {
    final players = <MatchPlayerState>[
      ..._spawnFormation(homeTeam, MatchSide.home),
      ..._spawnFormation(awayTeam, MatchSide.away),
    ];

    final initialSelected = players.firstWhere(
      (p) => p.side == MatchSide.home && p.role == PitchRole.fwd,
      orElse: () =>
          players.firstWhere((p) => p.side == MatchSide.home && !p.isGoalkeeper),
    );

    final state = MatchState(
      homeTeam: homeTeam,
      awayTeam: awayTeam,
      seed: seed,
      difficulty: difficulty,
      players: players,
      ball: BallState(position: Vec3.zero),
      selectedHomePlayerId: initialSelected.player.id,
      phase: MatchPhase.kickoff,
      phaseTimerSeconds: 0.85,
      statusBanner: '${homeTeam.shortName} vs ${awayTeam.shortName}',
    );

    _resetPositionsForKickoff(state, MatchSide.home);
    state.replayBuffer.add(state.captureSnapshot());
    return state;
  }

  List<MatchPlayerState> _spawnFormation(Team team, MatchSide side) {
    final five = team.startingFive;
    const roles = [
      PitchRole.gk,
      PitchRole.leftDef,
      PitchRole.rightDef,
      PitchRole.mid,
      PitchRole.fwd,
    ];

    final dir = side == MatchSide.home ? 1.0 : -1.0;
    final anchors = [
      Vec2(-18.5 * dir, 0.0),
      Vec2(-11.0 * dir, -4.6),
      Vec2(-11.0 * dir, 4.6),
      Vec2(-5.5 * dir, 0.0),
      Vec2(-2.2 * dir, 0.0),
    ];

    final result = <MatchPlayerState>[];
    for (var i = 0; i < five.length && i < 5; i++) {
      result.add(
        MatchPlayerState(
          player: five[i],
          side: side,
          role: roles[i],
          homeAnchor: anchors[i],
          position: anchors[i],
        ),
      );
    }
    return result;
  }

  void _resetPositionsForKickoff(MatchState state, MatchSide kickoffSide) {
    for (final p in state.players) {
      if (p.role == PitchRole.fwd) {
        final offsetX = p.side == kickoffSide ? 0.55 : 3.8;
        final x = p.side == MatchSide.home ? -offsetX : offsetX;
        p.position = Vec2(x, 0.0);
      } else {
        p.position = p.homeAnchor;
      }
      p.velocity = Vec2.zero;
      p.moveTarget = null;
      p.isPressingGoal = false;
      p.holdPosition = false;
      p.stumbleTimer = 0.0;
      p.pose = PlayerActionPose.idle;
      p.kickCooldown = 0.15;
    }

    state.ball.position = Vec3.zero;
    state.ball.velocity = Vec3.zero;
    state.ball.ownerPlayerId = null;
    state.ball.trail.clear();

    final kickoffFwd = state.players.firstWhere(
      (p) => p.side == kickoffSide && p.role == PitchRole.fwd,
      orElse: () => state.players.first,
    );
    if (kickoffSide == MatchSide.home) {
      state.selectedHomePlayerId = kickoffFwd.player.id;
    }
  }

  /// Advances the match by one fixed physics step [dt] (typically 1/60s).
  void step(MatchState state, double dt) {
    if (state.phase == MatchPhase.fullTime || state.phase == MatchPhase.halfTime) {
      return;
    }

    state.tickCount += 1;
    state.selectionLockTimer = math.max(0.0, state.selectionLockTimer - dt);
    state.cameraZoomPulseTimer = math.max(0.0, state.cameraZoomPulseTimer - dt);
    state.cameraShakeTimer = math.max(0.0, state.cameraShakeTimer - dt);

    // Update tap visual feedback rings
    for (var i = state.tapFeedbacks.length - 1; i >= 0; i--) {
      state.tapFeedbacks[i].ttl -= dt;
      if (state.tapFeedbacks[i].ttl <= 0) {
        state.tapFeedbacks.removeAt(i);
      }
    }

    if (state.phase == MatchPhase.kickoff) {
      state.phaseTimerSeconds -= dt;
      if (state.phaseTimerSeconds <= 0.0) {
        state.phase = MatchPhase.playing;
        state.statusBanner = null;
      }
      _recordSnapshot(state);
      return;
    }

    if (state.phase == MatchPhase.goalScored) {
      state.phaseTimerSeconds -= dt;
      _physics.stepBall(state, dt);
      for (final p in state.players) {
        if (p.side == state.lastScoringSide && !p.isGoalkeeper) {
          p.pose = PlayerActionPose.celebrate;
        }
      }
      if (state.phaseTimerSeconds <= 0.0) {
        final nextKickoff = state.lastScoringSide == MatchSide.home
            ? MatchSide.away
            : MatchSide.home;
        _resetPositionsForKickoff(state, nextKickoff);
        state.phase = MatchPhase.kickoff;
        state.phaseTimerSeconds = 0.75;
        state.statusBanner = 'Santra';
      }
      _recordSnapshot(state);
      return;
    }

    // Dead-ball restarts (kick-in, corner, goal kick)
    if (state.phase == MatchPhase.kickIn ||
        state.phase == MatchPhase.corner ||
        state.phase == MatchPhase.goalKick) {
      state.phaseTimerSeconds -= dt;
      if (state.restartSide == MatchSide.away && state.phaseTimerSeconds <= 0.0) {
        _aiExecuteRestart(state);
      } else if (state.phaseTimerSeconds <= -2.0) {
        // Safety auto-restart if user doesn't tap within 2.6s
        _aiExecuteRestart(state);
      }
      _recordSnapshot(state);
      return;
    }

    // Normal playing phase
    state.elapsedSeconds += dt;

    // Halftime at 45' (90 real seconds)
    if (state.half == 1 && state.elapsedSeconds >= GameConfig.halfDurationSeconds) {
      state.elapsedSeconds = GameConfig.halfDurationSeconds;
      state.half = 2;
      state.phase = MatchPhase.halfTime;
      state.statusBanner = 'Devre Arası';
      state.events.add(
        const MatchEvent(
          minute: 45,
          side: MatchSide.home,
          type: MatchEventType.halfTime,
          playerName: '',
          description: "45' — İlk yarı sona erdi.",
        ),
      );
      _recordSnapshot(state);
      return;
    }

    // Fulltime at 90' (180 real seconds)
    if (state.elapsedSeconds >= GameConfig.totalMatchSeconds) {
      state.elapsedSeconds = GameConfig.totalMatchSeconds;
      state.phase = MatchPhase.fullTime;
      state.statusBanner = 'Maç Sonu';
      state.events.add(
        const MatchEvent(
          minute: 90,
          side: MatchSide.home,
          type: MatchEventType.fullTime,
          playerName: '',
          description: "90' — Maç sona erdi.",
        ),
      );
      _recordSnapshot(state);
      return;
    }

    // Possession tracking
    final ownerSide = state.ballOwner?.side ?? state.ball.lastTouchSide;
    if (ownerSide == MatchSide.home) {
      state.statistics.homePossessionTime += dt;
    } else if (ownerSide == MatchSide.away) {
      state.statistics.awayPossessionTime += dt;
    }

    // Pipeline: AI -> Physics -> Rules
    _ai.update(state, dt);
    _physics.stepPlayers(state, dt);
    final outcome = _physics.stepBall(state, dt);

    // Execute queued one-touch pass or shot the instant a home player controls the ball
    if (state.queuedActionTimer > 0.0) {
      state.queuedActionTimer = math.max(0.0, state.queuedActionTimer - dt);
      final owner = state.ballOwner;
      if (owner != null && owner.side == MatchSide.home && !owner.isGoalkeeper) {
        if (state.queuedShotTarget != null) {
          _physics.shootBall(state, owner, state.queuedShotTarget!);
          state.queuedShotTarget = null;
          state.queuedPassTargetId = null;
          state.queuedActionTimer = 0.0;
        } else if (state.queuedPassTargetId != null) {
          final target = state.findPlayerById(state.queuedPassTargetId!);
          if (target != null && target.player.id != owner.player.id) {
            _physics.passBall(state, owner, target);
            if (!target.isGoalkeeper) {
              state.selectedHomePlayerId = target.player.id;
            }
          }
          state.queuedPassTargetId = null;
          state.queuedActionTimer = 0.0;
        }
      }
      if (state.queuedActionTimer <= 0.0) {
        state.queuedPassTargetId = null;
        state.queuedShotTarget = null;
      }
    }

    switch (outcome) {
      case BoundaryOutcome.homeGoal:
        _onGoal(state, MatchSide.home);
      case BoundaryOutcome.awayGoal:
        _onGoal(state, MatchSide.away);
      case BoundaryOutcome.kickInHome:
        _setupDeadBall(state, MatchPhase.kickIn, MatchSide.home, _clampKickInPos(state.ball.position.xy));
      case BoundaryOutcome.kickInAway:
        _setupDeadBall(state, MatchPhase.kickIn, MatchSide.away, _clampKickInPos(state.ball.position.xy));
      case BoundaryOutcome.goalKickHome:
        _setupDeadBall(state, MatchPhase.goalKick, MatchSide.home, const Vec2(PitchConstants.minX + 1.8, 0.0));
      case BoundaryOutcome.goalKickAway:
        _setupDeadBall(state, MatchPhase.goalKick, MatchSide.away, const Vec2(PitchConstants.maxX - 1.8, 0.0));
      case BoundaryOutcome.cornerHome:
        state.statistics.homeCorners += 1;
        _setupDeadBall(
          state,
          MatchPhase.corner,
          MatchSide.home,
          Vec2(PitchConstants.maxX - 0.6, state.ball.position.y >= 0 ? PitchConstants.maxY - 0.6 : PitchConstants.minY + 0.6),
        );
      case BoundaryOutcome.cornerAway:
        state.statistics.awayCorners += 1;
        _setupDeadBall(
          state,
          MatchPhase.corner,
          MatchSide.away,
          Vec2(PitchConstants.minX + 0.6, state.ball.position.y >= 0 ? PitchConstants.maxY - 0.6 : PitchConstants.minY + 0.6),
        );
      case BoundaryOutcome.none:
        break;
    }

    _recordSnapshot(state);
  }

  /// Resumes second half from [MatchPhase.halfTime].
  void resumeSecondHalf(MatchState state) {
    if (state.phase != MatchPhase.halfTime) return;
    _resetPositionsForKickoff(state, MatchSide.away);
    state.phase = MatchPhase.kickoff;
    state.phaseTimerSeconds = 0.75;
    state.statusBanner = 'İkinci Yarı';
  }

  void _setupDeadBall(
    MatchState state,
    MatchPhase deadPhase,
    MatchSide side,
    Vec2 spot,
  ) {
    state.phase = deadPhase;
    state.restartSide = side;
    state.restartSpot = spot;
    state.phaseTimerSeconds = 0.65;
    state.ball.position = Vec3(spot.x, spot.y, 0.0);
    state.ball.velocity = Vec3.zero;
    state.ball.trail.clear();

    final taker = deadPhase == MatchPhase.goalKick
        ? state.players.firstWhere((p) => p.side == side && p.isGoalkeeper)
        : state.players
            .where((p) => p.side == side && !p.isGoalkeeper)
            .reduce(
              (a, b) => a.position.distanceTo(spot) < b.position.distanceTo(spot) ? a : b,
            );

    taker.position = spot;
    taker.velocity = Vec2.zero;
    taker.moveTarget = null;
    state.ball.ownerPlayerId = taker.player.id;

    if (side == MatchSide.home && !taker.isGoalkeeper) {
      state.selectedHomePlayerId = taker.player.id;
    }

    if (deadPhase == MatchPhase.corner) {
      state.events.add(
        MatchEvent(
          minute: math.max(1, state.displayMinute),
          side: side,
          type: MatchEventType.corner,
          playerName: taker.player.name,
          description: '${math.max(1, state.displayMinute)}\' — Korner (${side == MatchSide.home ? state.homeTeam.shortName : state.awayTeam.shortName})',
        ),
      );
    } else if (deadPhase == MatchPhase.kickIn) {
      state.events.add(
        MatchEvent(
          minute: math.max(1, state.displayMinute),
          side: side,
          type: MatchEventType.kickIn,
          playerName: taker.player.name,
          description: '${taker.player.name} taç atışı kullanıyor',
        ),
      );
    }

    state.statusBanner = switch (deadPhase) {
      MatchPhase.corner => 'Korner',
      MatchPhase.kickIn => 'Taç Atışı',
      MatchPhase.goalKick => 'Kale Vuruşu',
      _ => null,
    };
  }

  void _aiExecuteRestart(MatchState state) {
    final taker = state.ballOwner;
    if (taker == null) {
      state.phase = MatchPhase.playing;
      state.statusBanner = null;
      return;
    }

    final mates = state.players
        .where((p) => p.side == taker.side && !p.isGoalkeeper && p.player.id != taker.player.id)
        .toList();
    if (mates.isNotEmpty) {
      mates.sort(
        (a, b) => a.position.distanceTo(taker.position).compareTo(b.position.distanceTo(taker.position)),
      );
      _physics.passBall(state, taker, mates.first);
    }
    state.phase = MatchPhase.playing;
    state.statusBanner = null;
  }

  Vec2 _clampKickInPos(Vec2 pos) {
    return Vec2(
      pos.x.clamp(PitchConstants.minX + 1.0, PitchConstants.maxX - 1.0),
      pos.y >= 0 ? PitchConstants.maxY - 0.35 : PitchConstants.minY + 0.35,
    );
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

    final minute = math.max(1, state.displayMinute);
    state.events.add(
      MatchEvent(
        minute: minute,
        side: scoringSide,
        type: MatchEventType.goal,
        playerName: scorerName,
        description: '$minute\' — $scorerName GOL!',
      ),
    );

    state.lastScoringSide = scoringSide;
    state.phase = MatchPhase.goalScored;
    state.phaseTimerSeconds = 1.85;
    state.cameraZoomPulseTimer = 0.55;
    state.cameraShakeTimer = 0.35;
    state.statusBanner = 'GOL! $scorerName';
  }

  void _recordSnapshot(MatchState state) {
    // Store at 30 Hz (every 2nd 60Hz tick) -> 120 snapshots = 4 seconds replay buffer
    if (state.tickCount % 2 == 0) {
      state.replayBuffer.add(state.captureSnapshot());
      if (state.replayBuffer.length > GameConfig.replayMaxSnapshots) {
        state.replayBuffer.removeAt(0);
      }
    }
  }

  void handleFieldTap(MatchState state, Vec2 worldPos) {
    _controls.resolveFieldTap(state, worldPos);
  }

  /// Real-time thumb drag steering when home does not own the ball.
  void steerSelectedToward(MatchState state, Vec2 worldPos) {
    if (state.phase != MatchPhase.playing && state.phase != MatchPhase.kickoff) {
      return;
    }
    final selected = state.selectedPlayer;
    selected.holdPosition = false;
    selected.isPressingGoal = false;
    selected.moveTarget = Vec2(
      worldPos.x.clamp(PitchConstants.minX + 0.4, PitchConstants.maxX - 0.4),
      worldPos.y.clamp(PitchConstants.minY + 0.4, PitchConstants.maxY - 0.4),
    );
  }

  /// Swipe-to-shoot / drag-aim command from UI.
  void swipeShootOrPass(
    MatchState state, {
    required Vec2 targetWorld,
    required double powerRatio,
  }) {
    final owner = state.ballOwner;
    if (owner == null || owner.side != MatchSide.home) return;

    // If aimed near a teammate, pass smoothly; otherwise shoot toward aimed target
    for (final mate in state.players) {
      if (mate.side == MatchSide.home &&
          mate.player.id != owner.player.id &&
          mate.position.distanceTo(targetWorld) <= 2.0) {
        _physics.passBall(state, owner, mate);
        state.tapFeedbacks.add(
          TapFeedback(worldPos: mate.position, kind: TapFeedbackKind.passHighlight),
        );
        if (!mate.isGoalkeeper) {
          state.selectedHomePlayerId = mate.player.id;
        }
        return;
      }
    }

    _physics.shootBall(state, owner, targetWorld, powerFactor: powerRatio);
    state.tapFeedbacks.add(
      TapFeedback(worldPos: targetWorld, kind: TapFeedbackKind.goalFlash),
    );
  }

  /// Triggers a 1.2s sprint burst on the selected home player.
  void triggerSprintBurst(MatchState state) {
    final p = state.selectedPlayer;
    if (p.staminaPoints > 18.0) {
      p.sprintTimer = 1.2;
    }
  }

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

  void quickShoot(MatchState state) {
    final owner = state.ballOwner;
    if (owner == null || owner.side != MatchSide.home) return;
    _physics.shootBall(state, owner, PitchConstants.rightGoalCenter);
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
