import 'player.dart';

/// Tactical approach used identically by both the 5v5 AI and match simulator.
enum TacticStyle {
  balanced,
  attacking,
  defensive,
  highPress,
  counterAttack,
}

/// Aggregated team ratings derived from the active 5v5 squad and team state.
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

/// Club entity containing identity, kit colors, squad, morale/form, and tactics.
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
  final double form; // 0.50 .. 1.25 (1.00 = neutral)
  final double morale; // 0.50 .. 1.25 (1.00 = neutral)
  final int budgetMillions;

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
    this.form = 1.0,
    this.morale = 1.0,
    this.budgetMillions = 50,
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
  static List<Player> selectBestFive(List<Player> players) {
    final remaining = List<Player>.from(players)
      ..sort((a, b) => b.overall.compareTo(a.overall));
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

  /// Computes tactical & attribute-based team strengths shared across engines.
  TeamStrength computeStrength({double fatigueMultiplier = 1.0}) {
    final five = startingFive;
    if (five.isEmpty) {
      return const TeamStrength(
        attack: 60,
        midfield: 60,
        defense: 60,
        goalkeeper: 60,
        overall: 60,
      );
    }

    final gk = five.first;
    final outfield = five.length > 1 ? five.sublist(1) : five;

    double avg(Iterable<num> values) =>
        values.isEmpty ? 60.0 : values.reduce((a, b) => a + b) / values.length;

    final rawAttack = avg(outfield.map((p) => (p.shooting * 0.55 + p.dribbling * 0.25 + p.speed * 0.20)));
    final rawMidfield = avg(outfield.map((p) => (p.passing * 0.5 + p.dribbling * 0.3 + p.stamina * 0.2)));
    final rawDefense = avg(outfield.map((p) => (p.defending * 0.55 + p.physical * 0.3 + p.speed * 0.15)));
    final rawGk = gk.overall * 0.65 + gk.defending * 0.2 + gk.physical * 0.15;

    final statusFactor = ((form + morale) * 0.5) * fatigueMultiplier;

    final (atkMod, midMod, defMod) = switch (tactic) {
      TacticStyle.balanced => (1.0, 1.0, 1.0),
      TacticStyle.attacking => (1.08, 1.02, 0.92),
      TacticStyle.defensive => (0.91, 0.98, 1.09),
      TacticStyle.highPress => (1.05, 1.06, 0.96),
      TacticStyle.counterAttack => (1.03, 0.95, 1.04),
    };

    final attack = rawAttack * statusFactor * atkMod;
    final midfield = rawMidfield * statusFactor * midMod;
    final defense = rawDefense * statusFactor * defMod;
    final goalkeeper = rawGk * statusFactor;
    final overall = (attack + midfield + defense + goalkeeper) / 4.0;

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
      form: (json['form'] as num?)?.toDouble() ?? 1.0,
      morale: (json['morale'] as num?)?.toDouble() ?? 1.0,
      budgetMillions: (json['budgetMillions'] as num?)?.toInt() ?? 50,
    );
  }

  Team copyWith({
    List<Player>? squad,
    List<String>? startingLineupIds,
    TacticStyle? tactic,
    double? form,
    double? morale,
    int? budgetMillions,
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
      budgetMillions: budgetMillions ?? this.budgetMillions,
    );
  }
}
