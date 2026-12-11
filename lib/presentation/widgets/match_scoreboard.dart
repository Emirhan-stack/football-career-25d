import 'package:flutter/material.dart';

import '../../core/math/iso.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utilities/color_utils.dart';
import '../../domain/models/match.dart';

/// Broadcast-style top scoreboard with Gold-Dark FC styling, ball speed (KM/S),
/// camera switcher, sound toggle, and live Turkish Spiker subtitle bar.
class MatchScoreboard extends StatelessWidget {
  final MatchState state;
  final int ballSpeedKmh;
  final String spikerLine;
  final CameraPerspectiveMode cameraMode;
  final bool soundEnabled;
  final bool isPaused;
  final bool showDebugAi;
  final bool isPlayingReplay;
  final VoidCallback onTogglePause;
  final VoidCallback onToggleDebugAi;
  final VoidCallback onToggleCamera;
  final VoidCallback onToggleSound;
  final VoidCallback onExit;

  const MatchScoreboard({
    super.key,
    required this.state,
    required this.ballSpeedKmh,
    required this.spikerLine,
    required this.cameraMode,
    required this.soundEnabled,
    required this.isPaused,
    required this.showDebugAi,
    required this.isPlayingReplay,
    required this.onTogglePause,
    required this.onToggleDebugAi,
    required this.onToggleCamera,
    required this.onToggleSound,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    final homeColor = ColorUtils.fromHex(state.homeTeam.primaryColorHex);
    final awayColor = ColorUtils.fromHex(state.awayTeam.primaryColorHex);

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MiniIconBtn(
                      icon: Icons.arrow_back_rounded,
                      tooltip: 'Çıkış',
                      onPressed: onExit,
                    ),
                    const SizedBox(width: 6),
                    _MiniIconBtn(
                      icon: cameraMode == CameraPerspectiveMode.broadcast
                          ? Icons.videocam_rounded
                          : Icons.view_in_ar_rounded,
                      tooltip: cameraMode.labelTr,
                      onPressed: onToggleCamera,
                    ),
                  ],
                ),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xE60B0E14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isPlayingReplay
                          ? Colors.redAccent
                          : AppTheme.gold.withAlpha(180),
                      width: 1.2,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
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
                      _TeamTag(shortName: state.homeTeam.shortName, color: homeColor),
                      const SizedBox(width: 10),
                      Text(
                        '${state.homeScore}  -  ${state.awayScore}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(width: 10),
                      _TeamTag(shortName: state.awayTeam.shortName, color: awayColor),
                      Container(
                        margin: const EdgeInsets.only(left: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1B2230),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          "${state.displayMinute}'",
                          style: const TextStyle(
                            color: AppTheme.neonLime,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xCC0B0E14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.speed_rounded,
                            size: 13,
                            color: AppTheme.cyanAccent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$ballSpeedKmh KM/S',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    _MiniIconBtn(
                      icon: soundEnabled
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_rounded,
                      tooltip: 'Ses',
                      onPressed: onToggleSound,
                    ),
                    const SizedBox(width: 6),
                    _MiniIconBtn(
                      icon: Icons.bug_report_outlined,
                      tooltip: 'YZ Hata Ayıklama',
                      active: showDebugAi,
                      onPressed: onToggleDebugAi,
                    ),
                    const SizedBox(width: 6),
                    _MiniIconBtn(
                      icon: isPaused
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      tooltip: isPaused ? 'Devam' : 'Duraklat',
                      onPressed: onTogglePause,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xBF0B0E14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.gold.withAlpha(80)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.mic_rounded,
                    size: 12,
                    color: AppTheme.goldBright,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      spikerLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniIconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback onPressed;

  const _MiniIconBtn({
    required this.icon,
    required this.tooltip,
    this.active = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        backgroundColor: active
            ? AppTheme.gold.withAlpha(200)
            : const Color(0xCC0B0E14),
        foregroundColor: active ? Colors.black : Colors.white,
      ),
      icon: Icon(icon, size: 18),
      tooltip: tooltip,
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
          width: 9,
          height: 15,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: Colors.white54, width: 0.8),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          shortName,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
