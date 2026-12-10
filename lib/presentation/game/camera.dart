import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import '../../core/constants/pitch_constants.dart';
import '../../core/math/iso.dart';
import '../../core/math/vec2.dart';

/// Spring-filtered 2.5D isometric camera with bounds clamping and shot/goal zoom.
class Camera {
  Vec2 target;
  Vec2 _velocity = Vec2.zero;
  double zoomBias;
  double _currentPulse = 0.0;
  double _shakeTime = 0.0;

  Camera({
    Vec2? initialTarget,
    this.zoomBias = 1.0,
  }) : target = initialTarget ?? PitchConstants.center;

  void update(
    Vec2 focusWorld,
    double dt, {
    double zoomPulseRemaining = 0.0,
    double shakeRemaining = 0.0,
  }) {
    // Follow ball with bias toward pitch center so both goals stay well-framed
    final desired = focusWorld.lerp(PitchConstants.center, 0.58);
    final clamped = Vec2(
      desired.x.clamp(-8.5, 8.5),
      desired.y.clamp(-4.0, 4.0),
    );

    // Critically damped spring filter
    const stiffness = 36.0;
    const damping = 12.0;
    final accel = (clamped - target) * stiffness - _velocity * damping;
    _velocity = _velocity + accel * dt;
    target = target + _velocity * dt;

    final targetPulse = zoomPulseRemaining > 0.0 ? 0.09 : 0.0;
    _currentPulse += (targetPulse - _currentPulse) * (dt * 10.0).clamp(0.0, 1.0);
    _shakeTime = shakeRemaining;
  }

  double computeScale(Size viewportSize) {
    // Centered 40m x 20m pitch isometric diamond span:
    // width ~ (40 + 20) * cos(30) = 51.96 m
    // height ~ (40 + 20) * sin(30) = 30.0 m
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
      cameraTarget: target,
      viewportCenter: Offset(
        viewportSize.width * 0.5 + shakeOffset.dx,
        viewportSize.height * 0.53 + shakeOffset.dy,
      ),
      scale: computeScale(viewportSize),
    );
  }
}
