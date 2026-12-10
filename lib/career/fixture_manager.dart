import '../domain/models/competition.dart';

/// Generates double round-robin fixtures using the circle method with home/away alternation.
class FixtureManager {
  List<Fixture> generateDoubleRoundRobin(List<String> teamIds) {
    if (teamIds.length < 2) return const [];

    final teams = List<String>.from(teamIds);
    if (teams.length.isOdd) {
      teams.add('BYE');
    }

    final n = teams.length;
    final half = n ~/ 2;
    final firstLeg = <Fixture>[];

    final rotating = teams.sublist(1);
    for (var round = 0; round < n - 1; round++) {
      final week = round + 1;
      final roundTeams = [teams.first, ...rotating];

      for (var i = 0; i < half; i++) {
        final a = roundTeams[i];
        final b = roundTeams[n - 1 - i];
        if (a == 'BYE' || b == 'BYE') continue;

        final flip = (i == 0 && round.isEven) || (i > 0 && (round + i).isOdd);
        final home = flip ? b : a;
        final away = flip ? a : b;
        firstLeg.add(
          Fixture(
            id: 'w${week}_${home}_$away',
            matchweek: week,
            homeTeamId: home,
            awayTeamId: away,
          ),
        );
      }

      rotating.insert(0, rotating.removeLast());
    }

    final totalFirstLegWeeks = n - 1;
    final secondLeg = firstLeg.map((f) {
      final week = f.matchweek + totalFirstLegWeeks;
      return Fixture(
        id: 'w${week}_${f.awayTeamId}_${f.homeTeamId}',
        matchweek: week,
        homeTeamId: f.awayTeamId,
        awayTeamId: f.homeTeamId,
      );
    });

    return [...firstLeg, ...secondLeg];
  }
}
