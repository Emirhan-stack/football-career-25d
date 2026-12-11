import '../../core/math/vec2.dart';
import '../../core/math/vec3.dart';
import 'player.dart';
import 'team.dart';

enum MatchSide { home, away }

enum MatchPhase {
  kickoff,
  playing,
  kickIn,
  goalKick,
  corner,
  goalScored,
  halfTime,
  fullTime,
}

enum PitchRole {
  gk,
  leftDef,
  rightDef,
  mid,
  fwd,
}

enum PlayerActionPose {
  idle,
  run,
  kick,
  tackle,
  dive,
  stumble,
  celebrate,
}

enum TeamTacticalPhase {
  attacking,
  defending,
  transitionAttack,
  transitionDefense,
}

enum MatchEventType {
  goal,
  shot,
  save,
  pass,
  tackle,
  corner,
  kickIn,
  halfTime,
  fullTime,
}

enum TapFeedbackKind {
  moveRing,
  passHighlight,
  goalFlash,
  tackleRing,
}

class TapFeedback {
  final Vec2 worldPos;
  final TapFeedbackKind kind;
  double ttl;

  TapFeedback({
    required this.worldPos,
    required this.kind,
    this.ttl = 0.45,
  });
}

class PlayerSnapshot {
  final String id;
  final MatchSide side;
  final PitchRole role;
  final Vec2 position;
  final Vec2 velocity;
  final Vec2 facing;
  final PlayerActionPose pose;
  final double animTime;
  final bool isSelected;

  const PlayerSnapshot({
    required this.id,
    required this.side,
    required this.role,
    required this.position,
    required this.velocity,
    required this.facing,
    required this.pose,
    required this.animTime,
    required this.isSelected,
  });

  PlayerSnapshot lerpTo(PlayerSnapshot next, double alpha) {
    return PlayerSnapshot(
      id: id,
      side: side,
      role: role,
      position: position.lerp(next.position, alpha),
      velocity: velocity.lerp(next.velocity, alpha),
      facing: facing.lerp(next.facing, alpha).normalized(),
      pose: next.pose,
      animTime: animTime + (next.animTime - animTime) * alpha,
      isSelected: next.isSelected,
    );
  }
}

/// Immutable state slice used for 60Hz->display interpolation and 4s goal replay.
class MatchSnapshot {
  final double elapsedSeconds;
  final int displayMinute;
  final int homeScore;
  final int awayScore;
  final Vec3 ballPosition;
  final Vec3 ballVelocity;
  final double ballSpinPhase;
  final String? ballOwnerId;
  final List<PlayerSnapshot> players;

  const MatchSnapshot({
    required this.elapsedSeconds,
    required this.displayMinute,
    required this.homeScore,
    required this.awayScore,
    required this.ballPosition,
    required this.ballVelocity,
    required this.ballSpinPhase,
    required this.ballOwnerId,
    required this.players,
  });

  MatchSnapshot lerpTo(MatchSnapshot next, double alpha) {
    final t = alpha.clamp(0.0, 1.0);
    final lerpedPlayers = <PlayerSnapshot>[];
    for (var i = 0; i < players.length && i < next.players.length; i++) {
      lerpedPlayers.add(players[i].lerpTo(next.players[i], t));
    }
    return MatchSnapshot(
      elapsedSeconds: elapsedSeconds + (next.elapsedSeconds - elapsedSeconds) * t,
      displayMinute: next.displayMinute,
      homeScore: next.homeScore,
      awayScore: next.awayScore,
      ballPosition: Vec3(
        ballPosition.x + (next.ballPosition.x - ballPosition.x) * t,
        ballPosition.y + (next.ballPosition.y - ballPosition.y) * t,
        ballPosition.z + (next.ballPosition.z - ballPosition.z) * t,
      ),
      ballVelocity: next.ballVelocity,
      ballSpinPhase: ballSpinPhase + (next.ballSpinPhase - ballSpinPhase) * t,
      ballOwnerId: next.ballOwnerId,
      players: lerpedPlayers,
    );
  }
}

/// Live runtime state of one footballer on the 40m x 20m pitch.
class MatchPlayerState {
  final Player player;
  final MatchSide side;
  final PitchRole role;
  final Vec2 homeAnchor;
  Vec2 position;
  Vec2 velocity;
  Vec2 facing;
  Vec2? moveTarget;
  Vec2? aiTarget;
  String aiActionLabel;
  double aiUtilityScore;

  double staminaPoints; // 0.0 .. 100.0
  double sprintTimer;
  double stumbleTimer;
  double poseTimer;
  double tackleCooldown;
  double kickCooldown;
  double gkHoldTimer;
  double gkReactionTimer;
  double animTime;
  PlayerActionPose pose;
  bool isPressingGoal;
  bool holdPosition;

  MatchPlayerState({
    required this.player,
    required this.side,
    required this.role,
    required this.homeAnchor,
    required this.position,
    this.velocity = Vec2.zero,
    Vec2? facing,
    this.moveTarget,
    this.aiTarget,
    this.aiActionLabel = 'hazır',
    this.aiUtilityScore = 0.0,
    this.staminaPoints = 100.0,
    this.sprintTimer = 0.0,
    this.stumbleTimer = 0.0,
    this.poseTimer = 0.0,
    this.tackleCooldown = 0.0,
    this.kickCooldown = 0.0,
    this.gkHoldTimer = 0.0,
    this.gkReactionTimer = 0.0,
    this.animTime = 0.0,
    this.pose = PlayerActionPose.idle,
    this.isPressingGoal = false,
    this.holdPosition = false,
  }) : facing = facing ??
            (side == MatchSide.home ? const Vec2(1, 0) : const Vec2(-1, 0));

  bool get isGoalkeeper => role == PitchRole.gk;
  bool get isStumbling => stumbleTimer > 0.0;
}

class BallState {
  Vec3 position;
  Vec3 velocity;
  String? ownerPlayerId;
  MatchSide? lastTouchSide;
  String? lastTouchPlayerId;
  double spinPhase;
  final List<Vec3> trail;

  BallState({
    required this.position,
    this.velocity = Vec3.zero,
    this.ownerPlayerId,
    this.lastTouchSide,
    this.lastTouchPlayerId,
    this.spinPhase = 0.0,
    List<Vec3>? trail,
  }) : trail = trail ?? <Vec3>[];
}

class MatchEvent {
  final int minute;
  final MatchSide side;
  final MatchEventType type;
  final String playerName;
  final String description;

  const MatchEvent({
    required this.minute,
    required this.side,
    required this.type,
    required this.playerName,
    required this.description,
  });
}

class MatchStatistics {
  int homeShots;
  int awayShots;
  int homeShotsOnTarget;
  int awayShotsOnTarget;
  int homePasses;
  int awayPasses;
  int homeTackles;
  int awayTackles;
  int homeSaves;
  int awaySaves;
  int homeCorners;
  int awayCorners;
  double homePossessionTime;
  double awayPossessionTime;

  MatchStatistics({
    this.homeShots = 0,
    this.awayShots = 0,
    this.homeShotsOnTarget = 0,
    this.awayShotsOnTarget = 0,
    this.homePasses = 0,
    this.awayPasses = 0,
    this.homeTackles = 0,
    this.awayTackles = 0,
    this.homeSaves = 0,
    this.awaySaves = 0,
    this.homeCorners = 0,
    this.awayCorners = 0,
    this.homePossessionTime = 0.0,
    this.awayPossessionTime = 0.0,
  });

  int get homePossessionPercent {
    final total = homePossessionTime + awayPossessionTime;
    if (total <= 0.001) return 50;
    return ((homePossessionTime / total) * 100).round().clamp(1, 99);
  }

  int get awayPossessionPercent => 100 - homePossessionPercent;
}

class MatchResult {
  final Team homeTeam;
  final Team awayTeam;
  final int homeScore;
  final int awayScore;
  final List<MatchEvent> events;
  final MatchStatistics statistics;

  const MatchResult({
    required this.homeTeam,
    required this.awayTeam,
    required this.homeScore,
    required this.awayScore,
    required this.events,
    required this.statistics,
  });
}

class MatchState {
  final Team homeTeam;
  final Team awayTeam;
  final int seed;
  final DifficultyLevel difficulty;
  final List<MatchPlayerState> players;
  final BallState ball;
  final MatchStatistics statistics;
  final List<MatchEvent> events;
  final List<TapFeedback> tapFeedbacks;
  final List<MatchSnapshot> replayBuffer;

  int tickCount;
  MatchPhase phase;
  double elapsedSeconds; // 0..180 real seconds (30x -> 0..90 game min)
  double phaseTimerSeconds;
  int half; // 1 or 2
  int homeScore;
  int awayScore;

  String selectedHomePlayerId;
  double selectionLockTimer;
  double lastTapClockSeconds;

  // One-touch queued action when tapping pass/shoot just before ball arrives
  String? queuedPassTargetId;
  Vec2? queuedShotTarget;
  double queuedActionTimer;

  MatchSide kickoffSide;
  MatchSide? restartSide;
  Vec2? restartSpot;
  MatchSide? lastScoringSide;
  String? statusBanner;

  // 2Hz AI team tactical phase + 0.8s hysteresis
  TeamTacticalPhase homeTacticalPhase;
  TeamTacticalPhase awayTacticalPhase;
  double homePhaseHoldTimer;
  double awayPhaseHoldTimer;

  // Shot/Goal camera pulse & sound event counters
  double cameraZoomPulseTimer;
  double cameraShakeTimer;
  int postHitCount;

  MatchState({
    required this.homeTeam,
    required this.awayTeam,
    required this.seed,
    required this.players,
    required this.ball,
    required this.selectedHomePlayerId,
    this.difficulty = DifficultyLevel.normal,
    this.tickCount = 0,
    this.phase = MatchPhase.kickoff,
    this.elapsedSeconds = 0.0,
    this.phaseTimerSeconds = 0.8,
    this.half = 1,
    this.homeScore = 0,
    this.awayScore = 0,
    this.selectionLockTimer = 0.0,
    this.lastTapClockSeconds = -10.0,
    this.queuedPassTargetId,
    this.queuedShotTarget,
    this.queuedActionTimer = 0.0,
    this.kickoffSide = MatchSide.home,
    this.restartSide,
    this.restartSpot,
    this.lastScoringSide,
    this.statusBanner,
    this.homeTacticalPhase = TeamTacticalPhase.defending,
    this.awayTacticalPhase = TeamTacticalPhase.defending,
    this.homePhaseHoldTimer = 0.0,
    this.awayPhaseHoldTimer = 0.0,
    this.cameraZoomPulseTimer = 0.0,
    this.cameraShakeTimer = 0.0,
    this.postHitCount = 0,
    MatchStatistics? statistics,
    List<MatchEvent>? events,
    List<TapFeedback>? tapFeedbacks,
    List<MatchSnapshot>? replayBuffer,
  })  : statistics = statistics ?? MatchStatistics(),
        events = events ?? <MatchEvent>[],
        tapFeedbacks = tapFeedbacks ?? <TapFeedback>[],
        replayBuffer = replayBuffer ?? <MatchSnapshot>[];

  /// Section 3.2: 1 real second = 30 game seconds => 180s = 90 minutes.
  int get displayMinute => (elapsedSeconds * 0.5).floor().clamp(0, 90);

  MatchPlayerState? findPlayerById(String id) {
    for (final p in players) {
      if (p.player.id == id) return p;
    }
    return null;
  }

  MatchPlayerState get selectedPlayer {
    return findPlayerById(selectedHomePlayerId) ??
        players.firstWhere((p) => p.side == MatchSide.home && !p.isGoalkeeper);
  }

  MatchPlayerState? get ballOwner {
    final ownerId = ball.ownerPlayerId;
    if (ownerId == null) return null;
    return findPlayerById(ownerId);
  }

  MatchSnapshot captureSnapshot() {
    return MatchSnapshot(
      elapsedSeconds: elapsedSeconds,
      displayMinute: displayMinute,
      homeScore: homeScore,
      awayScore: awayScore,
      ballPosition: ball.position,
      ballVelocity: ball.velocity,
      ballSpinPhase: ball.spinPhase,
      ballOwnerId: ball.ownerPlayerId,
      players: players
          .map(
            (p) => PlayerSnapshot(
              id: p.player.id,
              side: p.side,
              role: p.role,
              position: p.position,
              velocity: p.velocity,
              facing: p.facing,
              pose: p.pose,
              animTime: p.animTime,
              isSelected: p.player.id == selectedHomePlayerId,
            ),
          )
          .toList(growable: false),
    );
  }
}
