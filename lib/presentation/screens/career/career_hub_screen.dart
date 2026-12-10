import 'package:flutter/material.dart';

import '../../../career/career_manager.dart';
import '../../../domain/models/competition.dart';
import '../../../domain/models/team.dart';
import '../../widgets/career_navigation.dart';

/// Preview Career Hub showing 10-club league table, 18-week fixtures, and 5v5 squad.
class CareerHubScreen extends StatefulWidget {
  final List<Team> teams;
  final Team selectedClub;

  const CareerHubScreen({
    super.key,
    required this.teams,
    required this.selectedClub,
  });

  @override
  State<CareerHubScreen> createState() => _CareerHubScreenState();
}

class _CareerHubScreenState extends State<CareerHubScreen> {
  final CareerManager _career = CareerManager();
  late final List<Fixture> _fixtures;
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _fixtures = _career.createSeasonFixtures(widget.teams);
  }

  @override
  Widget build(BuildContext context) {
    final teamNames = {for (final t in widget.teams) t.id: t.name};
    final table = _career.computeStandings(widget.teams, const []);

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.selectedClub.name} — Kariyer Merkezi'),
      ),
      body: switch (_tabIndex) {
        0 => ListView.builder(
            itemCount: table.length,
            itemBuilder: (context, index) {
              final row = table[index];
              final isMine = row.teamId == widget.selectedClub.id;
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
            itemCount: _fixtures.length,
            itemBuilder: (context, index) {
              final f = _fixtures[index];
              return ListTile(
                dense: true,
                leading: Text('${f.matchweek}. Hft'),
                title: Text(
                  '${teamNames[f.homeTeamId] ?? f.homeTeamId} vs ${teamNames[f.awayTeamId] ?? f.awayTeamId}',
                ),
              );
            },
          ),
        _ => ListView.builder(
            itemCount: widget.selectedClub.squad.length,
            itemBuilder: (context, index) {
              final p = widget.selectedClub.squad[index];
              final isStarter =
                  widget.selectedClub.startingFive.any((s) => s.id == p.id);
              return ListTile(
                leading: CircleAvatar(child: Text(p.position)),
                title: Text(p.name),
                subtitle: Text(
                  'Yaş: ${p.age} • Hız:${p.speed} Şut:${p.shooting} Pas:${p.passing} Sav:${p.defending}',
                ),
                trailing: Chip(
                  label: Text('${p.overall}${isStarter ? " ★" : ""}'),
                ),
              );
            },
          ),
      },
      bottomNavigationBar: CareerNavigation(
        currentIndex: _tabIndex,
        onSelect: (idx) => setState(() => _tabIndex = idx),
      ),
    );
  }
}
