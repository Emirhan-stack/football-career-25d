import '../../core/math/vec2.dart';
import '../../core/math/vec3.dart';
import 'player.dart';
import 'team.dart';

enum MatchSide { home, away }

enum MatchPhase {
  kickoff,
  playing,
  goalScored,
  fullTime,
}

enum PitchRole {
  gk,
  leftDef,
  rightDef,
  mid,
  fwd,
}

enum MatchEventType {
  goal,
  shotOnTarget,
  shotOffTarget,
  save,
  tackle,
  corner,
}

/// Live runtime state of a single footballer on the 5v5 pitch.
class MatchPlayerState {
  final Player player;
  final MatchSide side;
  final PitchRole role;
  final Vec2 homePosition;
  Vec2 position;
  Vec2 velocity;
  Vec2 facing;
  Vec2? moveTarget;
  double staminaRemaining; // 0.0 .. 1.0
  double tackleCooldown;
  double kickCooldown;
  double animTime;
  bool isPressingGoal;

  MatchPlayerState({
    required this.player,
    required this.side,
    required this.role,
    required this.homePosition,
    required this.position,
    this.velocity = Vec2.zero,
    Vec2? facing,
    this.moveTarget,
    this.staminaRemaining = 1.0,
    this.tackleCooldown = 0.0,
    this.kickCooldown = 0.0,
    this.animTime = 0.0,
    this.isPressingGoal = false,
  }) : facing = facing ??
            (side == MatchSide.home ? const Vec2(1, 0) : const Vec2(-1, 0));

  bool get isGoalkeeper => role == PitchRole.gk;
}

/// Live 3D ball state (pitch coordinates + height z).
class BallState {
  Vec3 position;
  Vec3 velocity;
  String? ownerPlayerId;
  MatchSide? lastTouchSide;
  String? lastTouchPlayerId;
  double spinPhase;

  BallState({
    required this.position,
    this.velocity = Vec3.zero,
    this.ownerPlayerId,
    this.lastTouchSide,
    this.lastTouchPlayerId,
    this.spinPhase = 0.0,
  });
}

/// Match timeline event (used by both playable match commentary and simulator).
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
  int homeCorners;
  int awayCorners;
  double homePossessionTime;
  double awayPossessionTime;

  MatchStatistics({
    this.homeShots = 0,
    this.awayShots = 0,
    this.homeShotsOnTarget = 0,
    this.awayShotsOnTarget = 0,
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

/// Complete mutable state of an ongoing playable 5v5 match.
class MatchState {
  final Team homeTeam;
  final Team awayTeam;
  final double durationSeconds;
  final List<MatchPlayerState> players;
  final BallState ball;
  final MatchStatistics statistics;
  final List<MatchEvent> events;

  MatchPhase phase;
  double elapsedSeconds;
  double phaseTimerSeconds;
  int homeScore;
  int awayScore;
  String selectedHomePlayerId;
  MatchSide kickoffSide;
  MatchSide? lastScoringSide;
  String? statusBanner;

  MatchState({
    required this.homeTeam,
    required this.awayTeam,
    required this.durationSeconds,
    required this.players,
    required this.ball,
    required this.selectedHomePlayerId,
    this.phase = MatchPhase.kickoff,
    this.elapsedSeconds = 0.0,
    this.phaseTimerSeconds = 1.0,
    this.homeScore = 0,
    this.awayScore = 0,
    this.kickoffSide = MatchSide.home,
    this.lastScoringSide,
    this.statusBanner,
    MatchStatistics? statistics,
    List<MatchEvent>? events,
  })  : statistics = statistics ?? MatchStatistics(),
        events = events ?? <MatchEvent>[];

  int get displayMinute {
    if (durationSeconds <= 0) return 0;
    return ((elapsedSeconds / durationSeconds) * 90.0).clamp(0, 90).floor();
  }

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
}
