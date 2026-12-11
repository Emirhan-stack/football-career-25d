import '../domain/models/competition.dart';
import '../domain/models/match.dart';

/// Computes and sorts league standings from played results or serialized fixtures.
class LeagueManager {
  List<LeagueTableEntry> computeStandings({
    required List<LeagueTableEntry> baseEntries,
    required List<MatchResult> results,
  }) {
    final map = {for (final e in baseEntries) e.teamId: e};

    for (final r in results) {
      _applyScore(map, r.homeTeam.id, r.awayTeam.id, r.homeScore, r.awayScore);
    }
    return _sortStandings(map.values);
  }

  List<LeagueTableEntry> computeStandingsFromFixtures({
    required List<LeagueTableEntry> baseEntries,
    required List<Fixture> fixtures,
  }) {
    final map = {for (final e in baseEntries) e.teamId: e};

    for (final f in fixtures) {
      if (!f.isPlayed) continue;
      _applyScore(map, f.homeTeamId, f.awayTeamId, f.homeScore!, f.awayScore!);
    }
    return _sortStandings(map.values);
  }

  void _applyScore(
    Map<String, LeagueTableEntry> map,
    String homeId,
    String awayId,
    int homeScore,
    int awayScore,
  ) {
    final home = map[homeId];
    final away = map[awayId];
    if (home != null) {
      map[homeId] = LeagueTableEntry(
        teamId: home.teamId,
        teamName: home.teamName,
        played: home.played + 1,
        won: home.won + (homeScore > awayScore ? 1 : 0),
        drawn: home.drawn + (homeScore == awayScore ? 1 : 0),
        lost: home.lost + (homeScore < awayScore ? 1 : 0),
        goalsFor: home.goalsFor + homeScore,
        goalsAgainst: home.goalsAgainst + awayScore,
      );
    }
    if (away != null) {
      map[awayId] = LeagueTableEntry(
        teamId: away.teamId,
        teamName: away.teamName,
        played: away.played + 1,
        won: away.won + (awayScore > homeScore ? 1 : 0),
        drawn: away.drawn + (awayScore == homeScore ? 1 : 0),
        lost: away.lost + (awayScore < homeScore ? 1 : 0),
        goalsFor: away.goalsFor + awayScore,
        goalsAgainst: away.goalsAgainst + homeScore,
      );
    }
  }

  List<LeagueTableEntry> _sortStandings(Iterable<LeagueTableEntry> entries) {
    final sorted = entries.toList()
      ..sort((a, b) {
        final pts = b.points.compareTo(a.points);
        if (pts != 0) return pts;
        final gd = b.goalDifference.compareTo(a.goalDifference);
        if (gd != 0) return gd;
        return b.goalsFor.compareTo(a.goalsFor);
      });
    return sorted;
  }
}
