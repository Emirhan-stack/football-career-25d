import 'dart:ui' show Offset;

import 'vec2.dart';
import 'vec3.dart';

/// Projects 2D/3D pitch coordinates (meters) into 2.5D isometric screen coordinates
/// and provides an exact closed-form inverse for ground-plane touch input.
class IsometricProjection {
  static const double isoXFactor = 0.84;
  static const double isoYFactor = 0.42;
  static const double zHeightFactor = 1.15;
  static const double perspectiveStrength = 0.11;
  static const double perspectiveReferenceSpan = 24.0;

  final Vec2 cameraTarget;
  final Offset viewportCenter;
  final double zoom;

  const IsometricProjection({
    required this.cameraTarget,
    required this.viewportCenter,
    required this.zoom,
  });

  /// Returns perspective scale multiplier at a given world (x, y) point.
  double scaleAt(double worldX, double worldY) {
    final dx = worldX - cameraTarget.x;
    final dy = worldY - cameraTarget.y;
    final ry = (dx + dy) * isoYFactor;
    return _perspectiveForRy(ry);
  }

  double _perspectiveForRy(double ry) {
    final normalizedDepth = (ry / perspectiveReferenceSpan).clamp(-0.5, 0.5);
    return 1.0 + normalizedDepth * perspectiveStrength;
  }

  /// Projects a 3D world position (meters) to screen pixels.
  Offset worldToScreen(Vec3 worldPos) {
    final dx = worldPos.x - cameraTarget.x;
    final dy = worldPos.y - cameraTarget.y;

    final rx = (dx - dy) * isoXFactor;
    final ry = (dx + dy) * isoYFactor;
    final persp = _perspectiveForRy(ry);

    final sx = viewportCenter.dx + rx * zoom * persp;
    final sy = viewportCenter.dy + ry * zoom - worldPos.z * zoom * zHeightFactor * persp;
    return Offset(sx, sy);
  }

  /// Projects a 2D ground-plane world point (z = 0) to screen pixels.
  Offset groundToScreen(Vec2 worldPos) {
    return worldToScreen(Vec3(worldPos.x, worldPos.y, 0.0));
  }

  /// Exact inverse of [groundToScreen] on the ground plane (z = 0).
  Vec2 screenToGround(Offset screenPos) {
    final ry = (screenPos.dy - viewportCenter.dy) / zoom;
    final persp = _perspectiveForRy(ry);
    final rx = (screenPos.dx - viewportCenter.dx) / (zoom * persp);

    final diff = rx / isoXFactor; // dx - dy
    final sum = ry / isoYFactor;  // dx + dy

    final dx = (sum + diff) * 0.5;
    final dy = (sum - diff) * 0.5;

    return Vec2(cameraTarget.x + dx, cameraTarget.y + dy);
  }
}
