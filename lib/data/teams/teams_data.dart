import '../../domain/models/team.dart';

/// Query and sorting utilities over loaded club lists.
abstract final class TeamsData {
  static List<Team> byCountry(List<Team> teams, String country) {
    return teams
        .where((t) => t.country.toLowerCase() == country.toLowerCase())
        .toList(growable: false);
  }

  static List<Team> sortedByOverall(List<Team> teams) {
    final copy = List<Team>.from(teams);
    copy.sort(
      (a, b) => b.computeStrength().overall.compareTo(a.computeStrength().overall),
    );
    return copy;
  }
}
