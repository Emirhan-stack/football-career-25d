import 'dart:math' as math;

import 'vec2.dart';

/// Immutable 3D vector where (x, y) is the pitch plane and z is vertical height.
class Vec3 {
  final double x;
  final double y;
  final double z;

  const Vec3(this.x, this.y, this.z);

  static const Vec3 zero = Vec3(0.0, 0.0, 0.0);

  Vec2 get xy => Vec2(x, y);

  Vec3 operator +(Vec3 other) => Vec3(x + other.x, y + other.y, z + other.z);
  Vec3 operator -(Vec3 other) => Vec3(x - other.x, y - other.y, z - other.z);
  Vec3 operator *(double scalar) => Vec3(x * scalar, y * scalar, z * scalar);

  double get length => math.sqrt(x * x + y * y + z * z);

  Vec3 copyWith({double? x, double? y, double? z}) {
    return Vec3(x ?? this.x, y ?? this.y, z ?? this.z);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Vec3 && x == other.x && y == other.y && z == other.z;

  @override
  int get hashCode => Object.hash(x, y, z);

  @override
  String toString() =>
      'Vec3(${x.toStringAsFixed(2)}, ${y.toStringAsFixed(2)}, ${z.toStringAsFixed(2)})';
}
