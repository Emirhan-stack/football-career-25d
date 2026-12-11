import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show Alignment, LinearGradient, TextPainter, TextSpan, TextStyle;

import '../../core/constants/pitch_constants.dart';
import '../../core/math/iso.dart';
import '../../core/math/vec2.dart';
import '../../core/math/vec3.dart';
import '../../core/utilities/color_utils.dart';
import '../../domain/models/team.dart';

/// Renders the 2.5D stadium stands, team-colored crowd, LED ad boards,
/// striped turf, futsal markings, and 3D depth-sorted goals.
class PitchRenderer {
  final Paint _bgPaint = Paint();
  final Paint _apronPaint = Paint()..color = const Color(0xFF193226);
  final Paint _slabFrontPaint = Paint()..color = const Color(0xFF15341F);
  final Paint _slabSidePaint = Paint()..color = const Color(0xFF0F2617);
  final Paint _standPaint = Paint()..color = const Color(0xFF141C28);
  final Paint _standTierPaint = Paint()..color = const Color(0xFF1B2638);
  final Paint _adBoardPaint = Paint()..color = const Color(0xFF101824);
  final Paint _grassLight = Paint()..color = const Color(0xFF318D37);
  final Paint _grassDark = Paint()..color = const Color(0xFF287A2E);
  final Paint _linePaint = Paint()
    ..color = const Color(0xEBFFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;
  final Paint _netFill = Paint()..color = const Color(0x28FFFFFF);
  final Paint _netGrid = Paint()
    ..color = const Color(0x55E0E0E0)
    ..strokeWidth = 0.85
    ..style = PaintingStyle.stroke;

  PitchRenderer();

  void paintTurfAndLines(
    Canvas canvas,
    Size size,
    IsoTransform iso, {
    required Team homeTeam,
    required Team awayTeam,
    required double animClock,
  }) {
    // 1. Stadium backdrop with night floodlight gradient
    _bgPaint.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF090F18), Color(0xFF132234)],
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, _bgPaint);

    // 2. Stadium stands & animated crowd behind far sideline
    _drawTribuneAndCrowd(canvas, iso, homeTeam, awayTeam, animClock);

    // Outer turf apron
    _drawGroundQuad(
      canvas,
      iso,
      PitchConstants.minX - 2.0,
      PitchConstants.minY - 1.8,
      PitchConstants.maxX + 2.0,
      PitchConstants.maxY + 1.8,
      _apronPaint,
    );

    // LED perimeter advertising boards
    _drawAdBoards(canvas, iso);

    // 3D turf slab lip
    _drawSlabEdge(canvas, iso);

    // 3. Alternating mowed grass stripes
    const stripeCount = 10;
    const stripeW = PitchConstants.length / stripeCount;
    for (var i = 0; i < stripeCount; i++) {
      final x0 = PitchConstants.minX + i * stripeW;
      final x1 = x0 + stripeW;
      _drawGroundQuad(
        canvas,
        iso,
        x0,
        PitchConstants.minY,
        x1,
        PitchConstants.maxY,
        i.isEven ? _grassDark : _grassLight,
      );
    }

    _drawPitchMarkings(canvas, iso);
    _drawCornerFlags(canvas, iso);
  }

  void _drawTribuneAndCrowd(
    Canvas canvas,
    IsoTransform iso,
    Team homeTeam,
    Team awayTeam,
    double animClock,
  ) {
    // Upper tribune terrace behind top sideline (y: -15.5 .. -11.8)
    _drawGroundQuad(
      canvas,
      iso,
      PitchConstants.minX - 3.5,
      PitchConstants.minY - 5.5,
      PitchConstants.maxX + 3.5,
      PitchConstants.minY - 1.8,
      _standPaint,
    );
    _drawGroundQuad(
      canvas,
      iso,
      PitchConstants.minX - 3.0,
      PitchConstants.minY - 4.2,
      PitchConstants.maxX + 3.0,
      PitchConstants.minY - 2.3,
      _standTierPaint,
    );

    // Team-colored animated spectator dots
    final homeColor = ColorUtils.fromHex(homeTeam.primaryColorHex);
    final awayColor = ColorUtils.fromHex(awayTeam.primaryColorHex);
    const goldColor = Color(0xFFD4AF37);
    final dotR = (iso.scale * 0.14).clamp(1.8, 3.8);

    for (var row = 0; row < 2; row++) {
      final wy = PitchConstants.minY - 2.6 - row * 1.25;
      for (var wx = PitchConstants.minX - 2.0; wx <= PitchConstants.maxX + 2.0; wx += 1.4) {
        final idx = ((wx + 25) * 3 + row * 7).round();
        final bounce = math.sin(animClock * 3.5 + idx) * 1.1;
        final pos = iso.groundToScreen(Vec2(wx, wy)).translate(0, bounce);
        final fanColor = wx < 0
            ? (idx % 4 == 0 ? goldColor : homeColor)
            : (idx % 4 == 0 ? ColorsLike.whiteSoft : awayColor);
        canvas.drawCircle(pos, dotR, Paint()..color = fanColor.withAlpha(205));
      }
    }
  }

  void _drawAdBoards(Canvas canvas, IsoTransform iso) {
    const h = 0.65;
    final a = iso.worldToScreen(const Vec3(PitchConstants.minX - 1.5, PitchConstants.minY - 1.4, 0));
    final b = iso.worldToScreen(const Vec3(PitchConstants.maxX + 1.5, PitchConstants.minY - 1.4, 0));
    final c = iso.worldToScreen(const Vec3(PitchConstants.maxX + 1.5, PitchConstants.minY - 1.4, h));
    final d = iso.worldToScreen(const Vec3(PitchConstants.minX - 1.5, PitchConstants.minY - 1.4, h));
    canvas.drawPath(Path()..addPolygon([a, b, c, d], true), _adBoardPaint);

    // Gold LED trim strip on top of board
    canvas.drawLine(
      d,
      c,
      Paint()
        ..color = const Color(0xFFD4AF37)
        ..strokeWidth = 1.6,
    );

    // Board text label
    final midTop = Offset((d.dx + c.dx) * 0.5, (d.dy + c.dy) * 0.5);
    final tp = TextPainter(
      text: const TextSpan(
        text: 'GOL DAKİKASI  •  ELİTE 5v5  •  2.5D',
        style: TextStyle(
          color: Color(0xFFE5C158),
          fontSize: 7.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, midTop.translate(-tp.width * 0.5, 1.5));
  }

  void _drawSlabEdge(Canvas canvas, IsoTransform iso) {
    const depthZ = -0.75;
    final p1 = iso.worldToScreen(const Vec3(PitchConstants.minX - 2.0, PitchConstants.maxY + 1.8, 0));
    final p2 = iso.worldToScreen(const Vec3(PitchConstants.maxX + 2.0, PitchConstants.maxY + 1.8, 0));
    final p3 = iso.worldToScreen(const Vec3(PitchConstants.maxX + 2.0, PitchConstants.maxY + 1.8, depthZ));
    final p4 = iso.worldToScreen(const Vec3(PitchConstants.minX - 2.0, PitchConstants.maxY + 1.8, depthZ));
    canvas.drawPath(Path()..addPolygon([p1, p2, p3, p4], true), _slabFrontPaint);

    if (iso.mode == CameraPerspectiveMode.isometric30) {
      final q2 = iso.worldToScreen(const Vec3(PitchConstants.maxX + 2.0, PitchConstants.minY - 1.8, 0));
      final q3 = iso.worldToScreen(const Vec3(PitchConstants.maxX + 2.0, PitchConstants.minY - 1.8, depthZ));
      canvas.drawPath(Path()..addPolygon([p2, q2, q3, p3], true), _slabSidePaint);
    }
  }

  void _drawPitchMarkings(Canvas canvas, IsoTransform iso) {
    _linePaint.strokeWidth = (iso.scale * 0.075).clamp(1.2, 2.5);

    final boundary = Path()
      ..addPolygon([
        iso.groundToScreen(const Vec2(PitchConstants.minX, PitchConstants.minY)),
        iso.groundToScreen(const Vec2(PitchConstants.maxX, PitchConstants.minY)),
        iso.groundToScreen(const Vec2(PitchConstants.maxX, PitchConstants.maxY)),
        iso.groundToScreen(const Vec2(PitchConstants.minX, PitchConstants.maxY)),
      ], true);
    canvas.drawPath(boundary, _linePaint);

    canvas.drawLine(
      iso.groundToScreen(const Vec2(0.0, PitchConstants.minY)),
      iso.groundToScreen(const Vec2(0.0, PitchConstants.maxY)),
      _linePaint,
    );

    _drawProjectedArc(
      canvas,
      iso,
      PitchConstants.center,
      PitchConstants.centerCircleRadius,
      0,
      math.pi * 2.0,
      _linePaint,
    );
    canvas.drawCircle(
      iso.groundToScreen(PitchConstants.center),
      (iso.scale * 0.14).clamp(2.0, 4.2),
      Paint()..color = const Color(0xEBFFFFFF),
    );

    // 6m semicircle penalty arcs
    _drawProjectedArc(
      canvas,
      iso,
      PitchConstants.leftGoalCenter,
      PitchConstants.penaltyArcRadius,
      -math.pi * 0.5,
      math.pi * 0.5,
      _linePaint,
    );
    _drawProjectedArc(
      canvas,
      iso,
      PitchConstants.rightGoalCenter,
      PitchConstants.penaltyArcRadius,
      math.pi * 0.5,
      math.pi * 1.5,
      _linePaint,
    );

    for (final spot in const [
      PitchConstants.leftPenaltySpot,
      PitchConstants.rightPenaltySpot,
    ]) {
      canvas.drawCircle(
        iso.groundToScreen(spot),
        (iso.scale * 0.11).clamp(1.8, 3.4),
        Paint()..color = const Color(0xEBFFFFFF),
      );
    }

    _drawProjectedArc(canvas, iso, const Vec2(PitchConstants.minX, PitchConstants.minY), PitchConstants.cornerArcRadius, 0, math.pi * 0.5, _linePaint);
    _drawProjectedArc(canvas, iso, const Vec2(PitchConstants.maxX, PitchConstants.minY), PitchConstants.cornerArcRadius, math.pi * 0.5, math.pi, _linePaint);
    _drawProjectedArc(canvas, iso, const Vec2(PitchConstants.maxX, PitchConstants.maxY), PitchConstants.cornerArcRadius, math.pi, math.pi * 1.5, _linePaint);
    _drawProjectedArc(canvas, iso, const Vec2(PitchConstants.minX, PitchConstants.maxY), PitchConstants.cornerArcRadius, math.pi * 1.5, math.pi * 2.0, _linePaint);
  }

  void _drawCornerFlags(Canvas canvas, IsoTransform iso) {
    const corners = [
      Vec2(PitchConstants.minX, PitchConstants.minY),
      Vec2(PitchConstants.maxX, PitchConstants.minY),
      Vec2(PitchConstants.maxX, PitchConstants.maxY),
      Vec2(PitchConstants.minX, PitchConstants.maxY),
    ];
    final polePaint = Paint()
      ..color = const Color(0xFFEEEEEE)
      ..strokeWidth = 1.5;
    final flagPaint = Paint()..color = const Color(0xFFFF5252);

    for (final c in corners) {
      final base = iso.worldToScreen(Vec3(c.x, c.y, 0));
      final top = iso.worldToScreen(Vec3(c.x, c.y, 0.85));
      canvas.drawLine(base, top, polePaint);
      canvas.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..lineTo(top.dx + 7, top.dy + 2)
          ..lineTo(top.dx, top.dy + 5.5)
          ..close(),
        flagPaint,
      );
    }
  }

  void paintGoal(
    Canvas canvas,
    IsoTransform iso, {
    required bool isLeftGoal,
  }) {
    final frontX = isLeftGoal ? PitchConstants.minX : PitchConstants.maxX;
    final backX = isLeftGoal
        ? PitchConstants.minX - PitchConstants.goalDepth
        : PitchConstants.maxX + PitchConstants.goalDepth;
    const minY = PitchConstants.goalMinY;
    const maxY = PitchConstants.goalMaxY;
    const h = PitchConstants.goalHeight;

    final flB = iso.worldToScreen(Vec3(frontX, minY, 0));
    final frB = iso.worldToScreen(Vec3(frontX, maxY, 0));
    final flT = iso.worldToScreen(Vec3(frontX, minY, h));
    final frT = iso.worldToScreen(Vec3(frontX, maxY, h));

    final blB = iso.worldToScreen(Vec3(backX, minY, 0));
    final brB = iso.worldToScreen(Vec3(backX, maxY, 0));
    final blT = iso.worldToScreen(Vec3(backX, minY, h * 0.88));
    final brT = iso.worldToScreen(Vec3(backX, maxY, h * 0.88));

    canvas.drawPath(
      Path()..addPolygon([flB, frB, brB, blB], true),
      Paint()..color = const Color(0x33000000),
    );

    final panels = [
      Path()..addPolygon([blB, brB, brT, blT], true),
      Path()..addPolygon([flB, blB, blT, flT], true),
      Path()..addPolygon([frB, brB, brT, frT], true),
      Path()..addPolygon([flT, frT, brT, blT], true),
    ];
    for (final p in panels) {
      canvas.drawPath(p, _netFill);
      canvas.drawPath(p, _netGrid);
    }

    const steps = 6;
    for (var i = 1; i < steps; i++) {
      final y = minY + (maxY - minY) * (i / steps);
      canvas.drawLine(
        iso.worldToScreen(Vec3(backX, y, 0)),
        iso.worldToScreen(Vec3(backX, y, h * 0.88)),
        _netGrid,
      );
      canvas.drawLine(
        iso.worldToScreen(Vec3(frontX, y, h)),
        iso.worldToScreen(Vec3(backX, y, h * 0.88)),
        _netGrid,
      );
    }

    final postPaint = Paint()
      ..color = const Color(0xFFFDFDFD)
      ..strokeWidth = (iso.scale * 0.14).clamp(2.4, 4.8)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(flB, flT, postPaint);
    canvas.drawLine(frB, frT, postPaint);
    canvas.drawLine(flT, frT, postPaint);
  }

  void _drawGroundQuad(
    Canvas canvas,
    IsoTransform iso,
    double x0,
    double y0,
    double x1,
    double y1,
    Paint paint,
  ) {
    final path = Path()
      ..addPolygon([
        iso.groundToScreen(Vec2(x0, y0)),
        iso.groundToScreen(Vec2(x1, y0)),
        iso.groundToScreen(Vec2(x1, y1)),
        iso.groundToScreen(Vec2(x0, y1)),
      ], true);
    canvas.drawPath(path, paint);
  }

  void _drawProjectedArc(
    Canvas canvas,
    IsoTransform iso,
    Vec2 center,
    double radius,
    double startAngle,
    double endAngle,
    Paint paint,
  ) {
    const segments = 26;
    final path = Path();
    for (var i = 0; i <= segments; i++) {
      final angle = startAngle + (endAngle - startAngle) * (i / segments);
      final pt = Vec2(
        center.x + math.cos(angle) * radius,
        center.y + math.sin(angle) * radius,
      );
      final screen = iso.groundToScreen(pt);
      if (i == 0) {
        path.moveTo(screen.dx, screen.dy);
      } else {
        path.lineTo(screen.dx, screen.dy);
      }
    }
    canvas.drawPath(path, paint);
  }
}

abstract final class ColorsLike {
  static const Color whiteSoft = Color(0xFFE8EEF5);
}
