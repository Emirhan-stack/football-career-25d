import 'dart:math' as math;
import 'dart:ui';

import '../../core/math/iso.dart';
import '../../domain/models/match.dart';

/// Renders immediate (<50ms) touch feedback rings, goal flashes, and celebration confetti.
class EffectsRenderer {
  const EffectsRenderer();

  void paintTapFeedbacks(
    Canvas canvas,
    IsoTransform iso,
    List<TapFeedback> feedbacks,
  ) {
    for (final fb in feedbacks) {
      final progress = (1.0 - (fb.ttl / 0.45)).clamp(0.0, 1.0);
      final alpha = ((1.0 - progress) * 220).round().clamp(0, 255);
      final screen = iso.groundToScreen(fb.worldPos);
      final scale = (iso.scale / 18.0) * iso.depthScale(fb.worldPos.x, fb.worldPos.y);

      final color = switch (fb.kind) {
        TapFeedbackKind.moveRing => Color.fromARGB(alpha, 64, 196, 255),
        TapFeedbackKind.passHighlight => Color.fromARGB(alpha, 255, 213, 79),
        TapFeedbackKind.goalFlash => Color.fromARGB(alpha, 255, 112, 67),
        TapFeedbackKind.tackleRing => Color.fromARGB(alpha, 239, 83, 80),
      };

      final radius = (8.0 + progress * 14.0) * scale;
      canvas.drawOval(
        Rect.fromCenter(center: screen, width: radius * 2.0, height: radius * 1.08),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
      canvas.drawCircle(screen, 2.5 * scale, Paint()..color = color);
    }
  }

  void paintGoalCelebrationParticles(
    Canvas canvas,
    Size size,
    double phaseTimerSeconds,
  ) {
    final t = (1.85 - phaseTimerSeconds).clamp(0.0, 1.85);
    const count = 28;
    const palette = [
      Color(0xFFFFD54F),
      Color(0xFF40C4FF),
      Color(0xFFFF5252),
      Color(0xFF69F0AE),
    ];

    for (var i = 0; i < count; i++) {
      final angle = (i / count) * math.pi * 2.0;
      final speed = 90.0 + (i % 5) * 35.0;
      final dx = size.width * 0.5 + math.cos(angle) * speed * t;
      final dy = size.height * 0.42 + math.sin(angle) * speed * t * 0.6 + t * t * 45.0;
      final fade = (1.0 - (t / 1.85)).clamp(0.0, 1.0);
      final c = palette[i % palette.length].withAlpha((fade * 230).round());
      canvas.drawCircle(Offset(dx, dy), 4.0, Paint()..color = c);
    }
  }
}
