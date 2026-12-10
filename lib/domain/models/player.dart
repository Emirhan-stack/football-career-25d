/// Core footballer domain model shared by match, simulation, and career engines.
class Player {
  final String id;
  final String name;
  final String position;
  final int overall;
  final int age;
  final int potential;
  final int speed;
  final int shooting;
  final int passing;
  final int dribbling;
  final int defending;
  final int physical;
  final int stamina;

  const Player({
    required this.id,
    required this.name,
    required this.position,
    required this.overall,
    required this.age,
    required this.potential,
    required this.speed,
    required this.shooting,
    required this.passing,
    required this.dribbling,
    required this.defending,
    required this.physical,
    required this.stamina,
  });

  bool get isGoalkeeper => position == 'GK';
  bool get isDefender => position == 'DEF';
  bool get isMidfielder => position == 'MID';
  bool get isForward => position == 'FWD';

  factory Player.fromJson(Map<String, dynamic> json) {
    return Player(
      id: json['id'] as String,
      name: json['name'] as String,
      position: json['position'] as String,
      overall: (json['overall'] as num).toInt(),
      age: (json['age'] as num).toInt(),
      potential: (json['potential'] as num).toInt(),
      speed: (json['speed'] as num).toInt(),
      shooting: (json['shooting'] as num).toInt(),
      passing: (json['passing'] as num).toInt(),
      dribbling: (json['dribbling'] as num).toInt(),
      defending: (json['defending'] as num).toInt(),
      physical: (json['physical'] as num).toInt(),
      stamina: (json['stamina'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'position': position,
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
    };
  }

  Player copyWith({
    String? id,
    String? name,
    String? position,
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
  }) {
    return Player(
      id: id ?? this.id,
      name: name ?? this.name,
      position: position ?? this.position,
      overall: overall ?? this.overall,
      age: age ?? this.age,
      potential: potential ?? this.potential,
      speed: speed ?? this.speed,
      shooting: shooting ?? this.shooting,
      passing: passing ?? this.passing,
      dribbling: dribbling ?? this.dribbling,
      defending: defending ?? this.defending,
      physical: physical ?? this.physical,
      stamina: stamina ?? this.stamina,
    );
  }
}
