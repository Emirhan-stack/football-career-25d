import 'dart:math' as math;
import 'dart:ui';

import '../../core/math/iso.dart';
import '../../core/math/vec2.dart';
import '../../domain/models/match.dart';

/// Renders immediate (<50ms) touch feedback rings, green goal aim crosshair,
/// swipe-to-shoot trajectory preview, pass guidance arc, and celebration particles.
class EffectsRenderer {
  const EffectsRenderer();

  void paintTapFeedbacks(
    Canvas canvas,
    IsoTransform iso,
    List<TapFeedback> feedbacks,
  ) {
    for (final fb in feedbacks) {
      final progress = (1.0 - (fb.ttl / 0.45)).clamp(0.0, 1.0);
      final alpha = ((1.0 - progress) * 230).round().clamp(0, 255);
      final screen = iso.groundToScreen(fb.worldPos);
      final scale = (iso.scale / 18.0) * iso.depthScale(fb.worldPos.x, fb.worldPos.y);

      if (fb.kind == TapFeedbackKind.goalFlash) {
        // Green crosshair target like broadcast striker games
        final c = Color.fromARGB(alpha, 182, 255, 59);
        final r = (12.0 + progress * 6.0) * scale;
        final p = Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4;
        canvas.drawCircle(screen, r, p);
        canvas.drawLine(screen.translate(-r * 1.4, 0), screen.translate(r * 1.4, 0), p);
        canvas.drawLine(screen.translate(0, -r * 1.4), screen.translate(0, r * 1.4), p);
        continue;
      }

      final color = switch (fb.kind) {
        TapFeedbackKind.moveRing => Color.fromARGB(alpha, 64, 196, 255),
        TapFeedbackKind.passHighlight => Color.fromARGB(alpha, 212, 175, 55),
        TapFeedbackKind.tackleRing => Color.fromARGB(alpha, 239, 83, 80),
        TapFeedbackKind.goalFlash => Color.fromARGB(alpha, 182, 255, 59),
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

  /// Draws live swipe-to-shoot aiming line + crosshair when dragging a shot/pass.
  void paintAimPreview(
    Canvas canvas,
    IsoTransform iso, {
    required Vec2 originWorld,
    required Vec2 targetWorld,
    required double powerRatio,
  }) {
    final start = iso.groundToScreen(originWorld);
    final end = iso.groundToScreen(targetWorld);
    final color = Color.lerp(
          const Color(0xFFB6FF3B),
          const Color(0xFFFF5252),
          powerRatio.clamp(0.0, 1.0),
        ) ??
        const Color(0xFFB6FF3B);

    final linePaint = Paint()
      ..color = color.withAlpha(220)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    // Dotted trajectory line
    const segments = 10;
    for (var i = 0; i < segments; i += 2) {
      final t0 = i / segments;
      final t1 = (i + 1) / segments;
      canvas.drawLine(
        Offset.lerp(start, end, t0)!,
        Offset.lerp(start, end, t1)!,
        linePaint,
      );
    }

    // Target crosshair
    final crossPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;
    canvas.drawCircle(end, 13.0, crossPaint);
    canvas.drawLine(end.translate(-18, 0), end.translate(18, 0), crossPaint);
    canvas.drawLine(end.translate(0, -18), end.translate(0, 18), crossPaint);
  }

  /// Subtle gold pass-target ring under the best open teammate when carrying the ball.
  void paintPassTargetIndicator(
    Canvas canvas,
    IsoTransform iso,
    Vec2 teammatePos,
  ) {
    final screen = iso.groundToScreen(teammatePos);
    final scale = (iso.scale / 18.0) * iso.depthScale(teammatePos.x, teammatePos.y);
    canvas.drawOval(
      Rect.fromCenter(
        center: screen,
        width: 26.0 * scale,
        height: 13.0 * scale,
      ),
      Paint()
        ..color = const Color(0x99D4AF37)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }

  void paintGoalCelebrationParticles(
    Canvas canvas,
    Size size,
    double phaseTimerSeconds,
  ) {
    final t = (1.85 - phaseTimerSeconds).clamp(0.0, 1.85);
    const count = 32;
    const palette = [
      Color(0xFFD4AF37),
      Color(0xFFB6FF3B),
      Color(0xFF40C4FF),
      Color(0xFFFF5252),
    ];

    for (var i = 0; i < count; i++) {
      final angle = (i / count) * math.pi * 2.0;
      final speed = 95.0 + (i % 5) * 35.0;
      final dx = size.width * 0.5 + math.cos(angle) * speed * t;
      final dy = size.height * 0.42 + math.sin(angle) * speed * t * 0.6 + t * t * 45.0;
      final fade = (1.0 - (t / 1.85)).clamp(0.0, 1.0);
      final c = palette[i % palette.length].withAlpha((fade * 230).round());
      canvas.drawCircle(Offset(dx, dy), 4.2, Paint()..color = c);
    }
  }
}
