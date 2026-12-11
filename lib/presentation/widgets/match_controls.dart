import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/models/match.dart';

/// Compact bottom HUD showing selected player, stamina, sprint & swipe hints,
/// and quick Pass/Shoot/Replay pills.
class MatchControls extends StatelessWidget {
  final MatchState state;
  final bool isPlayingReplay;
  final VoidCallback onQuickPass;
  final VoidCallback onQuickShoot;
  final VoidCallback onSprint;
  final VoidCallback onReplayGoal;

  const MatchControls({
    super.key,
    required this.state,
    required this.isPlayingReplay,
    required this.onQuickPass,
    required this.onQuickShoot,
    required this.onSprint,
    required this.onReplayGoal,
  });

  @override
  Widget build(BuildContext context) {
    final selected = state.selectedPlayer;
    final owner = state.ballOwner;
    final homeHasBall = owner?.side == MatchSide.home;
    final staminaRatio = (selected.staminaPoints / 100.0).clamp(0.0, 1.0);
    final isSprinting = selected.sprintTimer > 0.0;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xD60B0E14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.gold.withAlpha(110)),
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
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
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
                            color: isSprinting
                                ? AppTheme.cyanAccent
                                : (staminaRatio > 0.35
                                    ? AppTheme.neonLime
                                    : Colors.orangeAccent),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    homeHasBall
                        ? 'Dokun veya Sürükle-Bırak: Nişanlı Şut / Pas'
                        : 'Dokun veya Sürükle: Koş • Çift Dokun: Depar',
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 10,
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
                      color: AppTheme.gold,
                      textColor: Colors.black,
                      onTap: onReplayGoal,
                    ),
                  ),
                if (!isPlayingReplay)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _ActionPill(
                      label: isSprinting ? 'DEPAR!' : 'DEPAR',
                      color: isSprinting
                          ? AppTheme.cyanAccent
                          : const Color(0xFF1F2A3A),
                      textColor: isSprinting ? Colors.black : Colors.white,
                      onTap: onSprint,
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
                    color: AppTheme.neonLime,
                    textColor: Colors.black,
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
  final Color textColor;
  final VoidCallback onTap;

  const _ActionPill({
    required this.label,
    required this.color,
    this.textColor = Colors.white,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withAlpha(235),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              color: textColor,
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ),
    );
  }
}
