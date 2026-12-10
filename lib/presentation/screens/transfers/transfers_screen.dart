import 'package:flutter/material.dart';

import '../../../career/transfer_manager.dart';
import '../../../domain/models/player.dart';
import '../../../domain/models/team.dart';

/// Transfer market screen placeholder for Stage 5 expansion.
class TransfersScreen extends StatelessWidget {
  final Team userTeam;
  final List<Player> marketPool;

  const TransfersScreen({
    super.key,
    required this.userTeam,
    required this.marketPool,
  });

  @override
  Widget build(BuildContext context) {
    final manager = TransferManager();
    return Scaffold(
      appBar: AppBar(
        title: Text('Transfer Pazarı (Bütçe: €${userTeam.budgetMillions}M)'),
      ),
      body: ListView.builder(
        itemCount: marketPool.length,
        itemBuilder: (context, i) {
          final p = marketPool[i];
          final price = manager.estimateValueMillions(p);
          return ListTile(
            leading: CircleAvatar(child: Text(p.position)),
            title: Text(p.name),
            subtitle: Text('GEN ${p.overall} • POT ${p.potential} • Yaş ${p.age}'),
            trailing: Text('€${price.toStringAsFixed(1)}M'),
          );
        },
      ),
    );
  }
}
