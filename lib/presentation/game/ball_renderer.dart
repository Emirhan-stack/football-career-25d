import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show Alignment, RadialGradient;

import '../../core/math/iso.dart';
import '../../core/math/vec3.dart';
import '../../domain/models/match.dart';

/// Renders the match ball with Section 6.4 height-scaled shadow (1 / (1 + z * 0.25)),
/// motion trail, and speed-proportional spin seam.
class BallRenderer {
  const BallRenderer();

  void paintBall(
    Canvas canvas,
    IsoTransform iso, {
    required BallState runtimeBall,
    required Vec3 position,
    required double spinPhase,
  }) {
    final scale = (iso.scale / 18.0) * iso.depthScale(position.x, position.y);

    // 1. Shot / air motion trail
    if (runtimeBall.trail.length > 1) {
      for (var i = 0; i < runtimeBall.trail.length; i++) {
        final t = (i + 1) / runtimeBall.trail.length;
        final pt = iso.worldToScreen(runtimeBall.trail[i]);
        canvas.drawCircle(
          pt,
          (3.2 * scale * t).clamp(1.2, 5.0),
          Paint()..color = Color.fromRGBO(255, 255, 255, 0.16 * t),
        );
      }
    }

    // 2. Ground shadow scaled by 1 / (1 + z * 0.25)
    final groundPos = iso.worldToScreen(Vec3(position.x, position.y, 0.0));
    final shadowFactor = 1.0 / (1.0 + math.max(0.0, position.z) * 0.25);
    final shadowAlpha = (0.44 * shadowFactor).clamp(0.12, 0.44);
    canvas.drawOval(
      Rect.fromCenter(
        center: groundPos.translate(1.4 * scale, 0.9 * scale),
        width: 10.5 * scale * shadowFactor,
        height: 5.8 * scale * shadowFactor,
      ),
      Paint()..color = Color.fromRGBO(0, 0, 0, shadowAlpha),
    );

    // 3. Ball body at height z
    final ballPos = iso.worldToScreen(position);
    final radius = (4.3 * scale * (1.0 + (position.z / 6.0).clamp(0.0, 0.15)))
        .clamp(3.0, 8.2);
    final ballRect = Rect.fromCircle(center: ballPos, radius: radius);

    canvas.drawCircle(
      ballPos,
      radius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.35),
          colors: [
            Color(0xFFFFFFFF),
            Color(0xFFE0E0E0),
            Color(0xFF9E9E9E),
          ],
        ).createShader(ballRect),
    );

    final patchOffset = Offset(
      math.cos(spinPhase) * radius * 0.42,
      math.sin(spinPhase) * radius * 0.28,
    );
    canvas.drawCircle(
      ballPos + patchOffset,
      radius * 0.34,
      Paint()..color = const Color(0xFF212121),
    );

    canvas.drawCircle(
      ballPos,
      radius,
      Paint()
        ..color = const Color(0x88000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85,
    );
  }
}
