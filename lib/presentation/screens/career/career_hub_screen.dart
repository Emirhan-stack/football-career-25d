import 'package:flutter/material.dart';

import '../../../career/career_manager.dart';
import '../../../career/training_manager.dart';
import '../../../core/math/rng.dart';
import '../../../domain/models/match.dart';
import '../../../domain/models/team.dart';
import '../../widgets/career_navigation.dart';
import '../match/match_screen.dart';

/// Interactive Career Hub: play or simulate weekly fixtures, inspect standings,
/// change tactics & training focus, and track player growth.
class CareerHubScreen extends StatefulWidget {
  final List<Team> teams;
  final Team selectedClub;
  final DifficultyLevel difficulty;

  const CareerHubScreen({
    super.key,
    required this.teams,
    required this.selectedClub,
    this.difficulty = DifficultyLevel.normal,
  });

  @override
  State<CareerHubScreen> createState() => _CareerHubScreenState();
}

class _CareerHubScreenState extends State<CareerHubScreen> {
  final CareerManager _careerManager = CareerManager();
  late final CareerState _career;
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _career = _careerManager.startNewCareer(
      teams: widget.teams,
      userClubId: widget.selectedClub.id,
    );
  }

  Future<void> _playCurrentMatch() async {
    final f = _careerManager.nextUserFixture(_career);
    if (f == null) return;

    final home = _career.teams.firstWhere((t) => t.id == f.homeTeamId);
    final away = _career.teams.firstWhere((t) => t.id == f.awayTeamId);

    final result = await Navigator.of(context).push<MatchResult>(
      MaterialPageRoute<MatchResult>(
        builder: (_) => MatchScreen(
          homeTeam: home,
          awayTeam: away,
          difficulty: widget.difficulty,
          seed: Rng.deriveMatchSeed(
            _career.seed,
            _career.season,
            _career.currentWeek,
            home.id,
            away.id,
          ),
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _careerManager.advanceWeek(_career, userMatchResult: result);
      });
    }
  }

  void _simulateCurrentWeek() {
    setState(() {
      _careerManager.advanceWeek(_career);
    });
  }

  void _updateTactic(TacticStyle tactic) {
    final idx = _career.teams.indexWhere((t) => t.id == _career.userClubId);
    if (idx < 0) return;
    setState(() {
      _career.teams[idx] = _career.teams[idx].copyWith(tactic: tactic);
    });
  }

  @override
  Widget build(BuildContext context) {
    final userClub = _career.userClub;
    final teamNames = {for (final t in _career.teams) t.id: t.name};
    final table = _careerManager.computeStandings(_career.teams, _career.playedResults);
    final nextFixture = _careerManager.nextUserFixture(_career);
    final seasonFinished = nextFixture == null;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 46,
        title: Text('${userClub.name} • Hafta ${_career.currentWeek.clamp(1, 18)}/18'),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF162436),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white24),
            ),
            child: seasonFinished
                ? Text(
                    'Sezon Tamamlandı! Şampiyon: ${table.first.teamName} (${table.first.points} P)',
                    style: const TextStyle(
                      color: Colors.amberAccent,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  )
                : Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sıradaki Maç (${nextFixture.matchweek}. Hafta)',
                              style: const TextStyle(color: Colors.white60, fontSize: 12),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${teamNames[nextFixture.homeTeamId]} vs ${teamNames[nextFixture.awayTeamId]}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Form: ${userClub.form.round()} • Moral: ${userClub.morale.round()} • Bütçe: €${userClub.budgetMillions}M',
                              style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                      FilledButton(
                        onPressed: _playCurrentMatch,
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2E7D32)),
                        child: const Text('Oyna'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: _simulateCurrentWeek,
                        child: const Text('Simüle Et'),
                      ),
                    ],
                  ),
          ),
          Expanded(
            child: switch (_tabIndex) {
              0 => ListView.builder(
                  itemCount: table.length,
                  itemBuilder: (context, index) {
                    final row = table[index];
                    final isMine = row.teamId == userClub.id;
                    return ListTile(
                      tileColor: isMine ? Colors.blue.withAlpha(31) : null,
                      leading: CircleAvatar(
                        radius: 14,
                        child: Text('${index + 1}', style: const TextStyle(fontSize: 12)),
                      ),
                      title: Text(row.teamName),
                      trailing: Text(
                        'O:${row.played}  AV:${row.goalDifference}  P:${row.points}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    );
                  },
                ),
              1 => ListView.builder(
                  itemCount: _career.fixtures.length,
                  itemBuilder: (context, index) {
                    final f = _career.fixtures[index];
                    final scoreStr =
                        f.isPlayed ? '  (${f.homeScore} - ${f.awayScore})' : '';
                    return ListTile(
                      dense: true,
                      leading: Text('${f.matchweek}. Hft'),
                      title: Text(
                        '${teamNames[f.homeTeamId] ?? f.homeTeamId} vs ${teamNames[f.awayTeamId] ?? f.awayTeamId}$scoreStr',
                      ),
                    );
                  },
                ),
              _ => ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    Wrap(
                      spacing: 8,
                      children: TacticStyle.values
                          .map(
                            (t) => ChoiceChip(
                              label: Text(t.labelTr),
                              selected: userClub.tactic == t,
                              onSelected: (_) => _updateTactic(t),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: TrainingFocus.values
                          .map(
                            (f) => ChoiceChip(
                              label: Text('Antrenman: ${f.labelTr}'),
                              selected: _career.trainingFocus == f,
                              onSelected: (_) =>
                                  setState(() => _career.trainingFocus = f),
                            ),
                          )
                          .toList(),
                    ),
                    const Divider(height: 20),
                    for (final p in userClub.squad)
                      ListTile(
                        leading: CircleAvatar(child: Text(p.position)),
                        title: Text('#${p.jerseyNumber} ${p.name}'),
                        subtitle: Text(
                          'Yaş: ${p.age} • Hız:${p.speed} Şut:${p.shooting} Pas:${p.passing} Sav:${p.defending}',
                        ),
                        trailing: Chip(
                          label: Text(
                            '${p.overall}${userClub.startingFive.any((s) => s.id == p.id) ? " ★" : ""}',
                          ),
                        ),
                      ),
                  ],
                ),
            },
          ),
        ],
      ),
      bottomNavigationBar: CareerNavigation(
        currentIndex: _tabIndex,
        onSelect: (idx) => setState(() => _tabIndex = idx),
      ),
    );
  }
}
