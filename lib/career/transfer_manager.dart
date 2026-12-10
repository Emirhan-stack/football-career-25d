import 'dart:math' as math;

import '../core/math/rng.dart';
import '../domain/models/player.dart';
import '../domain/models/team.dart';

class TransferOfferOutcome {
  final bool accepted;
  final int? counterPriceMillions;
  final String message;

  const TransferOfferOutcome({
    required this.accepted,
    this.counterPriceMillions,
    required this.message,
  });
}

/// Section 8.6 transfer valuation and 2-round club+player negotiation.
class TransferManager {
  /// V = 2.0 M€ * exp(0.11 * (ovr - 70)) * ageFactor * (1 + 0.012 * max(0, pot - ovr))
  double estimateValueMillions(Player player) {
    final ageFactor = player.age <= 20
        ? 1.30
        : (player.age <= 23
            ? 1.20
            : (player.age <= 27
                ? 1.00
                : (player.age <= 30
                    ? 0.80
                    : (player.age <= 33 ? 0.55 : 0.30))));
    final potBonus = 1.0 + 0.012 * math.max(0, player.potential - player.overall);
    final raw =
        2.0 * math.exp(0.11 * (player.overall - 70)) * ageFactor * potBonus;
    return raw.clamp(0.4, 80.0);
  }

  int estimateWeeklyWage(Player player) {
    return math.max(3000, (estimateValueMillions(player) * 4000).round());
  }

  bool canAfford(Team buyer, double priceMillions) {
    return buyer.budgetMillions >= priceMillions;
  }

  TransferOfferOutcome evaluateOffer({
    required Team buyer,
    required Team seller,
    required Player target,
    required double offerMillions,
    required int offeredWeeklyWage,
    required int negotiationRound,
    Rng? rng,
  }) {
    if (buyer.squad.length >= 10) {
      return const TransferOfferOutcome(
        accepted: false,
        message: 'Kadro limiti dolu (en fazla 10 oyuncu).',
      );
    }
    if (seller.squad.length <= 8) {
      return const TransferOfferOutcome(
        accepted: false,
        message: 'Satıcı kulüp minimum 8 oyuncu sınırının altına düşemez.',
      );
    }
    if (target.isGoalkeeper &&
        seller.squad.where((p) => p.isGoalkeeper).length <= 1) {
      return const TransferOfferOutcome(
        accepted: false,
        message: 'Kulüp son kalecisini satmayı reddetti.',
      );
    }

    final marketVal = estimateValueMillions(target);
    final starMult = target.overall >= 85 ? 1.25 : 1.05;
    final asking = (marketVal * starMult).clamp(1.0, 90.0);

    if (offerMillions < asking * 0.82) {
      if (negotiationRound >= 2) {
        return TransferOfferOutcome(
          accepted: false,
          message: '${seller.name} teklifi kesin olarak reddetti.',
        );
      }
      return TransferOfferOutcome(
        accepted: false,
        counterPriceMillions: asking.ceil(),
        message:
            '${seller.name} en az €${asking.ceil()}M bonservis talep ediyor.',
      );
    }

    // Player acceptance check (wage & prestige)
    final expectedWage = estimateWeeklyWage(target);
    if (offeredWeeklyWage < expectedWage * 0.85) {
      return TransferOfferOutcome(
        accepted: false,
        message:
            '${target.name} haftalık €${(expectedWage / 1000).round()}K maaş bekliyor.',
      );
    }

    final _ = rng; // reserved for future variance
    return TransferOfferOutcome(
      accepted: true,
      message: '${target.name} transferi €${offerMillions.toStringAsFixed(1)}M karşılığında tamamlandı!',
    );
  }
}
