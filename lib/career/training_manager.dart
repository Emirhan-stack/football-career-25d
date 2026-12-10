import '../core/math/rng.dart';
import '../domain/models/player.dart';

enum TrainingFocus {
  attack,
  defense,
  physical,
  technical;

  String get labelTr => switch (this) {
        TrainingFocus.attack => 'Hücum',
        TrainingFocus.defense => 'Savunma',
        TrainingFocus.physical => 'Fizik',
        TrainingFocus.technical => 'Teknik',
      };
}

/// Section 8.5 weekly XP progression and end-of-season aging/development.
class TrainingManager {
  /// Adds weekly XP to the focused attribute; every 100 XP grants +1 point.
  Player applyWeeklyTraining(
    Player player,
    PlayerStatus status,
    TrainingFocus focus,
  ) {
    if (status.isInjured || player.overall >= player.potential && player.age >= 27) {
      return player;
    }

    final key = focus.name;
    final xpGain = player.age <= 23 ? 28.0 : (player.age <= 27 ? 18.0 : 10.0);
    status.xp[key] = (status.xp[key] ?? 0.0) + xpGain;

    if ((status.xp[key] ?? 0.0) < 100.0) {
      return player;
    }

    status.xp[key] = (status.xp[key] ?? 0.0) - 100.0;

    final updated = switch (focus) {
      TrainingFocus.attack => player.copyWith(
          shooting: (player.shooting + 1).clamp(60, 99),
        ),
      TrainingFocus.defense => player.copyWith(
          defending: (player.defending + 1).clamp(60, 99),
        ),
      TrainingFocus.physical => player.copyWith(
          stamina: (player.stamina + 1).clamp(60, 99),
          speed: (player.speed + 1).clamp(60, 99),
        ),
      TrainingFocus.technical => player.copyWith(
          passing: (player.passing + 1).clamp(60, 99),
          dribbling: (player.dribbling + 1).clamp(60, 99),
        ),
    };

    final newOverall = Player.computeOverall(
      pos: updated.pos,
      speed: updated.speed,
      shooting: updated.shooting,
      passing: updated.passing,
      dribbling: updated.dribbling,
      defending: updated.defending,
      physical: updated.physical,
      stamina: updated.stamina,
      gk: updated.gk,
    ).clamp(60, updated.potential);

    return updated.copyWith(overall: newOverall);
  }

  /// Section 8.5 end-of-season growth/aging curve.
  Player applyEndOfSeasonProgression(Player player, Rng rng, {int trainingBonus = 1}) {
    final gAge = player.age <= 21
        ? 3.0
        : (player.age <= 24
            ? 2.0
            : (player.age <= 27
                ? 0.0
                : (player.age <= 30 ? -1.0 : (player.age <= 33 ? -2.0 : -3.0))));

    final deltaRaw = gAge +
        0.25 * (player.potential - player.overall) +
        trainingBonus +
        (rng.nextDouble() * 2.0 - 1.0);
    final delta = deltaRaw.round();

    final maxOvr = player.age >= 28 ? player.overall : player.potential;
    final nextOvr = (player.overall + delta).clamp(60, maxOvr);
    final attrShift = nextOvr - player.overall;

    return player.copyWith(
      age: player.age + 1,
      overall: nextOvr,
      speed: (player.speed + attrShift).clamp(50, 99),
      dribbling: (player.dribbling + attrShift).clamp(50, 99),
      shooting: (player.shooting + (attrShift > 0 ? attrShift : 0)).clamp(50, 99),
      stamina: (player.stamina + (player.age >= 29 ? -2 : attrShift)).clamp(45, 99),
    );
  }
}
