import 'dart:convert';

import '../../domain/models/competition.dart';
import '../../domain/models/player.dart';
import '../../domain/models/team.dart';

typedef AssetStringLoader = Future<String> Function(String assetPath);

class LeagueDataset {
  final Competition competition;
  final List<Team> teams;
  final List<Player> allPlayers;
  final Map<String, dynamic> tuning;
  final Map<String, dynamic> narrationTr;

  const LeagueDataset({
    required this.competition,
    required this.teams,
    required this.allPlayers,
    this.tuning = const {},
    this.narrationTr = const {},
  });
}

/// Loads leagues, clubs, players, tuning, and narration templates from JSON assets.
class ClubRepository {
  static const String leaguesPath = 'assets/data/leagues.json';
  static const String clubsPath = 'assets/data/clubs.json';
  static const String playersPath = 'assets/data/players.json';
  static const String tuningPath = 'assets/data/tuning.json';
  static const String narrationPath = 'assets/data/narration_tr.json';

  final AssetStringLoader? _assetLoader;
  LeagueDataset? _cached;

  ClubRepository({AssetStringLoader? assetLoader}) : _assetLoader = assetLoader;

  String _stripBom(String s) => s.startsWith('\uFEFF') ? s.substring(1) : s;

  LeagueDataset parseSplitJson({
    required String leaguesJson,
    required String clubsJson,
    required String playersJson,
    String? tuningJson,
    String? narrationJson,
  }) {
    final decodedLeagues = jsonDecode(_stripBom(leaguesJson));
    final rawLeagues = decodedLeagues is List<dynamic>
        ? decodedLeagues
        : <dynamic>[decodedLeagues];
    final rawClubs = jsonDecode(_stripBom(clubsJson)) as List<dynamic>;
    final rawPlayers = jsonDecode(_stripBom(playersJson)) as List<dynamic>;

    final players = rawPlayers
        .map((p) => Player.fromJson(p as Map<String, dynamic>))
        .toList(growable: false);

    final playersByClub = <String, List<Player>>{};
    for (final p in players) {
      final clubId = p.contract?.clubId;
      if (clubId != null) {
        (playersByClub[clubId] ??= []).add(p);
      }
    }

    final teams = rawClubs.map((c) {
      final clubMap = c as Map<String, dynamic>;
      final clubId = clubMap['id'] as String;
      return Team.fromJson(
        clubMap,
        players: playersByClub[clubId] ?? const [],
      );
    }).toList(growable: false);

    final firstLeague = rawLeagues.first as Map<String, dynamic>;
    final competition = Competition(
      id: firstLeague['id'] as String,
      name: firstLeague['name'] as String,
      country: firstLeague['country'] as String,
      totalWeeks: (firstLeague['totalWeeks'] as num).toInt(),
      teamIds: (firstLeague['teamIds'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList(growable: false) ??
          teams.map((t) => t.id).toList(growable: false),
    );

    final tuning = tuningJson != null
        ? jsonDecode(_stripBom(tuningJson)) as Map<String, dynamic>
        : const <String, dynamic>{};
    final narration = narrationJson != null
        ? jsonDecode(_stripBom(narrationJson)) as Map<String, dynamic>
        : const <String, dynamic>{};

    final dataset = LeagueDataset(
      competition: competition,
      teams: teams,
      allPlayers: players,
      tuning: tuning,
      narrationTr: narration,
    );
    _cached = dataset;
    return dataset;
  }

  /// Legacy single-file parser kept for convenience in standalone tests.
  LeagueDataset parseJsonString(String rawJson) {
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final rawTeams = decoded['teams'] as List<dynamic>;

    final teams = <Team>[];
    final allPlayers = <Player>[];
    for (final rawTeam in rawTeams) {
      final teamMap = rawTeam as Map<String, dynamic>;
      final rawPlayers = teamMap['players'] as List<dynamic>;
      final players = rawPlayers
          .map((p) => Player.fromJson(p as Map<String, dynamic>))
          .toList(growable: false);
      allPlayers.addAll(players);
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

    final dataset = LeagueDataset(
      competition: competition,
      teams: teams,
      allPlayers: allPlayers,
    );
    _cached = dataset;
    return dataset;
  }

  Future<LeagueDataset> loadDataset() async {
    if (_cached != null) return _cached!;
    final loader = _assetLoader;
    if (loader == null) {
      throw StateError(
        'ClubRepository requires an assetLoader (e.g. rootBundle.loadString).',
      );
    }

    final results = await Future.wait([
      loader(leaguesPath),
      loader(clubsPath),
      loader(playersPath),
      loader(tuningPath),
      loader(narrationPath),
    ]);

    return parseSplitJson(
      leaguesJson: results[0],
      clubsJson: results[1],
      playersJson: results[2],
      tuningJson: results[3],
      narrationJson: results[4],
    );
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
