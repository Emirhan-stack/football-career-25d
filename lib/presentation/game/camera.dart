import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import '../../core/constants/pitch_constants.dart';
import '../../core/math/iso.dart';
import '../../core/math/vec2.dart';

/// Spring-filtered 2.5D camera supporting both Broadcast and 30° Isometric modes.
class Camera {
  CameraPerspectiveMode mode;
  Vec2 target;
  Vec2 _velocity = Vec2.zero;
  double zoomBias;
  double _currentPulse = 0.0;
  double _shakeTime = 0.0;

  Camera({
    this.mode = CameraPerspectiveMode.broadcast,
    Vec2? initialTarget,
    this.zoomBias = 1.0,
  }) : target = initialTarget ?? PitchConstants.center;

  void update(
    Vec2 focusWorld,
    double dt, {
    double zoomPulseRemaining = 0.0,
    double shakeRemaining = 0.0,
  }) {
    final centerPull = mode == CameraPerspectiveMode.broadcast ? 0.65 : 0.58;
    final desired = focusWorld.lerp(PitchConstants.center, centerPull);
    final clamped = Vec2(
      desired.x.clamp(-7.5, 7.5),
      desired.y.clamp(-3.5, 3.5),
    );

    const stiffness = 36.0;
    const damping = 12.0;
    final accel = (clamped - target) * stiffness - _velocity * damping;
    _velocity = _velocity + accel * dt;
    target = target + _velocity * dt;

    final targetPulse = zoomPulseRemaining > 0.0 ? 0.08 : 0.0;
    _currentPulse += (targetPulse - _currentPulse) * (dt * 10.0).clamp(0.0, 1.0);
    _shakeTime = shakeRemaining;
  }

  double computeScale(Size viewportSize) {
    if (mode == CameraPerspectiveMode.broadcast) {
      // Broadcast fills wide landscape screen cleanly (~46m x ~24m visible span)
      final fitX = (viewportSize.width * 0.94) / 48.0;
      final fitY = (viewportSize.height * 0.80) / 21.5;
      final baseScale = math.min(fitX, fitY).clamp(8.5, 42.0);
      return baseScale * zoomBias * (1.0 + _currentPulse);
    }

    final fitX = (viewportSize.width * 0.90) / 53.0;
    final fitY = (viewportSize.height * 0.84) / 31.0;
    final baseScale = math.min(fitX, fitY).clamp(8.5, 38.0);
    return baseScale * zoomBias * (1.0 + _currentPulse);
  }

  IsoTransform projectionFor(Size viewportSize) {
    var shakeOffset = Offset.zero;
    if (_shakeTime > 0.0) {
      final mag = (_shakeTime / 0.35).clamp(0.0, 1.0) * 5.0;
      shakeOffset = Offset(
        math.sin(_shakeTime * 95.0) * mag,
        math.cos(_shakeTime * 75.0) * mag * 0.6,
      );
    }

    return IsoTransform(
      mode: mode,
      cameraTarget: target,
      viewportCenter: Offset(
        viewportSize.width * 0.5 + shakeOffset.dx,
        viewportSize.height * (mode == CameraPerspectiveMode.broadcast ? 0.54 : 0.53) +
            shakeOffset.dy,
      ),
      scale: computeScale(viewportSize),
    );
  }
}
