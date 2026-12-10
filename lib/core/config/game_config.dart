/// Global engine and gameplay tuning configuration.
abstract final class GameConfig {
  static const double fixedTimeStep = 1.0 / 60.0;
  static const int defaultMatchDurationSeconds = 120; // 2-minute 5v5 halves/match
  static const int playersPerTeamOnPitch = 5;

  // Player physics
  static const double playerRadius = 0.52;
  static const double minPlayerSpeed = 4.4;
  static const double maxPlayerSpeed = 6.6;
  static const double playerAcceleration = 18.0;
  static const double possessionRadius = 0.88;
  static const double tackleRange = 1.45;
  static const double tackleCooldownSeconds = 0.95;

  // Ball physics
  static const double ballRadius = 0.23;
  static const double gravity = 19.5;
  static const double groundFriction = 2.35;
  static const double airDrag = 0.35;
  static const double bounceRestitution = 0.58;

  // Touch input thresholds (world meters)
  static const double tapTeammateRadius = 2.1;
  static const double tapOpponentRadius = 2.0;
  static const double tapGoalRadius = 3.6;

  // Match simulation
  static const int simulatedMatchMinutes = 90;
}
