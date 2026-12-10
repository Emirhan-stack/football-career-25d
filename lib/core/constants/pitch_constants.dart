import '../math/vec2.dart';

/// Centered pitch coordinates (meters) matching 40m x 20m 5v5 futsal standard.
/// Origin (0, 0) is the center spot; x is goal-to-goal [-20, +20],
/// y is sideline-to-sideline [-10, +10].
abstract final class PitchConstants {
  static const double length = 40.0;
  static const double width = 20.0;
  static const double halfLength = length * 0.5; // 20.0
  static const double halfWidth = width * 0.5;   // 10.0

  static const double minX = -halfLength; // -20.0
  static const double maxX = halfLength;  // +20.0
  static const double minY = -halfWidth;  // -10.0
  static const double maxY = halfWidth;   // +10.0

  static const Vec2 center = Vec2.zero;

  static const double goalWidth = 3.0;
  static const double goalHalfWidth = goalWidth * 0.5; // 1.5
  static const double goalMinY = -goalHalfWidth;
  static const double goalMaxY = goalHalfWidth;
  static const double goalDepth = 1.4;
  static const double goalHeight = 2.0;

  // 6m radius semicircle penalty arc around each goal center
  static const double penaltyArcRadius = 6.0;
  static const double goalAreaRadius = 2.6;
  static const double centerCircleRadius = 3.5;
  static const double cornerArcRadius = 0.85;
  static const double penaltySpotDistance = 5.0;

  static const Vec2 leftGoalCenter = Vec2(minX, 0.0);
  static const Vec2 rightGoalCenter = Vec2(maxX, 0.0);

  static const Vec2 leftPenaltySpot = Vec2(minX + penaltySpotDistance, 0.0);
  static const Vec2 rightPenaltySpot = Vec2(maxX - penaltySpotDistance, 0.0);
}
