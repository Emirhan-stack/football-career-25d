import 'player.dart';

/// Tactical approach shared identically by playable AI and simulation engine.
enum TacticStyle {
  balanced,
  attacking,
  defensive,
  highPress,
  counterAttack;

  String get labelTr => switch (this) {
        TacticStyle.balanced => 'Dengeli',
        TacticStyle.attacking => 'Hücum',
        TacticStyle.defensive => 'Savunma',
        TacticStyle.highPress => 'Pres',
        TacticStyle.counterAttack => 'Kontra',
      };
}

/// AI difficulty levels controlling decision quality without altering player stats.
enum DifficultyLevel {
  easy,
  normal,
  hard,
  legend;

  String get labelTr => switch (this) {
        DifficultyLevel.easy => 'Kolay',
        DifficultyLevel.normal => 'Normal',
        DifficultyLevel.hard => 'Zor',
        DifficultyLevel.legend => 'Efsane',
      };

  int get decisionTickInterval => switch (this) {
        DifficultyLevel.easy => 12, // 5 Hz
        DifficultyLevel.normal => 8, // ~7.5 Hz
        DifficultyLevel.hard => 6, // 10 Hz
        DifficultyLevel.legend => 6, // 10 Hz
      };

  double get reactionDelaySeconds => switch (this) {
        DifficultyLevel.easy => 0.35,
        DifficultyLevel.normal => 0.15,
        DifficultyLevel.hard => 0.05,
        DifficultyLevel.legend => 0.0,
      };

  double get errorNoise => switch (this) {
        DifficultyLevel.easy => 0.25,
        DifficultyLevel.normal => 0.12,
        DifficultyLevel.hard => 0.05,
        DifficultyLevel.legend => 0.02,
      };

  double get pressAggression => switch (this) {
        DifficultyLevel.easy => 0.72,
        DifficultyLevel.normal => 1.0,
        DifficultyLevel.hard => 1.18,
        DifficultyLevel.legend => 1.32,
      };
}

/// Aggregated team strength values derived from Section 7.2 & 7.3.
class TeamStrength {
  final double attack;
  final double midfield;
  final double defense;
  final double goalkeeper;
  final double overall;

  const TeamStrength({
    required this.attack,
    required this.midfield,
    required this.defense,
    required this.goalkeeper,
    required this.overall,
  });
}

/// Club entity holding identity, kit colors, squad, form/morale/fatigue, and tactics.
class Team {
  final String id;
  final String name;
  final String shortName;
  final String country;
  final String primaryColorHex;
  final String secondaryColorHex;
  final String gkColorHex;
  final List<Player> squad;
  final List<String> startingLineupIds;
  final TacticStyle tactic;
  final double form; // 0..100 (neutral 50)
  final double morale; // 0..100 (neutral 50)
  final double avgFatigue; // 0..100 (fresh 0)
  final int budgetMillions;
  final int clubPrestige; // 1..10

  const Team({
    required this.id,
    required this.name,
    required this.shortName,
    required this.country,
    required this.primaryColorHex,
    required this.secondaryColorHex,
    required this.gkColorHex,
    required this.squad,
    this.startingLineupIds = const [],
    this.tactic = TacticStyle.balanced,
    this.form = 50.0,
    this.morale = 50.0,
    this.avgFatigue = 0.0,
    this.budgetMillions = 50,
    this.clubPrestige = 7,
  });

  /// Returns 5 players ordered for 1-2-1 formation: [GK, DEF1, DEF2, MID, FWD].
  List<Player> get startingFive {
    if (startingLineupIds.length == 5) {
      final byId = {for (final p in squad) p.id: p};
      final resolved = <Player>[];
      for (final id in startingLineupIds) {
        final p = byId[id];
        if (p != null) resolved.add(p);
      }
      if (resolved.length == 5) return resolved;
    }
    return selectBestFive(squad);
  }

  /// Picks an optimal 5-player 1-2-1 lineup (1 GK, 2 DEF, 1 MID, 1 FWD).
  static List<Player> selectBestFive(
    List<Player> players, {
    Map<String, PlayerStatus>? statuses,
  }) {
    final remaining = List<Player>.from(players)
      ..removeWhere((p) => statuses?[p.id]?.isInjured ?? false)
      ..sort((a, b) => b.overall.compareTo(a.overall));

    if (remaining.length < 5) {
      remaining
        ..clear()
        ..addAll(players)
        ..sort((a, b) => b.overall.compareTo(a.overall));
    }

    final selected = <Player>[];

    Player? pickBest(bool Function(Player) predicate) {
      for (var i = 0; i < remaining.length; i++) {
        if (predicate(remaining[i])) {
          return remaining.removeAt(i);
        }
      }
      return remaining.isNotEmpty ? remaining.removeAt(0) : null;
    }

    final gk = pickBest((p) => p.isGoalkeeper);
    final def1 = pickBest((p) => p.isDefender);
    final def2 = pickBest((p) => p.isDefender || p.isMidfielder);
    final mid = pickBest((p) => p.isMidfielder || p.isForward);
    final fwd = pickBest((p) => p.isForward || p.isMidfielder);

    for (final p in [gk, def1, def2, mid, fwd]) {
      if (p != null) selected.add(p);
    }
    return selected;
  }

  /// Computes Section 7.2 & 7.3 team strengths shared across playable & simulated matches.
  TeamStrength computeStrength({
    double? overrideForm,
    double? overrideMorale,
    double? overrideFatigue,
  }) {
    final five = startingFive;
    if (five.length < 5) {
      return const TeamStrength(
        attack: 65,
        midfield: 65,
        defense: 65,
        goalkeeper: 65,
        overall: 65,
      );
    }

    final gk = five[0];
    final d1 = five[1];
    final d2 = five[2];
    final mid = five[3];
    final fwd = five[4];

    final avgDefAtk = (d1.atkRating + d2.atkRating) * 0.5;
    final avgDefDef = (d1.defRating + d2.defRating) * 0.5;
    final fwdAtk = (fwd.atkRating * 0.65 + mid.atkRating * 0.35);
    final fwdDef = (fwd.defRating * 0.5 + mid.defRating * 0.5);

    final rawAtk = 0.60 * fwdAtk + 0.40 * avgDefAtk;
    final rawDef = 0.65 * avgDefDef + 0.35 * fwdDef;
    final rawMid =
        0.30 * d1.midRating + 0.30 * d2.midRating + 0.40 * ((mid.midRating + fwd.midRating) * 0.5);
    final rawGk = gk.gkRating;

    final f = (overrideForm ?? form).clamp(0.0, 100.0);
    final mo = (overrideMorale ?? morale).clamp(0.0, 100.0);
    final fa = (overrideFatigue ?? avgFatigue).clamp(0.0, 100.0);

    final statusMult =
        ((1.0 + 0.004 * (f - 50.0)) *
                (1.0 + 0.002 * (mo - 50.0)) *
                (1.0 - 0.0015 * fa))
            .clamp(0.70, 1.22);

    final (atkMod, defMod, midMod) = switch (tactic) {
      TacticStyle.balanced => (1.00, 1.00, 1.00),
      TacticStyle.attacking => (1.08, 0.92, 1.00),
      TacticStyle.defensive => (0.92, 1.08, 0.98),
      TacticStyle.highPress => (1.03, 1.03, 1.05),
      TacticStyle.counterAttack => (1.05, 1.02, 0.92),
    };

    final attack = rawAtk * statusMult * atkMod;
    final defense = rawDef * statusMult * defMod;
    final midfield = rawMid * statusMult * midMod;
    final goalkeeper = rawGk * statusMult;
    final overall = (attack + midfield + defense + goalkeeper) * 0.25;

    return TeamStrength(
      attack: attack,
      midfield: midfield,
      defense: defense,
      goalkeeper: goalkeeper,
      overall: overall,
    );
  }

  factory Team.fromJson(
    Map<String, dynamic> json, {
    required List<Player> players,
  }) {
    final tacticName = (json['tactic'] as String?) ?? 'balanced';
    final tactic = TacticStyle.values.firstWhere(
      (t) => t.name == tacticName,
      orElse: () => TacticStyle.balanced,
    );

    return Team(
      id: json['id'] as String,
      name: json['name'] as String,
      shortName: json['shortName'] as String,
      country: json['country'] as String,
      primaryColorHex: json['primaryColorHex'] as String,
      secondaryColorHex: json['secondaryColorHex'] as String,
      gkColorHex: (json['gkColorHex'] as String?) ?? '#2E7D32',
      squad: players,
      startingLineupIds: (json['startingLineupIds'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      tactic: tactic,
      form: (json['form'] as num?)?.toDouble() ?? 50.0,
      morale: (json['morale'] as num?)?.toDouble() ?? 50.0,
      avgFatigue: (json['avgFatigue'] as num?)?.toDouble() ?? 0.0,
      budgetMillions: (json['budgetMillions'] as num?)?.toInt() ?? 5,
      clubPrestige: (json['clubPrestige'] as num?)?.toInt() ?? 7,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'shortName': shortName,
        'country': country,
        'primaryColorHex': primaryColorHex,
        'secondaryColorHex': secondaryColorHex,
        'gkColorHex': gkColorHex,
        'startingLineupIds': startingLineupIds,
        'tactic': tactic.name,
        'form': form,
        'morale': morale,
        'avgFatigue': avgFatigue,
        'budgetMillions': budgetMillions,
        'clubPrestige': clubPrestige,
      };

  Team copyWith({
    List<Player>? squad,
    List<String>? startingLineupIds,
    TacticStyle? tactic,
    double? form,
    double? morale,
    double? avgFatigue,
    int? budgetMillions,
    int? clubPrestige,
  }) {
    return Team(
      id: id,
      name: name,
      shortName: shortName,
      country: country,
      primaryColorHex: primaryColorHex,
      secondaryColorHex: secondaryColorHex,
      gkColorHex: gkColorHex,
      squad: squad ?? this.squad,
      startingLineupIds: startingLineupIds ?? this.startingLineupIds,
      tactic: tactic ?? this.tactic,
      form: form ?? this.form,
      morale: morale ?? this.morale,
      avgFatigue: avgFatigue ?? this.avgFatigue,
      budgetMillions: budgetMillions ?? this.budgetMillions,
      clubPrestige: clubPrestige ?? this.clubPrestige,
    );
  }
}
