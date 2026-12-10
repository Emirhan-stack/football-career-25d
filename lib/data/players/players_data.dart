import '../../domain/models/player.dart';
import '../../domain/models/team.dart';

/// Query and filtering utilities over loaded player pools.
abstract final class PlayersData {
  static List<Player> allPlayers(List<Team> teams) {
    return [for (final team in teams) ...team.squad];
  }

  static List<Player> byPosition(List<Player> players, String position) {
    return players
        .where((p) => p.position == position)
        .toList(growable: false);
  }
}
