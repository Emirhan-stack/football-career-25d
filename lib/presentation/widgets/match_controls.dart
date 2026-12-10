import 'package:flutter/material.dart';

import '../../domain/models/match.dart';

/// Compact bottom HUD showing selected player, stamina bar, and optional quick actions.
class MatchControls extends StatelessWidget {
  final MatchState state;
  final bool isPlayingReplay;
  final VoidCallback onQuickPass;
  final VoidCallback onQuickShoot;
  final VoidCallback onReplayGoal;

  const MatchControls({
    super.key,
    required this.state,
    required this.isPlayingReplay,
    required this.onQuickPass,
    required this.onQuickShoot,
    required this.onReplayGoal,
  });

  @override
  Widget build(BuildContext context) {
    final selected = state.selectedPlayer;
    final owner = state.ballOwner;
    final homeHasBall = owner?.side == MatchSide.home;
    final staminaRatio = (selected.staminaPoints / 100.0).clamp(0.0, 1.0);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xC80E1722),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '#${selected.player.jerseyNumber} ${selected.player.name}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 44,
                        height: 5,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: staminaRatio,
                            backgroundColor: Colors.white24,
                            color: staminaRatio > 0.35
                                ? const Color(0xFF69F0AE)
                                : Colors.orangeAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    homeHasBall
                        ? 'Pas: Arkadaşa dokun • Şut: Kaleye dokun'
                        : 'Hareket: Sahaya dokun • Baskı: Rakip/Kaleye dokun',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (state.phase == MatchPhase.goalScored && !isPlayingReplay)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _ActionPill(
                      label: 'TEKRAR',
                      color: const Color(0xFF6A1B9A),
                      onTap: onReplayGoal,
                    ),
                  ),
                if (homeHasBall && !isPlayingReplay) ...[
                  _ActionPill(
                    label: 'PAS',
                    color: const Color(0xFF0288D1),
                    onTap: onQuickPass,
                  ),
                  const SizedBox(width: 8),
                  _ActionPill(
                    label: 'ŞUT',
                    color: const Color(0xFFD84315),
                    onTap: onQuickShoot,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionPill({
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withAlpha(230),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
        ),
      ),
    );
  }
}
