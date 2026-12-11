import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'vec2.dart';
import 'vec3.dart';

enum CameraPerspectiveMode {
  broadcast,
  isometric30;

  String get labelTr => switch (this) {
        CameraPerspectiveMode.broadcast => '2.5D Yatay Yayın',
        CameraPerspectiveMode.isometric30 => '30° İzometrik',
      };
}

/// 2.5D projection supporting both landscape Broadcast perspective and 30-degree Isometric,
/// each with an exact closed-form ground-plane inverse (error < 0.001 m).
class IsoTransform {
  static const double thetaRadians = math.pi / 6.0; // 30 degrees
  static final double cosTheta = math.cos(thetaRadians);
  static final double sinTheta = math.sin(thetaRadians);
  static const double zFactor = 1.05;

  // Broadcast tuning constants
  static const double broadcastXFactor = 1.15;
  static const double broadcastYFactor = 0.84;
  static const double broadcastDepthSpan = 11.0;
  static const double broadcastPerspectiveRange = 0.13; // 0.87 top .. 1.13 bottom

  // Isometric tuning constants
  static const double isoDepthSpanMeters = 15.0;
  static const double isoPerspectiveRange = 0.10; // 0.90 top .. 1.10 bottom

  final CameraPerspectiveMode mode;
  final Vec2 cameraTarget;
  final Offset viewportCenter;
  final double scale; // pixels per meter

  const IsoTransform({
    this.mode = CameraPerspectiveMode.broadcast,
    required this.cameraTarget,
    required this.viewportCenter,
    required this.scale,
  });

  /// Painter's algorithm sort key (smaller draws first / farther away).
  double depthKey(double worldX, double worldY) {
    return switch (mode) {
      CameraPerspectiveMode.broadcast => worldY + worldX * 0.001,
      CameraPerspectiveMode.isometric30 => worldX + worldY,
    };
  }

  /// Returns perspective multiplier for a ground point.
  double depthScale(double worldX, double worldY) {
    final dx = worldX - cameraTarget.x;
    final dy = worldY - cameraTarget.y;
    return switch (mode) {
      CameraPerspectiveMode.broadcast => _broadcastDepthScale(dy),
      CameraPerspectiveMode.isometric30 => _isoDepthScale((dx + dy) * sinTheta),
    };
  }

  double _broadcastDepthScale(double dy) {
    final normalized = (dy / broadcastDepthSpan).clamp(-1.0, 1.0);
    return 1.0 + normalized * broadcastPerspectiveRange;
  }

  double _isoDepthScale(double isoY) {
    final normalized = (isoY / isoDepthSpanMeters).clamp(-1.0, 1.0);
    return 1.0 + normalized * isoPerspectiveRange;
  }

  /// Projects a 3D world coordinate (meters, origin at pitch center) to screen pixels.
  Offset worldToScreen(Vec3 worldPos) {
    final dx = worldPos.x - cameraTarget.x;
    final dy = worldPos.y - cameraTarget.y;

    if (mode == CameraPerspectiveMode.broadcast) {
      final persp = _broadcastDepthScale(dy);
      final sx = viewportCenter.dx + scale * dx * broadcastXFactor * persp;
      final sy = viewportCenter.dy +
          scale * dy * broadcastYFactor -
          scale * zFactor * worldPos.z * persp;
      return Offset(sx, sy);
    }

    final isoX = (dx - dy) * cosTheta;
    final isoY = (dx + dy) * sinTheta;
    final persp = _isoDepthScale(isoY);

    final sx = viewportCenter.dx + scale * isoX * persp;
    final sy =
        viewportCenter.dy + scale * isoY - scale * zFactor * worldPos.z * persp;
    return Offset(sx, sy);
  }

  /// Projects a 2D ground-plane point (z = 0) to screen pixels.
  Offset groundToScreen(Vec2 worldPos) {
    return worldToScreen(Vec3(worldPos.x, worldPos.y, 0.0));
  }

  /// Exact closed-form inverse of [groundToScreen] at z = 0.
  Vec2 screenToGround(Offset screenPos) {
    if (mode == CameraPerspectiveMode.broadcast) {
      final dy = (screenPos.dy - viewportCenter.dy) / (scale * broadcastYFactor);
      final persp = _broadcastDepthScale(dy);
      final dx =
          (screenPos.dx - viewportCenter.dx) / (scale * broadcastXFactor * persp);
      return Vec2(cameraTarget.x + dx, cameraTarget.y + dy);
    }

    final isoY = (screenPos.dy - viewportCenter.dy) / scale;
    final persp = _isoDepthScale(isoY);
    final isoX = (screenPos.dx - viewportCenter.dx) / (scale * persp);

    final diff = isoX / cosTheta;
    final sum = isoY / sinTheta;

    final dx = (sum + diff) * 0.5;
    final dy = (sum - diff) * 0.5;
    return Vec2(cameraTarget.x + dx, cameraTarget.y + dy);
  }
}
