import '../../domain/models/competition.dart';

/// Helpers for building initial league standings from competition definitions.
abstract final class CompetitionsData {
  static List<LeagueTableEntry> createInitialTable(
    Competition competition,
    Map<String, String> teamNamesById,
  ) {
    return competition.teamIds
        .map(
          (id) => LeagueTableEntry(
            teamId: id,
            teamName: teamNamesById[id] ?? id,
          ),
        )
        .toList(growable: false);
  }
}
