import '../core/math/rng.dart';
import '../domain/engines/simulation_engine.dart';
import '../domain/models/competition.dart';
import '../domain/models/match.dart';
import '../domain/models/player.dart';
import '../domain/models/team.dart';
import 'fixture_manager.dart';
import 'league_manager.dart';
import 'training_manager.dart';

/// Complete serializable career state (Section 8 & 9.3).
class CareerState {
  final int version;
  final int seed;
  int season;
  int currentWeek;
  String userClubId;
  List<Team> teams;
  Map<String, PlayerStatus> playerStatuses;
  List<Fixture> fixtures;
  List<MatchResult> playedResults;
  List<String> inbox;
  TrainingFocus trainingFocus;

  CareerState({
    this.version = 1,
    required this.seed,
    this.season = 1,
    this.currentWeek = 1,
    required this.userClubId,
    required this.teams,
    required this.playerStatuses,
    required this.fixtures,
    List<MatchResult>? playedResults,
    List<String>? inbox,
    this.trainingFocus = TrainingFocus.technical,
  })  : playedResults = playedResults ?? <MatchResult>[],
        inbox = inbox ?? <String>[];

  Team get userClub => teams.firstWhere((t) => t.id == userClubId);
}

/// Manages weekly career loop: fixtures, simulation, form/morale/fatigue, training, and finances.
class CareerManager {
  final SimulationEngine _simulator;
  final FixtureManager _fixtureManager;
  final LeagueManager _leagueManager;
  final TrainingManager _trainingManager;

  CareerManager({
    SimulationEngine? simulator,
    FixtureManager? fixtureManager,
    LeagueManager? leagueManager,
    TrainingManager? trainingManager,
  })  : _simulator = simulator ?? SimulationEngine(),
        _fixtureManager = fixtureManager ?? FixtureManager(),
        _leagueManager = leagueManager ?? LeagueManager(),
        _trainingManager = trainingManager ?? TrainingManager();

  CareerState startNewCareer({
    required List<Team> teams,
    required String userClubId,
    int seed = 2026,
  }) {
    final fixtures = createSeasonFixtures(teams);
    final statuses = <String, PlayerStatus>{};
    for (final team in teams) {
      for (final p in team.squad) {
        statuses[p.id] = PlayerStatus();
      }
    }

    return CareerState(
      seed: seed,
      userClubId: userClubId,
      teams: List<Team>.from(teams),
      playerStatuses: statuses,
      fixtures: fixtures,
      inbox: ['Yeni sezon başladı! İlk 5\'ini ve taktiğini kontrol et.'],
    );
  }

  List<Fixture> createSeasonFixtures(List<Team> teams) {
    return _fixtureManager.generateDoubleRoundRobin(
      teams.map((t) => t.id).toList(),
    );
  }

  Fixture? nextUserFixture(CareerState career) {
    for (final f in career.fixtures) {
      if (f.matchweek == career.currentWeek &&
          (f.homeTeamId == career.userClubId || f.awayTeamId == career.userClubId)) {
        return f;
      }
    }
    return null;
  }

  /// Advances one matchweek given the user's match result (played or simulated).
  void advanceWeek(CareerState career, {MatchResult? userMatchResult}) {
    final weekFixtures = career.fixtures
        .where((f) => f.matchweek == career.currentWeek)
        .toList();

    for (var i = 0; i < weekFixtures.length; i++) {
      final f = weekFixtures[i];
      final home = career.teams.firstWhere((t) => t.id == f.homeTeamId);
      final away = career.teams.firstWhere((t) => t.id == f.awayTeamId);

      final isUserMatch =
          f.homeTeamId == career.userClubId || f.awayTeamId == career.userClubId;

      final result = (isUserMatch && userMatchResult != null)
          ? userMatchResult
          : _simulator.simulateMatch(
              homeTeam: home,
              awayTeam: away,
              seed: Rng.deriveMatchSeed(
                career.seed,
                career.season,
                career.currentWeek,
                home.id,
                away.id,
              ),
            );

      career.playedResults.add(result);
      final idx = career.fixtures.indexWhere((x) => x.id == f.id);
      if (idx >= 0) {
        career.fixtures[idx] = Fixture(
          id: f.id,
          matchweek: f.matchweek,
          homeTeamId: f.homeTeamId,
          awayTeamId: f.awayTeamId,
          homeScore: result.homeScore,
          awayScore: result.awayScore,
        );
      }

      _updatePostMatchTeamState(career, home, result.homeScore, result.awayScore);
      _updatePostMatchTeamState(career, away, result.awayScore, result.homeScore);
    }

    // Weekly training progression for user club
    final userIdx = career.teams.indexWhere((t) => t.id == career.userClubId);
    if (userIdx >= 0) {
      final userClub = career.teams[userIdx];
      final updatedSquad = userClub.squad.map((p) {
        final st = career.playerStatuses[p.id] ??= PlayerStatus();
        return _trainingManager.applyWeeklyTraining(p, st, career.trainingFocus);
      }).toList();
      career.teams[userIdx] = userClub.copyWith(squad: updatedSquad);
    }

    career.currentWeek += 1;
  }

  void _updatePostMatchTeamState(
    CareerState career,
    Team team,
    int goalsFor,
    int goalsAgainst,
  ) {
    final idx = career.teams.indexWhere((t) => t.id == team.id);
    if (idx < 0) return;

    final moraleDelta = goalsFor > goalsAgainst
        ? 5.0
        : (goalsFor == goalsAgainst ? 0.0 : -5.0);
    final matchRating = goalsFor > goalsAgainst
        ? 7.2
        : (goalsFor == goalsAgainst ? 6.2 : 5.4);
    final newForm =
        (0.7 * team.form + 0.3 * (50.0 + 15.0 * (matchRating - 6.0)))
            .clamp(10.0, 95.0);
    final newMorale = (team.morale + moraleDelta).clamp(15.0, 95.0);
    final newFatigue = (team.avgFatigue + 4.0).clamp(0.0, 80.0);

    career.teams[idx] = team.copyWith(
      form: newForm,
      morale: newMorale,
      avgFatigue: newFatigue,
    );
  }

  MatchResult simulateFixture(Team home, Team away, {int? seed}) {
    return _simulator.simulateMatch(homeTeam: home, awayTeam: away, seed: seed);
  }

  List<LeagueTableEntry> computeStandings(
    List<Team> teams,
    List<MatchResult> playedResults,
  ) {
    final base = teams
        .map((t) => LeagueTableEntry(teamId: t.id, teamName: t.name))
        .toList();
    return _leagueManager.computeStandings(
      baseEntries: base,
      results: playedResults,
    );
  }
}
