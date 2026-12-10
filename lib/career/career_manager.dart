import '../domain/engines/simulation_engine.dart';
import '../domain/models/competition.dart';
import '../domain/models/match.dart';
import '../domain/models/team.dart';
import 'fixture_manager.dart';
import 'league_manager.dart';

/// Coordinates career state: selected club, fixtures, play/simulate flow, and table.
class CareerManager {
  final SimulationEngine _simulator;
  final FixtureManager _fixtureManager;
  final LeagueManager _leagueManager;

  CareerManager({
    SimulationEngine? simulator,
    FixtureManager? fixtureManager,
    LeagueManager? leagueManager,
  })  : _simulator = simulator ?? SimulationEngine(),
        _fixtureManager = fixtureManager ?? FixtureManager(),
        _leagueManager = leagueManager ?? LeagueManager();

  List<Fixture> createSeasonFixtures(List<Team> teams) {
    return _fixtureManager.generateDoubleRoundRobin(
      teams.map((t) => t.id).toList(),
    );
  }

  MatchResult simulateFixture(Team home, Team away) {
    return _simulator.simulateMatch(homeTeam: home, awayTeam: away);
  }

  List<LeagueTableEntry> computeStandings(
    List<Team> teams,
    List<MatchResult> playedResults,
  ) {
    final base = teams
        .map((t) => LeagueTableEntry(teamId: t.id, teamName: t.name))
        .toList();
    return _leagueManager.computeStandings(baseEntries: base, results: playedResults);
  }
}
