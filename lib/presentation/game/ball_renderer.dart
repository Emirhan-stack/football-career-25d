import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show Alignment, RadialGradient;

import '../../core/math/isometric_projection.dart';
import '../../core/math/vec3.dart';
import '../../domain/models/match.dart';

/// Renders the match ball with ground shadow scaling by height Z and spin patches.
class BallRenderer {
  const BallRenderer();

  void paintBall(
    Canvas canvas,
    IsometricProjection proj,
    BallState ball,
  ) {
    final groundPos = proj.worldToScreen(Vec3(ball.position.x, ball.position.y, 0.0));
    final ballPos = proj.worldToScreen(ball.position);
    final scale = (proj.zoom / 18.0) * proj.scaleAt(ball.position.x, ball.position.y);

    // Height-attenuated shadow
    final heightRatio = (ball.position.z / 4.5).clamp(0.0, 1.0);
    final shadowScale = 1.0 - heightRatio * 0.48;
    final shadowAlpha = (0.42 - heightRatio * 0.25).clamp(0.12, 0.45);
    canvas.drawOval(
      Rect.fromCenter(
        center: groundPos.translate(1.5 * scale, 1.0 * scale),
        width: 11.5 * scale * shadowScale,
        height: 6.2 * scale * shadowScale,
      ),
      Paint()..color = Color.fromRGBO(0, 0, 0, shadowAlpha),
    );

    // Ball body with 3D radial shading
    final radius = (4.6 * scale * (1.0 + heightRatio * 0.14)).clamp(3.2, 8.5);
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

    // Rotating pentagon seam detail
    final patchOffset = Offset(
      math.cos(ball.spinPhase) * radius * 0.42,
      math.sin(ball.spinPhase) * radius * 0.28,
    );
    canvas.drawCircle(
      ballPos + patchOffset,
      radius * 0.34,
      Paint()..color = const Color(0xFF212121),
    );

    // Crisp rim
    canvas.drawCircle(
      ballPos,
      radius,
      Paint()
        ..color = const Color(0x88000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
  }
}
