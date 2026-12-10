enum Position {
  gk,
  def,
  mid,
  fwd;

  static Position fromCode(String code) {
    return switch (code.toUpperCase()) {
      'GK' => Position.gk,
      'DEF' => Position.def,
      'MID' => Position.mid,
      'FWD' => Position.fwd,
      _ => Position.mid,
    };
  }

  String get code => switch (this) {
        Position.gk => 'GK',
        Position.def => 'DEF',
        Position.mid => 'MID',
        Position.fwd => 'FWD',
      };
}

class GoalkeeperStats {
  final int reflexes;
  final int handling;
  final int positioning;

  const GoalkeeperStats({
    required this.reflexes,
    required this.handling,
    required this.positioning,
  });

  double get compositeRating =>
      0.45 * reflexes + 0.30 * handling + 0.25 * positioning;

  factory GoalkeeperStats.fromJson(Map<String, dynamic> json) {
    return GoalkeeperStats(
      reflexes: (json['reflexes'] as num).toInt(),
      handling: (json['handling'] as num).toInt(),
      positioning: (json['positioning'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'reflexes': reflexes,
        'handling': handling,
        'positioning': positioning,
      };
}

class Contract {
  final String clubId;
  final int weeklyWage; // euro
  final int endSeason;

  const Contract({
    required this.clubId,
    required this.weeklyWage,
    required this.endSeason,
  });

  factory Contract.fromJson(Map<String, dynamic> json) {
    return Contract(
      clubId: json['clubId'] as String,
      weeklyWage: (json['weeklyWage'] as num).toInt(),
      endSeason: (json['endSeason'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'clubId': clubId,
        'weeklyWage': weeklyWage,
        'endSeason': endSeason,
      };

  Contract copyWith({String? clubId, int? weeklyWage, int? endSeason}) {
    return Contract(
      clubId: clubId ?? this.clubId,
      weeklyWage: weeklyWage ?? this.weeklyWage,
      endSeason: endSeason ?? this.endSeason,
    );
  }
}

/// Mutable per-career dynamic state kept separate from immutable [Player] templates.
class PlayerStatus {
  double form; // 0..100 (neutral 50)
  double morale; // 0..100 (neutral 50)
  double fatigue; // 0..100 (fresh 0)
  int injuredWeeks;
  final Map<String, double> xp;

  PlayerStatus({
    this.form = 50.0,
    this.morale = 50.0,
    this.fatigue = 0.0,
    this.injuredWeeks = 0,
    Map<String, double>? xp,
  }) : xp = xp ?? <String, double>{};

  bool get isInjured => injuredWeeks > 0;

  factory PlayerStatus.fromJson(Map<String, dynamic> json) {
    final rawXp = (json['xp'] as Map<String, dynamic>?) ?? const {};
    return PlayerStatus(
      form: (json['form'] as num?)?.toDouble() ?? 50.0,
      morale: (json['morale'] as num?)?.toDouble() ?? 50.0,
      fatigue: (json['fatigue'] as num?)?.toDouble() ?? 0.0,
      injuredWeeks: (json['injuredWeeks'] as num?)?.toInt() ?? 0,
      xp: rawXp.map((k, v) => MapEntry(k, (v as num).toDouble())),
    );
  }

  Map<String, dynamic> toJson() => {
        'form': form,
        'morale': morale,
        'fatigue': fatigue,
        'injuredWeeks': injuredWeeks,
        'xp': xp,
      };
}

/// Core footballer model shared across playable match, simulation, and career engines.
class Player {
  final String id;
  final String name;
  final Position pos;
  final int age;
  final int overall;
  final int potential;
  final int speed;
  final int shooting;
  final int passing;
  final int dribbling;
  final int defending;
  final int physical;
  final int stamina;
  final int jerseyNumber;
  final GoalkeeperStats? gk;
  final Contract? contract;

  const Player({
    required this.id,
    required this.name,
    required this.pos,
    required this.age,
    required this.overall,
    required this.potential,
    required this.speed,
    required this.shooting,
    required this.passing,
    required this.dribbling,
    required this.defending,
    required this.physical,
    required this.stamina,
    this.jerseyNumber = 10,
    this.gk,
    this.contract,
  });

  String get position => pos.code;
  bool get isGoalkeeper => pos == Position.gk;
  bool get isDefender => pos == Position.def;
  bool get isMidfielder => pos == Position.mid;
  bool get isForward => pos == Position.fwd;

  // Section 7.1 composite scores
  double get atkRating =>
      0.45 * shooting + 0.25 * dribbling + 0.20 * speed + 0.10 * passing;

  double get defRating =>
      0.50 * defending + 0.25 * physical + 0.15 * speed + 0.10 * stamina;

  double get midRating =>
      0.45 * passing + 0.30 * dribbling + 0.15 * stamina + 0.10 * defending;

  double get gkRating => gk != null
      ? gk!.compositeRating
      : (0.45 * overall + 0.35 * defending + 0.20 * physical);

  // Deterministic procedural visual variants (6 skin, 8 hair, 4 boots)
  int get skinVariant => id.hashCode.abs() % 6;
  int get hairVariant => (id.hashCode.abs() ~/ 7) % 8;
  int get bootVariant => (id.hashCode.abs() ~/ 13) % 4;

  /// Canonical weighted overall rating derived from attributes and position.
  static int computeOverall({
    required Position pos,
    required int speed,
    required int shooting,
    required int passing,
    required int dribbling,
    required int defending,
    required int physical,
    required int stamina,
    GoalkeeperStats? gk,
  }) {
    final raw = switch (pos) {
      Position.gk => gk != null
          ? (gk.reflexes * 0.40 +
              gk.handling * 0.30 +
              gk.positioning * 0.20 +
              passing * 0.05 +
              physical * 0.05)
          : (defending * 0.65 + physical * 0.20 + passing * 0.15),
      Position.def => defending * 0.42 +
          physical * 0.22 +
          speed * 0.16 +
          passing * 0.10 +
          stamina * 0.10,
      Position.mid => passing * 0.32 +
          dribbling * 0.24 +
          stamina * 0.16 +
          shooting * 0.14 +
          defending * 0.14,
      Position.fwd => shooting * 0.38 +
          dribbling * 0.24 +
          speed * 0.22 +
          passing * 0.08 +
          physical * 0.08,
    };
    return raw.round().clamp(60, 99);
  }

  factory Player.fromJson(Map<String, dynamic> json) {
    final pos = Position.fromCode(json['position'] as String);
    final speed = (json['speed'] as num).toInt();
    final shooting = (json['shooting'] as num).toInt();
    final passing = (json['passing'] as num).toInt();
    final dribbling = (json['dribbling'] as num).toInt();
    final defending = (json['defending'] as num).toInt();
    final physical = (json['physical'] as num).toInt();
    final stamina = (json['stamina'] as num).toInt();

    final gkJson = json['gk'] as Map<String, dynamic>?;
    final gk = gkJson != null
        ? GoalkeeperStats.fromJson(gkJson)
        : (pos == Position.gk
            ? GoalkeeperStats(
                reflexes: ((json['overall'] as num?)?.toInt() ?? defending)
                    .clamp(60, 99),
                handling: defending.clamp(60, 99),
                positioning:
                    (((json['overall'] as num?)?.toInt() ?? defending) +
                            physical) ~/
                        2,
              )
            : null);

    final overall = (json['overall'] as num?)?.toInt() ??
        computeOverall(
          pos: pos,
          speed: speed,
          shooting: shooting,
          passing: passing,
          dribbling: dribbling,
          defending: defending,
          physical: physical,
          stamina: stamina,
          gk: gk,
        );

    final contractJson = json['contract'] as Map<String, dynamic>?;

    return Player(
      id: json['id'] as String,
      name: json['name'] as String,
      pos: pos,
      age: (json['age'] as num).toInt(),
      overall: overall,
      potential: (json['potential'] as num).toInt(),
      speed: speed,
      shooting: shooting,
      passing: passing,
      dribbling: dribbling,
      defending: defending,
      physical: physical,
      stamina: stamina,
      jerseyNumber: (json['jerseyNumber'] as num?)?.toInt() ??
          ((json['id'].hashCode.abs() % 29) + 1),
      gk: gk,
      contract: contractJson != null ? Contract.fromJson(contractJson) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'position': pos.code,
      'overall': overall,
      'age': age,
      'potential': potential,
      'speed': speed,
      'shooting': shooting,
      'passing': passing,
      'dribbling': dribbling,
      'defending': defending,
      'physical': physical,
      'stamina': stamina,
      'jerseyNumber': jerseyNumber,
      if (gk != null) 'gk': gk!.toJson(),
      if (contract != null) 'contract': contract!.toJson(),
    };
  }

  Player copyWith({
    String? id,
    String? name,
    Position? pos,
    int? overall,
    int? age,
    int? potential,
    int? speed,
    int? shooting,
    int? passing,
    int? dribbling,
    int? defending,
    int? physical,
    int? stamina,
    int? jerseyNumber,
    GoalkeeperStats? gk,
    Contract? contract,
  }) {
    return Player(
      id: id ?? this.id,
      name: name ?? this.name,
      pos: pos ?? this.pos,
      age: age ?? this.age,
      overall: overall ?? this.overall,
      potential: potential ?? this.potential,
      speed: speed ?? this.speed,
      shooting: shooting ?? this.shooting,
      passing: passing ?? this.passing,
      dribbling: dribbling ?? this.dribbling,
      defending: defending ?? this.defending,
      physical: physical ?? this.physical,
      stamina: stamina ?? this.stamina,
      jerseyNumber: jerseyNumber ?? this.jerseyNumber,
      gk: gk ?? this.gk,
      contract: contract ?? this.contract,
    );
  }
}
