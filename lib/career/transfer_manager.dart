import '../domain/models/player.dart';
import '../domain/models/team.dart';

/// Handles player market valuation and transfer execution (Stage 5 expansion).
class TransferManager {
  int estimateValueMillions(Player player) {
    final ageFactor = player.age <= 23
        ? 1.25
        : (player.age >= 32 ? 0.65 : 1.0);
    final base = ((player.overall - 55) * 1.1 + (player.potential - 60) * 0.4)
        .clamp(2.0, 140.0);
    return (base * ageFactor).round().clamp(1, 160);
  }

  bool canAfford(Team buyer, Player target) {
    return buyer.budgetMillions >= estimateValueMillions(target);
  }
}
