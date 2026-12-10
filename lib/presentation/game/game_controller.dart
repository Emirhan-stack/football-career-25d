import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart' show Offset, Size;

import '../../core/math/vec2.dart';
import '../../domain/engines/match_engine.dart';
import '../../domain/models/match.dart';
import '../../domain/models/team.dart';
import 'camera.dart';

/// Connects the pure Dart [MatchEngine] to Flutter's [Ticker] and touch gestures.
class GameController extends ChangeNotifier {
  final MatchEngine _engine;
  final MatchState state;
  final Camera camera;

  Ticker? _ticker;
  Duration _lastTick = Duration.zero;
  bool isPaused = false;
  Vec2? lastTapWorld;
  double _tapIndicatorTimer = 0.0;

  GameController({
    required Team homeTeam,
    required Team awayTeam,
    double durationSeconds = 120.0,
    MatchEngine? engine,
  })  : _engine = engine ?? MatchEngine.create(),
        camera = Camera(),
        state = (engine ?? MatchEngine.create()).createMatch(
          homeTeam: homeTeam,
          awayTeam: awayTeam,
          durationSeconds: durationSeconds,
        );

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

    final rawDt = (elapsed - _lastTick).inMicroseconds / 1000000.0;
    _lastTick = elapsed;
    if (isPaused) return;

    final dt = rawDt.clamp(0.0, 0.05);
    if (_tapIndicatorTimer > 0) {
      _tapIndicatorTimer = (_tapIndicatorTimer - dt).clamp(0.0, 1.0);
      if (_tapIndicatorTimer == 0) lastTapWorld = null;
    }

    _engine.update(state, dt);
    camera.follow(state.ball.position.xy, dt);
    notifyListeners();
  }

  void togglePause() {
    isPaused = !isPaused;
    notifyListeners();
  }

  void handleScreenTap(Offset localPosition, Size viewportSize) {
    if (isPaused) return;
    final proj = camera.projectionFor(viewportSize);
    final worldPos = proj.screenToGround(localPosition);
    lastTapWorld = worldPos;
    _tapIndicatorTimer = 0.55;
    _engine.handleFieldTap(state, worldPos);
    notifyListeners();
  }

  void quickPass() {
    if (isPaused) return;
    _engine.quickPass(state);
    notifyListeners();
  }

  void quickShoot() {
    if (isPaused) return;
    _engine.quickShoot(state);
    notifyListeners();
  }

  MatchResult buildResult() => _engine.toResult(state);

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }
}
