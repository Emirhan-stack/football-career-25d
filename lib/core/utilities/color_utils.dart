import 'dart:ui' show Color;

/// Helpers for parsing hex colors and shading 2.5D kit/grass colors.
abstract final class ColorUtils {
  static Color fromHex(String hex) {
    final sanitized = hex.replaceFirst('#', '').trim();
    if (sanitized.length == 6) {
      return Color(int.parse('FF$sanitized', radix: 16));
    }
    if (sanitized.length == 8) {
      return Color(int.parse(sanitized, radix: 16));
    }
    return const Color(0xFF1E88E5);
  }

  static Color darken(Color color, [double amount = 0.2]) {
    return Color.lerp(color, const Color(0xFF000000), amount.clamp(0.0, 1.0)) ??
        color;
  }

  static Color lighten(Color color, [double amount = 0.2]) {
    return Color.lerp(color, const Color(0xFFFFFFFF), amount.clamp(0.0, 1.0)) ??
        color;
  }
}
