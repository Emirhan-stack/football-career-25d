import 'package:flutter/material.dart';

import '../../core/utilities/color_utils.dart';
import '../../domain/models/match.dart';

/// Broadcast-style top scoreboard overlay for playable 5v5 matches.
class MatchScoreboard extends StatelessWidget {
  final MatchState state;
  final bool isPaused;
  final bool showDebugAi;
  final bool isPlayingReplay;
  final VoidCallback onTogglePause;
  final VoidCallback onToggleDebugAi;
  final VoidCallback onExit;

  const MatchScoreboard({
    super.key,
    required this.state,
    required this.isPaused,
    required this.showDebugAi,
    required this.isPlayingReplay,
    required this.onTogglePause,
    required this.onToggleDebugAi,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    final homeColor = ColorUtils.fromHex(state.homeTeam.primaryColorHex);
    final awayColor = ColorUtils.fromHex(state.awayTeam.primaryColorHex);

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              onPressed: onExit,
              style: IconButton.styleFrom(
                backgroundColor: Colors.black54,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.arrow_back_rounded, size: 20),
              tooltip: 'Çıkış',
            ),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xD90E1722),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isPlayingReplay ? Colors.amberAccent : Colors.white24,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isPlayingReplay)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.redAccent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'TEKRAR',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  _TeamTag(
                    shortName: state.homeTeam.shortName,
                    color: homeColor,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${state.homeScore}  -  ${state.awayScore}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(width: 10),
                  _TeamTag(
                    shortName: state.awayTeam.shortName,
                    color: awayColor,
                  ),
                  Container(
                    margin: const EdgeInsets.only(left: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F3A52),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      "${state.displayMinute}'",
                      style: const TextStyle(
                        color: Color(0xFF80D8FF),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: onToggleDebugAi,
                  style: IconButton.styleFrom(
                    backgroundColor: showDebugAi
                        ? Colors.amber.withAlpha(180)
                        : Colors.black54,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.bug_report_outlined, size: 19),
                  tooltip: 'YZ Hata Ayıklama',
                ),
                const SizedBox(width: 6),
                IconButton(
                  onPressed: onTogglePause,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black54,
                    foregroundColor: Colors.white,
                  ),
                  icon: Icon(
                    isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                    size: 22,
                  ),
                  tooltip: isPaused ? 'Devam Et' : 'Duraklat',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TeamTag extends StatelessWidget {
  final String shortName;
  final Color color;

  const _TeamTag({required this.shortName, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: Colors.white54, width: 0.8),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          shortName,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
