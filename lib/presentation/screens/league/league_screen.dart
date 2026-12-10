import 'package:flutter/material.dart';

import '../../../domain/models/competition.dart';

/// League standings screen placeholder for Stage 5 expansion.
class LeagueScreen extends StatelessWidget {
  final String leagueName;
  final List<LeagueTableEntry> standings;

  const LeagueScreen({
    super.key,
    required this.leagueName,
    required this.standings,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(leagueName)),
      body: ListView.builder(
        itemCount: standings.length,
        itemBuilder: (context, i) {
          final row = standings[i];
          return ListTile(
            leading: Text('${i + 1}.'),
            title: Text(row.teamName),
            trailing: Text('${row.points} P (AV ${row.goalDifference})'),
          );
        },
      ),
    );
  }
}
