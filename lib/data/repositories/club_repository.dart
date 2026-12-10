import 'dart:convert';

import '../../domain/models/competition.dart';
import '../../domain/models/player.dart';
import '../../domain/models/team.dart';

typedef AssetStringLoader = Future<String> Function(String assetPath);

class LeagueDataset {
  final Competition competition;
  final List<Team> teams;

  const LeagueDataset({
    required this.competition,
    required this.teams,
  });
}

/// Loads and caches clubs, players, and competition metadata from JSON data.
class ClubRepository {
  static const String defaultAssetPath = 'assets/data/league_data.json';

  final AssetStringLoader? _assetLoader;
  LeagueDataset? _cached;

  ClubRepository({AssetStringLoader? assetLoader}) : _assetLoader = assetLoader;

  LeagueDataset parseJsonString(String rawJson) {
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final rawTeams = decoded['teams'] as List<dynamic>;

    final teams = <Team>[];
    for (final rawTeam in rawTeams) {
      final teamMap = rawTeam as Map<String, dynamic>;
      final rawPlayers = teamMap['players'] as List<dynamic>;
      final players = rawPlayers
          .map((p) => Player.fromJson(p as Map<String, dynamic>))
          .toList(growable: false);
      teams.add(Team.fromJson(teamMap, players: players));
    }

    final compMap = decoded['competition'] as Map<String, dynamic>;
    final competition = Competition(
      id: compMap['id'] as String,
      name: compMap['name'] as String,
      country: compMap['country'] as String,
      totalWeeks: (compMap['totalWeeks'] as num).toInt(),
      teamIds: teams.map((t) => t.id).toList(growable: false),
    );

    final dataset = LeagueDataset(competition: competition, teams: teams);
    _cached = dataset;
    return dataset;
  }

  Future<LeagueDataset> loadDataset({String path = defaultAssetPath}) async {
    if (_cached != null) return _cached!;
    final loader = _assetLoader;
    if (loader == null) {
      throw StateError(
        'ClubRepository requires an assetLoader (e.g. rootBundle.loadString) '
        'or an explicit parseJsonString() call.',
      );
    }
    final rawJson = await loader(path);
    return parseJsonString(rawJson);
  }

  Future<List<Team>> getTeams() async => (await loadDataset()).teams;

  Future<Team?> findTeamById(String id) async {
    final teams = await getTeams();
    for (final team in teams) {
      if (team.id == id) return team;
    }
    return null;
  }
}
