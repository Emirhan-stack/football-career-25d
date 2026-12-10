import 'dart:io';

import 'package:football_career_25d/core/config/game_config.dart';
import 'package:football_career_25d/data/repositories/club_repository.dart';
import 'package:football_career_25d/domain/engines/match_engine.dart';
import 'package:football_career_25d/domain/engines/simulation_engine.dart';
import 'package:football_career_25d/domain/models/match.dart';

/// Section 7.7 headless calibration script comparing [SimulationEngine]
/// against headless [MatchEngine] AI-vs-AI runs.
Future<void> main() async {
  final repo = ClubRepository();
  final dataset = repo.parseSplitJson(
    leaguesJson: await File('assets/data/leagues.json').readAsString(),
    clubsJson: await File('assets/data/clubs.json').readAsString(),
    playersJson: await File('assets/data/players.json').readAsString(),
  );

  final home = dataset.teams[0];
  final away = dataset.teams[1];

  const simRuns = 500;
  var simHomeGoals = 0;
  var simAwayGoals = 0;
  var simHomeShots = 0;
  var simAwayShots = 0;

  for (var i = 0; i < simRuns; i++) {
    final res = SimulationEngine(seed: 1000 + i).simulateMatch(
      homeTeam: home,
      awayTeam: away,
      seed: 1000 + i,
    );
    simHomeGoals += res.homeScore;
    simAwayGoals += res.awayScore;
    simHomeShots += res.statistics.homeShots;
    simAwayShots += res.statistics.awayShots;
  }

  const playRuns = 25;
  var playHomeGoals = 0;
  var playAwayGoals = 0;
  for (var i = 0; i < playRuns; i++) {
    final eng = MatchEngine.create(seed: 2000 + i);
    final st = eng.createMatch(homeTeam: home, awayTeam: away, seed: 2000 + i);
    while (st.phase != MatchPhase.fullTime) {
      eng.step(st, GameConfig.fixedDt);
      if (st.phase == MatchPhase.halfTime) {
        eng.resumeSecondHalf(st);
      }
    }
    playHomeGoals += st.homeScore;
    playAwayGoals += st.awayScore;
  }

  stdout.writeln(
    'Simulation ($simRuns matches): avg goals/match=${((simHomeGoals + simAwayGoals) / simRuns).toStringAsFixed(2)}, '
    'avg shots/match=${((simHomeShots + simAwayShots) / simRuns).toStringAsFixed(2)}',
  );
  stdout.writeln(
    'Headless 5v5 ($playRuns matches): avg goals/match=${((playHomeGoals + playAwayGoals) / playRuns).toStringAsFixed(2)}',
  );
}
