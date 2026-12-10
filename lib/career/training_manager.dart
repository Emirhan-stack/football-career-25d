import '../domain/models/player.dart';

/// Handles weekly player growth and aging progression (Stage 5 expansion).
class TrainingManager {
  Player applyWeeklyTraining(Player player) {
    if (player.overall >= player.potential || player.age >= 30) {
      return player;
    }
    return player.copyWith(
      overall: (player.overall + 1).clamp(60, player.potential),
    );
  }
}
