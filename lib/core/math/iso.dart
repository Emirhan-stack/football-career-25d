import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'vec2.dart';
import 'vec3.dart';

/// 30-degree isometric projection with mild perspective depth scaling (0.90..1.10)
/// and an exact closed-form ground-plane inverse (round-trip error < 0.001 m).
class IsoTransform {
  static const double thetaRadians = math.pi / 6.0; // 30 degrees
  static final double cosTheta = math.cos(thetaRadians); // ~0.8660254
  static final double sinTheta = math.sin(thetaRadians); // 0.5
  static const double zFactor = 1.05;
  static const double depthSpanMeters = 15.0;
  static const double depthPerspectiveRange = 0.10; // 90% top .. 110% bottom

  final Vec2 cameraTarget;
  final Offset viewportCenter;
  final double scale; // pixels per meter

  const IsoTransform({
    required this.cameraTarget,
    required this.viewportCenter,
    required this.scale,
  });

  /// Returns perspective multiplier [0.90, 1.10] for a ground point.
  double depthScale(double worldX, double worldY) {
    final dx = worldX - cameraTarget.x;
    final dy = worldY - cameraTarget.y;
    final isoY = (dx + dy) * sinTheta;
    return _depthScaleForIsoY(isoY);
  }

  double _depthScaleForIsoY(double isoY) {
    final normalized = (isoY / depthSpanMeters).clamp(-1.0, 1.0);
    return 1.0 + normalized * depthPerspectiveRange;
  }

  /// Projects a 3D world coordinate (meters, origin at pitch center) to screen pixels.
  Offset worldToScreen(Vec3 worldPos) {
    final dx = worldPos.x - cameraTarget.x;
    final dy = worldPos.y - cameraTarget.y;

    final isoX = (dx - dy) * cosTheta;
    final isoY = (dx + dy) * sinTheta;
    final persp = _depthScaleForIsoY(isoY);

    final sx = viewportCenter.dx + scale * isoX * persp;
    final sy = viewportCenter.dy + scale * isoY - scale * zFactor * worldPos.z * persp;
    return Offset(sx, sy);
  }

  /// Projects a 2D ground-plane point (z = 0) to screen pixels.
  Offset groundToScreen(Vec2 worldPos) {
    return worldToScreen(Vec3(worldPos.x, worldPos.y, 0.0));
  }

  /// Exact closed-form inverse of [groundToScreen] at z = 0.
  Vec2 screenToGround(Offset screenPos) {
    final isoY = (screenPos.dy - viewportCenter.dy) / scale;
    final persp = _depthScaleForIsoY(isoY);
    final isoX = (screenPos.dx - viewportCenter.dx) / (scale * persp);

    final diff = isoX / cosTheta; // dx - dy
    final sum = isoY / sinTheta; // dx + dy

    final dx = (sum + diff) * 0.5;
    final dy = (sum - diff) * 0.5;
    return Vec2(cameraTarget.x + dx, cameraTarget.y + dy);
  }
}
