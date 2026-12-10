/// Standings row for a club in a league competition.
class LeagueTableEntry {
  final String teamId;
  final String teamName;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final int goalsFor;
  final int goalsAgainst;

  const LeagueTableEntry({
    required this.teamId,
    required this.teamName,
    this.played = 0,
    this.won = 0,
    this.drawn = 0,
    this.lost = 0,
    this.goalsFor = 0,
    this.goalsAgainst = 0,
  });

  int get goalDifference => goalsFor - goalsAgainst;
  int get points => won * 3 + drawn;
}

/// Scheduled fixture between two clubs in a matchweek.
class Fixture {
  final String id;
  final int matchweek;
  final String homeTeamId;
  final String awayTeamId;
  final int? homeScore;
  final int? awayScore;

  const Fixture({
    required this.id,
    required this.matchweek,
    required this.homeTeamId,
    required this.awayTeamId,
    this.homeScore,
    this.awayScore,
  });

  bool get isPlayed => homeScore != null && awayScore != null;
}

/// League or cup competition metadata.
class Competition {
  final String id;
  final String name;
  final String country;
  final int totalWeeks;
  final List<String> teamIds;

  const Competition({
    required this.id,
    required this.name,
    required this.country,
    required this.totalWeeks,
    required this.teamIds,
  });
}
