import 'package:flutter/material.dart';

import '../../../domain/models/team.dart';

/// Squad management screen placeholder for Stage 5 expansion.
class SquadScreen extends StatelessWidget {
  final Team team;

  const SquadScreen({super.key, required this.team});

  @override
  Widget build(BuildContext context) {
    final starters = team.startingFive;
    return Scaffold(
      appBar: AppBar(title: Text('${team.name} — İlk 5 ve Kadro')),
      body: ListView.builder(
        itemCount: team.squad.length,
        itemBuilder: (context, i) {
          final p = team.squad[i];
          final isStarter = starters.any((s) => s.id == p.id);
          return ListTile(
            leading: CircleAvatar(child: Text(p.position)),
            title: Text(p.name),
            subtitle: Text('GEN ${p.overall} • POT ${p.potential} • Yaş ${p.age}'),
            trailing: isStarter ? const Icon(Icons.star, color: Colors.amber) : null,
          );
        },
      ),
    );
  }
}
