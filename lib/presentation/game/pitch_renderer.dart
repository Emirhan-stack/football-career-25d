import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show Alignment, LinearGradient;

import '../../core/constants/pitch_constants.dart';
import '../../core/math/isometric_projection.dart';
import '../../core/math/vec2.dart';
import '../../core/math/vec3.dart';

/// Renders the 2.5D isometric stadium floor, striped turf, pitch lines, and goals.
class PitchRenderer {
  const PitchRenderer();

  void paintTurfAndLines(
    Canvas canvas,
    Size size,
    IsometricProjection proj,
  ) {
    // Deep stadium background
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF0D1724), Color(0xFF152538)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bgPaint);

    // Outer stadium apron
    _drawGroundQuad(
      canvas,
      proj,
      -2.2,
      -2.2,
      PitchConstants.length + 2.2,
      PitchConstants.width + 2.2,
      Paint()..color = const Color(0xFF1F362C),
    );

    // 3D turf slab thickness along near edges (y = width and x = length)
    _drawSlabEdge(canvas, proj);

    // Alternating mowed grass stripes across pitch length
    const stripeCount = 10;
    final stripeLength = PitchConstants.length / stripeCount;
    for (var i = 0; i < stripeCount; i++) {
      final x0 = i * stripeLength;
      final x1 = x0 + stripeLength;
      final color = i.isEven
          ? const Color(0xFF2E7D32)
          : const Color(0xFF348C38);
      _drawGroundQuad(
        canvas,
        proj,
        x0,
        0.0,
        x1,
        PitchConstants.width,
        Paint()..color = color,
      );
    }

    _drawPitchMarkings(canvas, proj);
    _drawCornerFlags(canvas, proj);
  }

  void _drawSlabEdge(Canvas canvas, IsometricProjection proj) {
    const depthZ = -0.85;
    final edgePaint1 = Paint()..color = const Color(0xFF183B22);
    final edgePaint2 = Paint()..color = const Color(0xFF122C1A);

    // Near-left edge (y = width)
    final p1 = proj.worldToScreen(const Vec3(-2.2, PitchConstants.width + 2.2, 0));
    final p2 = proj.worldToScreen(
      const Vec3(PitchConstants.length + 2.2, PitchConstants.width + 2.2, 0),
    );
    final p3 = proj.worldToScreen(
      const Vec3(PitchConstants.length + 2.2, PitchConstants.width + 2.2, depthZ),
    );
    final p4 = proj.worldToScreen(const Vec3(-2.2, PitchConstants.width + 2.2, depthZ));
    canvas.drawPath(
      Path()..addPolygon([p1, p2, p3, p4], true),
      edgePaint1,
    );

    // Near-right edge (x = length)
    final q1 = p2;
    final q2 = proj.worldToScreen(const Vec3(PitchConstants.length + 2.2, -2.2, 0));
    final q3 = proj.worldToScreen(
      const Vec3(PitchConstants.length + 2.2, -2.2, depthZ),
    );
    final q4 = p3;
    canvas.drawPath(
      Path()..addPolygon([q1, q2, q3, q4], true),
      edgePaint2,
    );
  }

  void _drawPitchMarkings(Canvas canvas, IsometricProjection proj) {
    final linePaint = Paint()
      ..color = const Color(0xE6FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (proj.zoom * 0.08).clamp(1.2, 2.6)
      ..strokeJoin = StrokeJoin.round;

    // Outer boundary
    _drawWorldRectOutline(
      canvas,
      proj,
      0.0,
      0.0,
      PitchConstants.length,
      PitchConstants.width,
      linePaint,
    );

    // Halfway line
    _drawLine(
      canvas,
      proj,
      const Vec2(PitchConstants.halfLength, 0.0),
      const Vec2(PitchConstants.halfLength, PitchConstants.width),
      linePaint,
    );

    // Center circle + spot
    _drawProjectedArc(
      canvas,
      proj,
      PitchConstants.center,
      PitchConstants.centerCircleRadius,
      0.0,
      math.pi * 2.0,
      linePaint,
    );
    canvas.drawCircle(
      proj.groundToScreen(PitchConstants.center),
      (proj.zoom * 0.16).clamp(2.2, 4.5),
      Paint()..color = const Color(0xE6FFFFFF),
    );

    // Left penalty & goal areas
    _drawWorldRectOutline(
      canvas,
      proj,
      0.0,
      PitchConstants.penaltyAreaMinY,
      PitchConstants.penaltyAreaDepth,
      PitchConstants.penaltyAreaMaxY,
      linePaint,
    );
    _drawWorldRectOutline(
      canvas,
      proj,
      0.0,
      PitchConstants.halfWidth - PitchConstants.goalAreaHalfWidth,
      PitchConstants.goalAreaDepth,
      PitchConstants.halfWidth + PitchConstants.goalAreaHalfWidth,
      linePaint,
    );

    // Right penalty & goal areas
    _drawWorldRectOutline(
      canvas,
      proj,
      PitchConstants.length - PitchConstants.penaltyAreaDepth,
      PitchConstants.penaltyAreaMinY,
      PitchConstants.length,
      PitchConstants.penaltyAreaMaxY,
      linePaint,
    );
    _drawWorldRectOutline(
      canvas,
      proj,
      PitchConstants.length - PitchConstants.goalAreaDepth,
      PitchConstants.halfWidth - PitchConstants.goalAreaHalfWidth,
      PitchConstants.length,
      PitchConstants.halfWidth + PitchConstants.goalAreaHalfWidth,
      linePaint,
    );

    // Penalty spots
    for (final spot in [
      PitchConstants.leftPenaltySpot,
      PitchConstants.rightPenaltySpot,
    ]) {
      canvas.drawCircle(
        proj.groundToScreen(spot),
        (proj.zoom * 0.12).clamp(1.8, 3.5),
        Paint()..color = const Color(0xE6FFFFFF),
      );
    }

    // Corner arcs
    _drawProjectedArc(
      canvas,
      proj,
      const Vec2(0, 0),
      PitchConstants.cornerArcRadius,
      0,
      math.pi * 0.5,
      linePaint,
    );
    _drawProjectedArc(
      canvas,
      proj,
      const Vec2(PitchConstants.length, 0),
      PitchConstants.cornerArcRadius,
      math.pi * 0.5,
      math.pi,
      linePaint,
    );
    _drawProjectedArc(
      canvas,
      proj,
      const Vec2(PitchConstants.length, PitchConstants.width),
      PitchConstants.cornerArcRadius,
      math.pi,
      math.pi * 1.5,
      linePaint,
    );
    _drawProjectedArc(
      canvas,
      proj,
      const Vec2(0, PitchConstants.width),
      PitchConstants.cornerArcRadius,
      math.pi * 1.5,
      math.pi * 2.0,
      linePaint,
    );
  }

  void _drawCornerFlags(Canvas canvas, IsometricProjection proj) {
    final corners = [
      const Vec2(0, 0),
      const Vec2(PitchConstants.length, 0),
      const Vec2(PitchConstants.length, PitchConstants.width),
      const Vec2(0, PitchConstants.width),
    ];
    final polePaint = Paint()
      ..color = const Color(0xFFEEEEEE)
      ..strokeWidth = 1.6;
    final flagPaint = Paint()..color = const Color(0xFFFF5252);

    for (final c in corners) {
      final base = proj.worldToScreen(Vec3(c.x, c.y, 0));
      final top = proj.worldToScreen(Vec3(c.x, c.y, 0.9));
      canvas.drawLine(base, top, polePaint);
      canvas.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..lineTo(top.dx + 8, top.dy + 2)
          ..lineTo(top.dx, top.dy + 6)
          ..close(),
        flagPaint,
      );
    }
  }

  /// Paints the left (home) or right (away) 3D goal with net and posts.
  void paintGoal(
    Canvas canvas,
    IsometricProjection proj, {
    required bool isLeftGoal,
  }) {
    final frontX = isLeftGoal ? 0.0 : PitchConstants.length;
    final backX = isLeftGoal
        ? -PitchConstants.goalDepth
        : PitchConstants.length + PitchConstants.goalDepth;
    const minY = PitchConstants.goalMinY;
    const maxY = PitchConstants.goalMaxY;
    const h = PitchConstants.goalHeight;

    final flB = proj.worldToScreen(Vec3(frontX, minY, 0));
    final frB = proj.worldToScreen(Vec3(frontX, maxY, 0));
    final flT = proj.worldToScreen(Vec3(frontX, minY, h));
    final frT = proj.worldToScreen(Vec3(frontX, maxY, h));

    final blB = proj.worldToScreen(Vec3(backX, minY, 0));
    final brB = proj.worldToScreen(Vec3(backX, maxY, 0));
    final blT = proj.worldToScreen(Vec3(backX, minY, h * 0.88));
    final brT = proj.worldToScreen(Vec3(backX, maxY, h * 0.88));

    // Semi-transparent net panels
    final netFill = Paint()..color = const Color(0x28FFFFFF);
    final netGrid = Paint()
      ..color = const Color(0x55E0E0E0)
      ..strokeWidth = 0.9
      ..style = PaintingStyle.stroke;

    // Back net
    final backNet = Path()..addPolygon([blB, brB, brT, blT], true);
    canvas.drawPath(backNet, netFill);
    canvas.drawPath(backNet, netGrid);

    // Side & roof nets
    final sideNet1 = Path()..addPolygon([flB, blB, blT, flT], true);
    final sideNet2 = Path()..addPolygon([frB, brB, brT, frT], true);
    final topNet = Path()..addPolygon([flT, frT, brT, blT], true);
    for (final path in [sideNet1, sideNet2, topNet]) {
      canvas.drawPath(path, netFill);
      canvas.drawPath(path, netGrid);
    }

    // Net grid lines
    const steps = 6;
    for (var i = 1; i < steps; i++) {
      final t = i / steps;
      final y = minY + (maxY - minY) * t;
      canvas.drawLine(
        proj.worldToScreen(Vec3(backX, y, 0)),
        proj.worldToScreen(Vec3(backX, y, h * 0.88)),
        netGrid,
      );
      canvas.drawLine(
        proj.worldToScreen(Vec3(frontX, y, h)),
        proj.worldToScreen(Vec3(backX, y, h * 0.88)),
        netGrid,
      );
    }

    // Goalposts & crossbar
    final postPaint = Paint()
      ..color = const Color(0xFFFDFDFD)
      ..strokeWidth = (proj.zoom * 0.16).clamp(2.6, 5.2)
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(flB, flT, postPaint);
    canvas.drawLine(frB, frT, postPaint);
    canvas.drawLine(flT, frT, postPaint);
  }

  void _drawGroundQuad(
    Canvas canvas,
    IsometricProjection proj,
    double x0,
    double y0,
    double x1,
    double y1,
    Paint paint,
  ) {
    final path = Path()
      ..addPolygon([
        proj.groundToScreen(Vec2(x0, y0)),
        proj.groundToScreen(Vec2(x1, y0)),
        proj.groundToScreen(Vec2(x1, y1)),
        proj.groundToScreen(Vec2(x0, y1)),
      ], true);
    canvas.drawPath(path, paint);
  }

  void _drawWorldRectOutline(
    Canvas canvas,
    IsometricProjection proj,
    double x0,
    double y0,
    double x1,
    double y1,
    Paint paint,
  ) {
    final path = Path()
      ..addPolygon([
        proj.groundToScreen(Vec2(x0, y0)),
        proj.groundToScreen(Vec2(x1, y0)),
        proj.groundToScreen(Vec2(x1, y1)),
        proj.groundToScreen(Vec2(x0, y1)),
      ], true);
    canvas.drawPath(path, paint);
  }

  void _drawLine(
    Canvas canvas,
    IsometricProjection proj,
    Vec2 a,
    Vec2 b,
    Paint paint,
  ) {
    canvas.drawLine(proj.groundToScreen(a), proj.groundToScreen(b), paint);
  }

  void _drawProjectedArc(
    Canvas canvas,
    IsometricProjection proj,
    Vec2 center,
    double radius,
    double startAngle,
    double endAngle,
    Paint paint,
  ) {
    const segments = 28;
    final path = Path();
    for (var i = 0; i <= segments; i++) {
      final t = i / segments;
      final angle = startAngle + (endAngle - startAngle) * t;
      final pt = Vec2(
        center.x + math.cos(angle) * radius,
        center.y + math.sin(angle) * radius,
      );
      final screen = proj.groundToScreen(pt);
      if (i == 0) {
        path.moveTo(screen.dx, screen.dy);
      } else {
        path.lineTo(screen.dx, screen.dy);
      }
    }
    canvas.drawPath(path, paint);
  }
}
