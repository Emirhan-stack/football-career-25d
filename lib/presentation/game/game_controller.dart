import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart' show Offset, Size;

import '../../core/audio/sound_service.dart';
import '../../core/config/game_config.dart';
import '../../core/math/iso.dart';
import '../../core/math/vec2.dart';
import '../../domain/engines/commentary_engine.dart';
import '../../domain/engines/match_engine.dart';
import '../../domain/models/match.dart';
import '../../domain/models/team.dart';
import 'camera.dart';

/// Connects the 60Hz deterministic [MatchEngine] to Flutter's [Ticker],
/// audio effects, live Turkish spiker commentary, swipe-aiming, and 4s replay.
class GameController extends ChangeNotifier {
  final MatchEngine _engine;
  final MatchState state;
  final Camera camera;
  final SoundService sound;
  final CommentaryEngine commentary = CommentaryEngine();

  Ticker? _ticker;
  Duration _lastTick = Duration.zero;
  double _accumulator = 0.0;
  double _interpolationAlpha = 1.0;

  late MatchSnapshot _prevSnapshot;
  late MatchSnapshot _currSnapshot;

  bool isPaused = false;
  bool showDebugAi = false;
  bool hapticsEnabled = true;

  // Goal replay state
  bool isPlayingReplay = false;
  double _replayCursor = 0.0;
  int _lastGoals = 0;
  int _lastSaves = 0;
  int _lastShots = 0;
  int _lastPasses = 0;
  int _lastPostHits = 0;
  MatchPhase _lastPhase = MatchPhase.kickoff;

  // Swipe-to-shoot aiming state
  Vec2? aimStartWorld;
  Vec2? aimTargetWorld;
  double aimPowerRatio = 0.75;

  GameController({
    required Team homeTeam,
    required Team awayTeam,
    int seed = 1337,
    DifficultyLevel difficulty = DifficultyLevel.normal,
    CameraPerspectiveMode cameraMode = CameraPerspectiveMode.broadcast,
    SoundService? soundService,
    MatchEngine? engine,
  })  : _engine = engine ?? MatchEngine.create(seed: seed),
        camera = Camera(mode: cameraMode),
        sound = soundService ?? AudioPlayersSoundService(),
        state = (engine ?? MatchEngine.create(seed: seed)).createMatch(
          homeTeam: homeTeam,
          awayTeam: awayTeam,
          seed: seed,
          difficulty: difficulty,
        ) {
    final initial = state.captureSnapshot();
    _prevSnapshot = initial;
    _currSnapshot = initial;
    commentary.reset(state);
  }

  String get spikerLine => commentary.currentLine;

  MatchPlayerState? get bestOpenPassTarget {
    final owner = state.ballOwner;
    if (owner == null || owner.side != MatchSide.home) return null;
    MatchPlayerState? best;
    var bestScore = -999.0;
    for (final p in state.players) {
      if (p.side != MatchSide.home ||
          p.isGoalkeeper ||
          p.player.id == owner.player.id) {
        continue;
      }
      final score = p.position.x - p.position.distanceTo(owner.position) * 0.25;
      if (score > bestScore) {
        bestScore = score;
        best = p;
      }
    }
    return best;
  }

  int get ballSpeedKmh {
    final v = displaySnapshot.ballVelocity;
    final speedMs = math.sqrt(v.x * v.x + v.y * v.y);
    return (speedMs * 3.6).round().clamp(0, 130);
  }

  MatchSnapshot get displaySnapshot {
    if (isPlayingReplay && state.replayBuffer.isNotEmpty) {
      final idx = _replayCursor.floor().clamp(0, state.replayBuffer.length - 1);
      final nextIdx = (idx + 1).clamp(0, state.replayBuffer.length - 1);
      final frac = _replayCursor - idx;
      return state.replayBuffer[idx].lerpTo(state.replayBuffer[nextIdx], frac);
    }
    return _prevSnapshot.lerpTo(_currSnapshot, _interpolationAlpha);
  }

  void start(TickerProvider vsync) {
    _ticker?.dispose();
    _lastTick = Duration.zero;
    _ticker = vsync.createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }

    final frameDelta = (elapsed - _lastTick).inMicroseconds / 1000000.0;
    _lastTick = elapsed;
    if (isPaused) return;

    final clampedDelta = frameDelta.clamp(0.0, 0.1);

    if (isPlayingReplay) {
      _replayCursor += clampedDelta * 30.0 * 0.55;
      if (_replayCursor >= state.replayBuffer.length - 1) {
        isPlayingReplay = false;
        _replayCursor = 0.0;
      } else {
        final snap = displaySnapshot;
        camera.update(snap.ballPosition.xy, clampedDelta, zoomPulseRemaining: 0.2);
        notifyListeners();
        return;
      }
    }

    _accumulator += clampedDelta;
    while (_accumulator >= GameConfig.fixedDt) {
      _prevSnapshot = _currSnapshot;
      _engine.step(state, GameConfig.fixedDt);
      _currSnapshot = state.captureSnapshot();
      _accumulator -= GameConfig.fixedDt;
      _processEventsAndAudio();
    }

    _interpolationAlpha = (_accumulator / GameConfig.fixedDt).clamp(0.0, 1.0);
    final interp = displaySnapshot;
    camera.update(
      interp.ballPosition.xy,
      clampedDelta,
      zoomPulseRemaining: state.cameraZoomPulseTimer,
      shakeRemaining: state.cameraShakeTimer,
    );
    notifyListeners();
  }

  void _processEventsAndAudio() {
    commentary.updateFromState(state);

    if (_lastPhase != state.phase) {
      if (state.phase == MatchPhase.playing && _lastPhase == MatchPhase.kickoff) {
        sound.play(SoundEffect.whistle);
      } else if (state.phase == MatchPhase.halfTime || state.phase == MatchPhase.fullTime) {
        sound.play(SoundEffect.whistle);
      }
      _lastPhase = state.phase;
    }

    final goals = state.homeScore + state.awayScore;
    final saves = state.statistics.homeSaves + state.statistics.awaySaves;
    final shots = state.statistics.homeShots + state.statistics.awayShots;
    final passes = state.statistics.homePasses + state.statistics.awayPasses;

    if (goals > _lastGoals) {
      _lastGoals = goals;
      sound.play(SoundEffect.goalRoar);
      if (hapticsEnabled) HapticFeedback.heavyImpact();
    } else if (state.postHitCount > _lastPostHits) {
      _lastPostHits = state.postHitCount;
      sound.play(SoundEffect.postHit);
      if (hapticsEnabled) HapticFeedback.mediumImpact();
    } else if (saves > _lastSaves) {
      _lastSaves = saves;
      sound.play(SoundEffect.save);
      if (hapticsEnabled) HapticFeedback.lightImpact();
    } else if (shots > _lastShots) {
      _lastShots = shots;
      sound.play(SoundEffect.kickShot);
    } else if (passes > _lastPasses) {
      _lastPasses = passes;
      sound.play(SoundEffect.kickPass);
    }
  }

  void toggleCameraMode() {
    camera.mode = camera.mode == CameraPerspectiveMode.broadcast
        ? CameraPerspectiveMode.isometric30
        : CameraPerspectiveMode.broadcast;
    notifyListeners();
  }

  void toggleSound() {
    sound.enabled = !sound.enabled;
    notifyListeners();
  }

  void triggerLastGoalReplay() {
    if (state.replayBuffer.length < 10) return;
    isPlayingReplay = true;
    _replayCursor = 0.0;
    notifyListeners();
  }

  void skipReplay() {
    isPlayingReplay = false;
    notifyListeners();
  }

  void togglePause() {
    isPaused = !isPaused;
    notifyListeners();
  }

  void toggleDebugAi() {
    showDebugAi = !showDebugAi;
    notifyListeners();
  }

  void resumeSecondHalf() {
    _engine.resumeSecondHalf(state);
    sound.play(SoundEffect.whistle);
    notifyListeners();
  }

  void handleScreenTap(Offset localPosition, Size viewportSize) {
    if (isPaused) return;
    if (isPlayingReplay) {
      skipReplay();
      return;
    }
    final iso = camera.projectionFor(viewportSize);
    final worldPos = iso.screenToGround(localPosition);
    _engine.handleFieldTap(state, worldPos);
    notifyListeners();
  }

  void handleDoubleTap() {
    if (isPaused || isPlayingReplay) return;
    _engine.triggerSprintBurst(state);
    notifyListeners();
  }

  void steerSelected(Offset localPosition, Size viewportSize) {
    if (isPaused || isPlayingReplay) return;
    final iso = camera.projectionFor(viewportSize);
    _engine.steerSelectedToward(state, iso.screenToGround(localPosition));
    notifyListeners();
  }

  void beginAim(Offset localPosition, Size viewportSize) {
    if (isPaused || isPlayingReplay) return;
    final owner = state.ballOwner;
    if (owner == null || owner.side != MatchSide.home) return;
    final iso = camera.projectionFor(viewportSize);
    aimStartWorld = owner.position;
    aimTargetWorld = iso.screenToGround(localPosition);
    aimPowerRatio = 0.65;
    notifyListeners();
  }

  void updateAim(Offset localPosition, Size viewportSize) {
    if (aimStartWorld == null) return;
    final iso = camera.projectionFor(viewportSize);
    aimTargetWorld = iso.screenToGround(localPosition);
    final dist = aimStartWorld!.distanceTo(aimTargetWorld!);
    aimPowerRatio = (dist / 16.0).clamp(0.45, 1.0);
    notifyListeners();
  }

  void endAim() {
    final target = aimTargetWorld;
    final power = aimPowerRatio;
    aimStartWorld = null;
    aimTargetWorld = null;
    if (target != null && !isPaused && !isPlayingReplay) {
      _engine.swipeShootOrPass(state, targetWorld: target, powerRatio: power);
    }
    notifyListeners();
  }

  void cancelAim() {
    aimStartWorld = null;
    aimTargetWorld = null;
    notifyListeners();
  }

  void quickPass() {
    if (isPaused || isPlayingReplay) return;
    _engine.quickPass(state);
    notifyListeners();
  }

  void quickShoot() {
    if (isPaused || isPlayingReplay) return;
    _engine.quickShoot(state);
    notifyListeners();
  }

  MatchResult buildResult() => _engine.toResult(state);

  @override
  void dispose() {
    _ticker?.dispose();
    sound.dispose();
    super.dispose();
  }
}
