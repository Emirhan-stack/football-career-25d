import '../domain/models/competition.dart';
import '../domain/models/match.dart';

/// Computes and sorts league standings from played fixtures/results.
class LeagueManager {
  List<LeagueTableEntry> computeStandings({
    required List<LeagueTableEntry> baseEntries,
    required List<MatchResult> results,
  }) {
    final map = {
      for (final e in baseEntries) e.teamId: e,
    };

    for (final r in results) {
      final home = map[r.homeTeam.id];
      final away = map[r.awayTeam.id];
      if (home != null) {
        map[r.homeTeam.id] = LeagueTableEntry(
          teamId: home.teamId,
          teamName: home.teamName,
          played: home.played + 1,
          won: home.won + (r.homeScore > r.awayScore ? 1 : 0),
          drawn: home.drawn + (r.homeScore == r.awayScore ? 1 : 0),
          lost: home.lost + (r.homeScore < r.awayScore ? 1 : 0),
          goalsFor: home.goalsFor + r.homeScore,
          goalsAgainst: home.goalsAgainst + r.awayScore,
        );
      }
      if (away != null) {
        map[r.awayTeam.id] = LeagueTableEntry(
          teamId: away.teamId,
          teamName: away.teamName,
          played: away.played + 1,
          won: away.won + (r.awayScore > r.homeScore ? 1 : 0),
          drawn: away.drawn + (r.awayScore == r.homeScore ? 1 : 0),
          lost: away.lost + (r.awayScore < r.homeScore ? 1 : 0),
          goalsFor: away.goalsFor + r.awayScore,
          goalsAgainst: away.goalsAgainst + r.homeScore,
        );
      }
    }

    final sorted = map.values.toList()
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
