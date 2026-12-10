import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart' show Offset, Size;

import '../../core/config/game_config.dart';
import '../../core/math/vec3.dart';
import '../../domain/engines/match_engine.dart';
import '../../domain/models/match.dart';
import '../../domain/models/team.dart';
import 'camera.dart';

/// Connects the 60Hz deterministic [MatchEngine] to Flutter's [Ticker] using
/// fixed-step accumulator + snapshot interpolation + 4s slow-motion goal replay.
class GameController extends ChangeNotifier {
  final MatchEngine _engine;
  final MatchState state;
  final Camera camera;

  Ticker? _ticker;
  Duration _lastTick = Duration.zero;
  double _accumulator = 0.0;
  double _interpolationAlpha = 1.0;

  late MatchSnapshot _prevSnapshot;
  late MatchSnapshot _currSnapshot;

  bool isPaused = false;
  bool showDebugAi = false;
  bool hapticsEnabled = true;

  // Goal replay state (Section 6.6)
  bool isPlayingReplay = false;
  double _replayCursor = 0.0;
  int _lastGoals = 0;
  int _lastSaves = 0;

  GameController({
    required Team homeTeam,
    required Team awayTeam,
    int seed = 1337,
    DifficultyLevel difficulty = DifficultyLevel.normal,
    MatchEngine? engine,
  })  : _engine = engine ?? MatchEngine.create(seed: seed),
        camera = Camera(),
        state = (engine ?? MatchEngine.create(seed: seed)).createMatch(
          homeTeam: homeTeam,
          awayTeam: awayTeam,
          seed: seed,
          difficulty: difficulty,
        ) {
    final initial = state.captureSnapshot();
    _prevSnapshot = initial;
    _currSnapshot = initial;
  }

  /// Returns interpolated snapshot for the current display frame (30/60/120 Hz).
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

    // Slow-motion goal replay playback (0.55x over buffered 30Hz snapshots)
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
      _checkHapticsAndReplayTrigger();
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

  void _checkHapticsAndReplayTrigger() {
    final goals = state.homeScore + state.awayScore;
    final saves = state.statistics.homeSaves + state.statistics.awaySaves;

    if (goals > _lastGoals) {
      _lastGoals = goals;
      if (hapticsEnabled) {
        HapticFeedback.heavyImpact();
      }
    } else if (saves > _lastSaves) {
      _lastSaves = saves;
      if (hapticsEnabled) {
        HapticFeedback.lightImpact();
      }
    }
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

  void toggleHaptics() {
    hapticsEnabled = !hapticsEnabled;
    notifyListeners();
  }

  void resumeSecondHalf() {
    _engine.resumeSecondHalf(state);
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

  /// Kept unused helper to ensure Vec3 stays referenced cleanly if needed.
  Vec3 get ballPos => state.ball.position;

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }
}
