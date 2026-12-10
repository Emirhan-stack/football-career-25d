/// Global physics, timing, and input constants from the Technical Design Document.
abstract final class GameConfig {
  static const double fixedDt = 1.0 / 60.0;
  static const double halfDurationSeconds = 90.0; // 2 x 90s = 3 min match
  static const double totalMatchSeconds = halfDurationSeconds * 2.0;
  static const int aiUpdateTicks = 6; // 10 Hz (every 6th 60 Hz tick)
  static const int roleUpdateTicks = 12; // 5 Hz
  static const int tacticUpdateTicks = 30; // 2 Hz

  // Player geometry & kinematics (Section 3.1 & 3.4)
  static const double playerRadius = 0.40;
  static const double playerAcceleration = 14.0;
  static const double playerDeceleration = 18.0;
  static const double playerTurnSpeedRad = 9.42477796; // 540 deg/s
  static const double possessionRange = 0.60;
  static const double tackleRange = 1.00;
  static const double failedTackleStumbleSeconds = 0.60;
  static const double tackleCooldownSeconds = 0.85;

  // Ball physics (Section 3.1 & 3.5)
  static const double ballRadius = 0.11;
  static const double gravity = 12.0;
  static const double groundFrictionRate = 0.90; // exp(-0.9 * dt)
  static const double bounceRestitution = 0.55;
  static const double postRestitution = 0.60;
  static const double maxControlBallSpeed = 16.5;

  // Contextual tap hit detection (Section 4)
  static const double tapPlayerHitRadius = 1.25;
  static const double tapGoalHitRadius = 2.6;
  static const double selectionLockSeconds = 0.30;
  static const double doubleTapWindowSeconds = 0.15;

  // Replay buffer
  static const double replayDurationSeconds = 4.0;
  static const int replayMaxSnapshots = 120;
}
