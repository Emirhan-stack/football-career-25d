import '../math/vec2.dart';

/// Pitch geometry constants in meters for a 5v5 arena.
abstract final class PitchConstants {
  static const double length = 40.0;
  static const double width = 24.0;
  static const double halfLength = length * 0.5;
  static const double halfWidth = width * 0.5;

  static const Vec2 center = Vec2(halfLength, halfWidth);

  static const double goalWidth = 4.4;
  static const double goalHalfWidth = goalWidth * 0.5;
  static const double goalMinY = halfWidth - goalHalfWidth;
  static const double goalMaxY = halfWidth + goalHalfWidth;
  static const double goalDepth = 1.6;
  static const double goalHeight = 2.1;

  static const double penaltyAreaDepth = 6.2;
  static const double penaltyAreaHalfWidth = 5.5;
  static const double penaltyAreaMinY = halfWidth - penaltyAreaHalfWidth;
  static const double penaltyAreaMaxY = halfWidth + penaltyAreaHalfWidth;

  static const double goalAreaDepth = 2.8;
  static const double goalAreaHalfWidth = 3.2;

  static const double centerCircleRadius = 4.0;
  static const double cornerArcRadius = 1.0;

  static const double penaltySpotDistance = 4.8;
  static const Vec2 leftPenaltySpot = Vec2(penaltySpotDistance, halfWidth);
  static const Vec2 rightPenaltySpot =
      Vec2(length - penaltySpotDistance, halfWidth);

  static const Vec2 leftGoalCenter = Vec2(0.0, halfWidth);
  static const Vec2 rightGoalCenter = Vec2(length, halfWidth);

  static const double touchMargin = 2.5;
}
