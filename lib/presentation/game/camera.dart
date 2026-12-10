import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import '../../core/constants/pitch_constants.dart';
import '../../core/math/isometric_projection.dart';
import '../../core/math/vec2.dart';

/// Smoothly follows the ball while keeping the 5v5 isometric pitch framed cleanly.
class Camera {
  Vec2 target;
  double zoomBias;

  Camera({
    Vec2? initialTarget,
    this.zoomBias = 1.0,
  }) : target = initialTarget ?? PitchConstants.center;

  void follow(Vec2 focusWorld, double dt) {
    // Bias slightly toward pitch center so both goals stay comfortably visible
    final desired = focusWorld.lerp(PitchConstants.center, 0.55);
    final clamped = Vec2(
      desired.x.clamp(12.0, PitchConstants.length - 12.0),
      desired.y.clamp(7.0, PitchConstants.width - 7.0),
    );
    final t = (dt * 4.5).clamp(0.0, 1.0);
    target = target.lerp(clamped, t);
  }

  double computeZoom(Size viewportSize) {
    // Full diamond width ~ (40 + 24) * 0.84 = 53.76 world units
    // Full diamond height ~ (40 + 24) * 0.42 = 26.88 world units
    final fitX = (viewportSize.width * 0.90) / 54.0;
    final fitY = (viewportSize.height * 0.84) / 28.0;
    final baseZoom = math.min(fitX, fitY).clamp(8.0, 36.0);
    return baseZoom * zoomBias;
  }

  IsometricProjection projectionFor(Size viewportSize) {
    return IsometricProjection(
      cameraTarget: target,
      viewportCenter: Offset(
        viewportSize.width * 0.5,
        viewportSize.height * 0.53,
      ),
      zoom: computeZoom(viewportSize),
    );
  }
}
