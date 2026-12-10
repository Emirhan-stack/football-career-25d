import 'dart:math' as math;

/// Immutable 2D vector used for pitch-plane logic coordinates (meters).
class Vec2 {
  final double x;
  final double y;

  const Vec2(this.x, this.y);

  static const Vec2 zero = Vec2(0.0, 0.0);

  Vec2 operator +(Vec2 other) => Vec2(x + other.x, y + other.y);
  Vec2 operator -(Vec2 other) => Vec2(x - other.x, y - other.y);
  Vec2 operator *(double scalar) => Vec2(x * scalar, y * scalar);
  Vec2 operator /(double scalar) => Vec2(x / scalar, y / scalar);
  Vec2 operator -() => Vec2(-x, -y);

  double get lengthSquared => x * x + y * y;
  double get length => math.sqrt(lengthSquared);

  double distanceTo(Vec2 other) => (this - other).length;
  double distanceSquaredTo(Vec2 other) => (this - other).lengthSquared;

  double dot(Vec2 other) => x * other.x + y * other.y;

  Vec2 normalized() {
    final len = length;
    if (len < 1e-6) return Vec2.zero;
    return Vec2(x / len, y / len);
  }

  Vec2 clampedLength(double maxLength) {
    final len = length;
    if (len <= maxLength || len < 1e-6) return this;
    return this * (maxLength / len);
  }

  Vec2 lerp(Vec2 other, double t) {
    return Vec2(x + (other.x - x) * t, y + (other.y - y) * t);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Vec2 && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Vec2(${x.toStringAsFixed(2)}, ${y.toStringAsFixed(2)})';
}
