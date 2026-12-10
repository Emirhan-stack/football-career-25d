import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../../core/math/isometric_projection.dart';
import '../../core/math/vec2.dart';
import '../../core/math/vec3.dart';
import '../../core/utilities/color_utils.dart';
import '../../domain/models/match.dart';
import '../../domain/models/team.dart';

/// Renders 2.5D depth-scaled footballers with shadows, directional facing,
/// stride animations, kit colors, and active selection indicators.
class PlayerRenderer {
  const PlayerRenderer();

  void paintMoveTarget(
    Canvas canvas,
    IsometricProjection proj,
    Vec2 target,
  ) {
    final screen = proj.groundToScreen(target);
    final scale = proj.scaleAt(target.x, target.y) * (proj.zoom / 18.0);
    final r = (10.0 * scale).clamp(6.0, 16.0);

    canvas.drawOval(
      Rect.fromCenter(center: screen, width: r * 2.0, height: r * 1.1),
      Paint()
        ..color = const Color(0xAA40C4FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.drawCircle(
      screen,
      2.6,
      Paint()..color = const Color(0xFF40C4FF),
    );
  }

  void paintPlayer(
    Canvas canvas,
    IsometricProjection proj,
    MatchPlayerState state, {
    required Team team,
    required bool isSelected,
    required bool hasBall,
  }) {
    final pos = state.position;
    final groundPos = proj.groundToScreen(pos);
    final scale = (proj.zoom / 18.0) * proj.scaleAt(pos.x, pos.y);

    // 1. Ground contact shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: groundPos.translate(2.0 * scale, 1.5 * scale),
        width: 22.0 * scale,
        height: 11.0 * scale,
      ),
      Paint()..color = const Color(0x55000000),
    );

    // 2. Selection ring under controlled player
    if (isSelected) {
      final ringColor = hasBall
          ? const Color(0xFFFFD54F)
          : const Color(0xFF40C4FF);
      canvas.drawOval(
        Rect.fromCenter(
          center: groundPos,
          width: 30.0 * scale,
          height: 15.0 * scale,
        ),
        Paint()
          ..color = ringColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 * scale.clamp(0.8, 1.6),
      );
    }

    // 3. Kit colors
    final kitPrimary = state.isGoalkeeper
        ? ColorUtils.fromHex(team.gkColorHex)
        : ColorUtils.fromHex(team.primaryColorHex);
    final kitSecondary = ColorUtils.fromHex(team.secondaryColorHex);
    final kitDark = ColorUtils.darken(kitPrimary, 0.25);

    final speed = state.velocity.length;
    final stride = speed > 0.35 ? math.sin(state.animTime * 2.2) : 0.0;
    final bounce = speed > 0.35 ? stride.abs() * 1.8 * scale : 0.0;

    // Facing vector projected into screen-space X/Y to orient arms, head & gaze
    final facingTarget = proj.groundToScreen(pos + state.facing);
    final screenFacing = (facingTarget - groundPos);
    final facingLen = screenFacing.distance;
    final fx = facingLen > 1e-4 ? screenFacing.dx / facingLen : 1.0;
    final fy = facingLen > 1e-4 ? screenFacing.dy / facingLen : 0.0;

    // 4. Legs & boots (animated stride)
    final legSpread = 3.5 * scale;
    final strideOffset = stride * 4.5 * scale;
    final bootPaint = Paint()..color = const Color(0xFF1E1E1E);
    final sockPaint = Paint()..color = kitSecondary;

    final leftFoot = groundPos.translate(-legSpread + fx * strideOffset, fy * strideOffset * 0.5);
    final rightFoot = groundPos.translate(legSpread - fx * strideOffset, -fy * strideOffset * 0.5);
    final hipCenter = groundPos.translate(0, -10.5 * scale - bounce);

    final legStroke = Paint()
      ..color = const Color(0xFFD7A882)
      ..strokeWidth = 3.4 * scale
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(hipCenter.translate(-2.4 * scale, 0), leftFoot, legStroke);
    canvas.drawLine(hipCenter.translate(2.4 * scale, 0), rightFoot, legStroke);
    canvas.drawCircle(leftFoot, 2.3 * scale, bootPaint);
    canvas.drawCircle(rightFoot, 2.3 * scale, bootPaint);
    canvas.drawCircle(leftFoot.translate(0, -2.5 * scale), 1.7 * scale, sockPaint);
    canvas.drawCircle(rightFoot.translate(0, -2.5 * scale), 1.7 * scale, sockPaint);

    // 5. Shorts
    final shortsRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: hipCenter.translate(0, -1.5 * scale),
        width: 11.5 * scale,
        height: 6.5 * scale,
      ),
      Radius.circular(2.5 * scale),
    );
    canvas.drawRRect(shortsRect, Paint()..color = kitDark);

    // 6. Torso (2.5D shaded jersey)
    final torsoCenter = groundPos.translate(0, -18.0 * scale - bounce);
    final torsoRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: torsoCenter,
        width: 13.5 * scale,
        height: 12.5 * scale,
      ),
      Radius.circular(3.5 * scale),
    );
    canvas.drawRRect(torsoRect, Paint()..color = kitPrimary);

    // Center jersey stripe / accent
    canvas.drawRect(
      Rect.fromCenter(
        center: torsoCenter,
        width: 3.6 * scale,
        height: 11.5 * scale,
      ),
      Paint()..color = kitSecondary.withAlpha(217),
    );

    // Subtle 2.5D outline for readability against grass
    canvas.drawRRect(
      torsoRect,
      Paint()
        ..color = const Color(0x55000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // 7. Arms
    final armPaint = Paint()
      ..color = kitPrimary
      ..strokeWidth = 2.8 * scale
      ..strokeCap = StrokeCap.round;
    final armSwing = stride * 3.0 * scale;
    canvas.drawLine(
      torsoCenter.translate(-6.5 * scale, -3.5 * scale),
      torsoCenter.translate(-8.0 * scale - armSwing * 0.4, 3.0 * scale + armSwing),
      armPaint,
    );
    canvas.drawLine(
      torsoCenter.translate(6.5 * scale, -3.5 * scale),
      torsoCenter.translate(8.0 * scale + armSwing * 0.4, 3.0 * scale - armSwing),
      armPaint,
    );

    // 8. Head & directional gaze
    final headCenter = proj.worldToScreen(Vec3(pos.x, pos.y, 1.55)).translate(0, -bounce * 0.6);
    canvas.drawCircle(
      headCenter,
      5.2 * scale,
      Paint()..color = const Color(0xFFE0AC82),
    );
    // Hair cap
    canvas.drawArc(
      Rect.fromCircle(center: headCenter.translate(0, -0.8 * scale), radius: 5.2 * scale),
      math.pi,
      math.pi,
      true,
      Paint()..color = const Color(0xFF2B211B),
    );
    // Directional eye dot showing facing direction
    canvas.drawCircle(
      headCenter.translate(fx * 2.2 * scale, fy * 1.4 * scale + 0.5 * scale),
      1.1 * scale,
      Paint()..color = const Color(0xFF1A1A1A),
    );

    // 9. Compact nameplate for controlled player or ball carrier
    if (isSelected || hasBall) {
      final surname = state.player.name.split(' ').last;
      final tp = TextPainter(
        text: TextSpan(
          text: surname,
          style: TextStyle(
            color: isSelected ? const Color(0xFFFFFFFF) : const Color(0xFFFFF59D),
            fontSize: (9.5 * scale).clamp(8.0, 12.0),
            fontWeight: FontWeight.w700,
            shadows: const [
              Shadow(color: Color(0xCC000000), blurRadius: 3),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        headCenter.translate(-tp.width * 0.5, -15.5 * scale),
      );
    }
  }
}
