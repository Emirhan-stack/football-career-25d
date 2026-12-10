import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../../core/math/iso.dart';
import '../../core/math/vec2.dart';
import '../../core/math/vec3.dart';
import '../../core/utilities/color_utils.dart';
import '../../domain/models/match.dart';
import '../../domain/models/team.dart';

/// Parametric 8-direction 2.5D footballer renderer with skin/hair/boot variants,
/// jersey numbers, pose animations, off-screen indicator, and optional AI debug overlay.
class PlayerRenderer {
  static const List<Color> _skinTones = [
    Color(0xFFF3C6A5),
    Color(0xFFE5B28A),
    Color(0xFFD2996C),
    Color(0xFFB5784B),
    Color(0xFF8D5534),
    Color(0xFF5D3822),
  ];

  static const List<Color> _hairColors = [
    Color(0xFF1A1614),
    Color(0xFF3E2723),
    Color(0xFF5D4037),
    Color(0xFFC89B54),
    Color(0xFF212121),
    Color(0xFF8D6E63),
    Color(0xFFD7CCC8),
    Color(0xFF4E342E),
  ];

  static const List<Color> _bootColors = [
    Color(0xFF141414),
    Color(0xFFE53935),
    Color(0xFF00ACC1),
    Color(0xFFFDD835),
  ];

  const PlayerRenderer();

  void paintPlayer(
    Canvas canvas,
    IsoTransform iso, {
    required MatchPlayerState runtimeState,
    required PlayerSnapshot snapshot,
    required Team team,
    required bool isSelected,
    required bool hasBall,
    required bool showDebugAi,
  }) {
    final pos = snapshot.position;
    final groundPos = iso.groundToScreen(pos);
    final scale = (iso.scale / 18.0) * iso.depthScale(pos.x, pos.y);

    // 1. Ground contact oval shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: groundPos.translate(2.0 * scale, 1.5 * scale),
        width: 21.0 * scale,
        height: 10.5 * scale,
      ),
      Paint()..color = const Color(0x5A000000),
    );

    // 2. Selection ring under controlled player
    if (isSelected) {
      final ringColor = hasBall
          ? const Color(0xFFFFD54F)
          : const Color(0xFF40C4FF);
      canvas.drawOval(
        Rect.fromCenter(
          center: groundPos,
          width: 29.0 * scale,
          height: 14.5 * scale,
        ),
        Paint()
          ..color = ringColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = (2.4 * scale).clamp(1.6, 3.8),
      );
    }

    // 3. Variants & kit colors
    final p = runtimeState.player;
    final skin = _skinTones[p.skinVariant];
    final hair = _hairColors[p.hairVariant];
    final boot = _bootColors[p.bootVariant];
    final kitPrimary = runtimeState.isGoalkeeper
        ? ColorUtils.fromHex(team.gkColorHex)
        : ColorUtils.fromHex(team.primaryColorHex);
    final kitSecondary = ColorUtils.fromHex(team.secondaryColorHex);
    final kitDark = ColorUtils.darken(kitPrimary, 0.28);

    // Snap facing to 8 directions (45° steps) for crisp isometric readability
    final rawAngle = math.atan2(snapshot.facing.y, snapshot.facing.x);
    final snappedAngle = (rawAngle / (math.pi / 4.0)).round() * (math.pi / 4.0);
    final facingDir = Vec2(math.cos(snappedAngle), math.sin(snappedAngle));
    final screenFacing = iso.groundToScreen(pos + facingDir) - groundPos;
    final facingLen = screenFacing.distance;
    final fx = facingLen > 1e-4 ? screenFacing.dx / facingLen : 1.0;
    final fy = facingLen > 1e-4 ? screenFacing.dy / facingLen : 0.0;

    // Pose kinematics
    final speed = snapshot.velocity.length;
    final stride = speed > 0.25 ? math.sin(snapshot.animTime * 2.3) : 0.0;
    final bounce = switch (snapshot.pose) {
      PlayerActionPose.run => stride.abs() * 1.9 * scale,
      PlayerActionPose.celebrate => math.sin(snapshot.animTime * 5.0).abs() * 4.5 * scale,
      _ => 0.0,
    };

    final tiltX = switch (snapshot.pose) {
      PlayerActionPose.tackle => fx * 6.5 * scale,
      PlayerActionPose.dive => fx * 8.0 * scale,
      PlayerActionPose.stumble => math.sin(snapshot.animTime * 14.0) * 3.0 * scale,
      _ => 0.0,
    };
    final dropY = switch (snapshot.pose) {
      PlayerActionPose.tackle => 4.2 * scale,
      PlayerActionPose.dive => 5.0 * scale,
      _ => 0.0,
    };

    // 4. Legs & boots
    final legSpread = 3.2 * scale;
    final kickExt = snapshot.pose == PlayerActionPose.kick ? 5.5 * scale : 0.0;
    final strideOffset = stride * 4.4 * scale;

    final leftFoot = groundPos.translate(
      -legSpread + fx * (strideOffset + kickExt),
      fy * (strideOffset + kickExt) * 0.45,
    );
    final rightFoot = groundPos.translate(
      legSpread - fx * strideOffset,
      -fy * strideOffset * 0.45,
    );
    final hipCenter = groundPos.translate(tiltX * 0.5, -10.0 * scale - bounce + dropY);

    final legStroke = Paint()
      ..color = skin
      ..strokeWidth = 3.2 * scale
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(hipCenter.translate(-2.2 * scale, 0), leftFoot, legStroke);
    canvas.drawLine(hipCenter.translate(2.2 * scale, 0), rightFoot, legStroke);
    canvas.drawCircle(leftFoot, 2.2 * scale, Paint()..color = boot);
    canvas.drawCircle(rightFoot, 2.2 * scale, Paint()..color = boot);
    canvas.drawCircle(leftFoot.translate(0, -2.2 * scale), 1.6 * scale, Paint()..color = kitSecondary);
    canvas.drawCircle(rightFoot.translate(0, -2.2 * scale), 1.6 * scale, Paint()..color = kitSecondary);

    // 5. Shorts
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: hipCenter.translate(0, -1.5 * scale),
          width: 11.2 * scale,
          height: 6.2 * scale,
        ),
        Radius.circular(2.4 * scale),
      ),
      Paint()..color = kitDark,
    );

    // 6. Torso jersey + stripe + number
    final torsoCenter = groundPos.translate(tiltX, -17.5 * scale - bounce + dropY);
    final torsoRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: torsoCenter,
        width: 13.0 * scale,
        height: 12.0 * scale,
      ),
      Radius.circular(3.4 * scale),
    );
    canvas.drawRRect(torsoRect, Paint()..color = kitPrimary);
    canvas.drawRect(
      Rect.fromCenter(
        center: torsoCenter,
        width: 3.4 * scale,
        height: 11.0 * scale,
      ),
      Paint()..color = kitSecondary.withAlpha(215),
    );
    canvas.drawRRect(
      torsoRect,
      Paint()
        ..color = const Color(0x55000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    // Jersey number
    final numPainter = TextPainter(
      text: TextSpan(
        text: '${p.jerseyNumber}',
        style: TextStyle(
          color: const Color(0xFFFFFFFF),
          fontSize: (7.5 * scale).clamp(6.5, 10.0),
          fontWeight: FontWeight.w900,
          shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 2)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    numPainter.paint(
      canvas,
      torsoCenter.translate(-numPainter.width * 0.5, -numPainter.height * 0.5),
    );

    // 7. Arms (raised in celebration, stretched in dive, swinging in run)
    final armPaint = Paint()
      ..color = kitPrimary
      ..strokeWidth = 2.6 * scale
      ..strokeCap = StrokeCap.round;
    final armLift = snapshot.pose == PlayerActionPose.celebrate ? -8.5 * scale : 2.8 * scale;
    final armSwing = stride * 2.8 * scale;
    canvas.drawLine(
      torsoCenter.translate(-6.2 * scale, -3.2 * scale),
      torsoCenter.translate(-8.0 * scale - armSwing * 0.4, armLift + armSwing),
      armPaint,
    );
    canvas.drawLine(
      torsoCenter.translate(6.2 * scale, -3.2 * scale),
      torsoCenter.translate(8.0 * scale + armSwing * 0.4, armLift - armSwing),
      armPaint,
    );

    // 8. Head + hair + directional gaze
    final headCenter = iso
        .worldToScreen(Vec3(pos.x, pos.y, 1.50))
        .translate(tiltX * 1.1, -bounce * 0.6 + dropY);
    canvas.drawCircle(headCenter, 5.0 * scale, Paint()..color = skin);
    canvas.drawArc(
      Rect.fromCircle(center: headCenter.translate(0, -0.7 * scale), radius: 5.0 * scale),
      math.pi,
      math.pi,
      true,
      Paint()..color = hair,
    );
    canvas.drawCircle(
      headCenter.translate(fx * 2.1 * scale, fy * 1.3 * scale + 0.5 * scale),
      1.0 * scale,
      Paint()..color = const Color(0xFF1A1A1A),
    );

    // 9. Compact nameplate for active/ball-carrying player
    if (isSelected || hasBall) {
      final surname = p.name.split(' ').last;
      final tp = TextPainter(
        text: TextSpan(
          text: surname,
          style: TextStyle(
            color: isSelected ? const Color(0xFFFFFFFF) : const Color(0xFFFFF59D),
            fontSize: (9.5 * scale).clamp(8.0, 12.0),
            fontWeight: FontWeight.w700,
            shadows: const [Shadow(color: Color(0xDD000000), blurRadius: 3)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, headCenter.translate(-tp.width * 0.5, -15.0 * scale));
    }

    // 10. Optional AI debug overlay (Section 5.8)
    if (showDebugAi && runtimeState.aiTarget != null) {
      final targetScreen = iso.groundToScreen(runtimeState.aiTarget!);
      canvas.drawLine(
        groundPos,
        targetScreen,
        Paint()
          ..color = const Color(0x88FFEB3B)
          ..strokeWidth = 1.2,
      );
      final dbg = TextPainter(
        text: TextSpan(
          text: '${runtimeState.aiActionLabel} (${runtimeState.aiUtilityScore.toStringAsFixed(1)})',
          style: const TextStyle(color: Color(0xFFFFEB3B), fontSize: 8.5),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      dbg.paint(canvas, groundPos.translate(-dbg.width * 0.5, 6));
    }
  }
}
