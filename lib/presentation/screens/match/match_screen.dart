import 'package:flutter/material.dart';

import '../../../core/constants/pitch_constants.dart';
import '../../../core/math/iso.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/models/match.dart';
import '../../../domain/models/team.dart';
import '../../game/ball_renderer.dart';
import '../../game/effects_renderer.dart';
import '../../game/game_controller.dart';
import '../../game/pitch_renderer.dart';
import '../../game/player_renderer.dart';
import '../../widgets/match_controls.dart';
import '../../widgets/match_scoreboard.dart';

/// Playable 5v5 2.5D match screen supporting Broadcast & Isometric cameras,
/// contextual tap, swipe-to-shoot aiming, double-tap sprint, sound & Turkish spiker.
class MatchScreen extends StatefulWidget {
  final Team homeTeam;
  final Team awayTeam;
  final DifficultyLevel difficulty;
  final CameraPerspectiveMode initialCameraMode;
  final int seed;

  const MatchScreen({
    super.key,
    required this.homeTeam,
    required this.awayTeam,
    this.difficulty = DifficultyLevel.normal,
    this.initialCameraMode = CameraPerspectiveMode.broadcast,
    this.seed = 1337,
  });

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen>
    with SingleTickerProviderStateMixin {
  late final GameController _controller;
  final PitchRenderer _pitchRenderer = PitchRenderer();
  final PlayerRenderer _playerRenderer = const PlayerRenderer();
  final BallRenderer _ballRenderer = const BallRenderer();
  final EffectsRenderer _effectsRenderer = const EffectsRenderer();
  bool _fullTimeDialogShown = false;
  bool _rotateHintDismissed = false;

  int? _activePointerId;
  Offset? _pointerDownPos;
  bool _isDragging = false;
  bool _dragAiming = false;
  int _lastTapMs = 0;

  @override
  void initState() {
    super.initState();
    _controller = GameController(
      homeTeam: widget.homeTeam,
      awayTeam: widget.awayTeam,
      difficulty: widget.difficulty,
      cameraMode: widget.initialCameraMode,
      seed: widget.seed,
    );
    _controller.addListener(_onStateChanged);
    _controller.start(this);
  }

  void _onStateChanged() {
    if (!mounted) return;
    if (_controller.state.phase == MatchPhase.fullTime && !_fullTimeDialogShown) {
      _fullTimeDialogShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showFullTimeSummary();
      });
    }
    setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onStateChanged);
    _controller.dispose();
    super.dispose();
  }

  void _showFullTimeSummary() {
    final result = _controller.buildResult();
    final stats = result.statistics;
    final goalEvents =
        result.events.where((e) => e.type == MatchEventType.goal).toList();

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.gold),
          ),
          title: Text(
            'Maç Sonu: ${result.homeTeam.shortName} ${result.homeScore} - ${result.awayScore} ${result.awayTeam.shortName}',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
          ),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _statRow('Şut', '${stats.homeShots}', '${stats.awayShots}'),
                _statRow(
                  'İsabetli Şut',
                  '${stats.homeShotsOnTarget}',
                  '${stats.awayShotsOnTarget}',
                ),
                _statRow(
                  'Topa Sahip Olma',
                  '%${stats.homePossessionPercent}',
                  '%${stats.awayPossessionPercent}',
                ),
                _statRow('Pas', '${stats.homePasses}', '${stats.awayPasses}'),
                _statRow('Kurtarış', '${stats.homeSaves}', '${stats.awaySaves}'),
                _statRow('Korner', '${stats.homeCorners}', '${stats.awayCorners}'),
                if (goalEvents.isNotEmpty) ...[
                  const Divider(color: Colors.white24, height: 18),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 110),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: goalEvents.length,
                      itemBuilder: (_, i) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          goalEvents[i].description,
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.neonLime,
                foregroundColor: Colors.black,
              ),
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).pop(result);
              },
              child: const Text('Devam Et', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        );
      },
    );
  }

  Widget _statRow(String label, String homeVal, String awayVal) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(homeVal, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          Text(label, style: const TextStyle(color: AppTheme.textMuted, fontSize: 12.5)),
          Text(awayVal, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = _controller.state;

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
          return Stack(
            children: [
              RepaintBoundary(
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (event) {
                    if (_activePointerId != null) return;
                    _activePointerId = event.pointer;
                    _pointerDownPos = event.localPosition;
                    _isDragging = false;
                    _dragAiming = false;
                  },
                  onPointerMove: (event) {
                    if (event.pointer != _activePointerId || _pointerDownPos == null) {
                      return;
                    }
                    final dist = (event.localPosition - _pointerDownPos!).distance;
                    if (dist >= 12.0) {
                      _isDragging = true;
                    }
                    if (!_isDragging) return;

                    final homeOwnsBall =
                        _controller.state.ballOwner?.side == MatchSide.home;
                    if (homeOwnsBall || _dragAiming) {
                      if (!_dragAiming) {
                        _dragAiming = true;
                        _controller.beginAim(_pointerDownPos!, viewportSize);
                      }
                      _controller.updateAim(event.localPosition, viewportSize);
                    } else {
                      _controller.steerSelected(event.localPosition, viewportSize);
                    }
                  },
                  onPointerUp: (event) {
                    if (event.pointer != _activePointerId) return;
                    if (_isDragging && _dragAiming) {
                      _controller.endAim();
                    } else if (!_isDragging) {
                      final nowMs = DateTime.now().millisecondsSinceEpoch;
                      if (nowMs - _lastTapMs <= 250) {
                        _controller.handleDoubleTap();
                      }
                      _lastTapMs = nowMs;
                      _controller.handleScreenTap(event.localPosition, viewportSize);
                    }
                    _activePointerId = null;
                    _pointerDownPos = null;
                    _isDragging = false;
                    _dragAiming = false;
                  },
                  onPointerCancel: (event) {
                    if (event.pointer != _activePointerId) return;
                    _activePointerId = null;
                    _pointerDownPos = null;
                    _isDragging = false;
                    _dragAiming = false;
                    _controller.cancelAim();
                  },
                  child: CustomPaint(
                    size: viewportSize,
                    painter: _MatchCanvasPainter(
                      controller: _controller,
                      pitchRenderer: _pitchRenderer,
                      playerRenderer: _playerRenderer,
                      ballRenderer: _ballRenderer,
                      effectsRenderer: _effectsRenderer,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: RepaintBoundary(
                  child: MatchScoreboard(
                    state: state,
                    ballSpeedKmh: _controller.ballSpeedKmh,
                    spikerLine: _controller.spikerLine,
                    cameraMode: _controller.camera.mode,
                    soundEnabled: _controller.sound.enabled,
                    isPaused: _controller.isPaused,
                    showDebugAi: _controller.showDebugAi,
                    isPlayingReplay: _controller.isPlayingReplay,
                    onTogglePause: _controller.togglePause,
                    onToggleDebugAi: _controller.toggleDebugAi,
                    onToggleCamera: _controller.toggleCameraMode,
                    onToggleSound: _controller.toggleSound,
                    onExit: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
              if (state.statusBanner != null)
                Center(
                  child: state.phase == MatchPhase.halfTime
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 26,
                            vertical: 18,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xE60B0E14),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppTheme.gold, width: 1.5),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                "DEVRE ARASI (45')",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppTheme.neonLime,
                                  foregroundColor: Colors.black,
                                ),
                                onPressed: _controller.resumeSecondHalf,
                                child: const Text(
                                  '2. Yarıyı Başlat',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ),
                        )
                      : IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xD90B0E14),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppTheme.gold,
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              state.statusBanner!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                        ),
                ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: RepaintBoundary(
                  child: MatchControls(
                    state: state,
                    isPlayingReplay: _controller.isPlayingReplay,
                    onQuickPass: _controller.quickPass,
                    onQuickShoot: _controller.quickShoot,
                    onSprint: _controller.handleDoubleTap,
                    onReplayGoal: _controller.triggerLastGoalReplay,
                  ),
                ),
              ),
              if (viewportSize.height > viewportSize.width && !_rotateHintDismissed)
                Positioned(
                  top: 84,
                  left: 16,
                  right: 16,
                  child: Center(
                    child: Material(
                      color: const Color(0xE0141923),
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        onTap: () => setState(() => _rotateHintDismissed = true),
                        borderRadius: BorderRadius.circular(20),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          child: Text(
                            '📱 Yatay oynamak için telefonu yan çevirin (kapatmak için dokun)',
                            style: TextStyle(color: AppTheme.goldBright, fontSize: 11.5),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _IsoRenderItem {
  final double depth;
  final void Function(Canvas canvas) draw;

  _IsoRenderItem(this.depth, this.draw);
}

class _MatchCanvasPainter extends CustomPainter {
  final GameController controller;
  final PitchRenderer pitchRenderer;
  final PlayerRenderer playerRenderer;
  final BallRenderer ballRenderer;
  final EffectsRenderer effectsRenderer;

  _MatchCanvasPainter({
    required this.controller,
    required this.pitchRenderer,
    required this.playerRenderer,
    required this.ballRenderer,
    required this.effectsRenderer,
  }) : super(repaint: controller);

  @override
  void paint(Canvas canvas, Size size) {
    final state = controller.state;
    final snap = controller.displaySnapshot;
    final iso = controller.camera.projectionFor(size);

    // 1. Stadium tribunes, animated crowd, LED boards, turf & lines
    pitchRenderer.paintTurfAndLines(
      canvas,
      size,
      iso,
      homeTeam: state.homeTeam,
      awayTeam: state.awayTeam,
      animClock: state.tickCount / 60.0,
    );

    // 2. Tap feedback rings, open-pass guide, & active swipe-to-shoot aim line
    effectsRenderer.paintTapFeedbacks(canvas, iso, state.tapFeedbacks);
    final passCandidate = controller.bestOpenPassTarget;
    if (passCandidate != null) {
      effectsRenderer.paintPassTargetIndicator(
        canvas,
        iso,
        passCandidate.position,
      );
    }
    if (controller.aimStartWorld != null && controller.aimTargetWorld != null) {
      effectsRenderer.paintAimPreview(
        canvas,
        iso,
        originWorld: controller.aimStartWorld!,
        targetWorld: controller.aimTargetWorld!,
        powerRatio: controller.aimPowerRatio,
      );
    }

    // 3. Depth-sorted 2.5D entities using iso.depthKey(x, y)
    final items = <_IsoRenderItem>[
      _IsoRenderItem(
        iso.depthKey(PitchConstants.minX, 0.0),
        (c) => pitchRenderer.paintGoal(c, iso, isLeftGoal: true),
      ),
      _IsoRenderItem(
        iso.depthKey(PitchConstants.maxX, 0.0),
        (c) => pitchRenderer.paintGoal(c, iso, isLeftGoal: false),
      ),
      _IsoRenderItem(
        iso.depthKey(snap.ballPosition.x, snap.ballPosition.y) + 0.04,
        (c) => ballRenderer.paintBall(
          c,
          iso,
          runtimeBall: state.ball,
          position: snap.ballPosition,
          spinPhase: snap.ballSpinPhase,
        ),
      ),
    ];

    for (var i = 0; i < snap.players.length && i < state.players.length; i++) {
      final pSnap = snap.players[i];
      final pRuntime = state.players[i];
      final team = pSnap.side == MatchSide.home ? state.homeTeam : state.awayTeam;
      final isSelected = pSnap.id == state.selectedHomePlayerId;
      final hasBall = snap.ballOwnerId == pSnap.id;

      items.add(
        _IsoRenderItem(
          iso.depthKey(pSnap.position.x, pSnap.position.y),
          (c) => playerRenderer.paintPlayer(
            c,
            iso,
            runtimeState: pRuntime,
            snapshot: pSnap,
            team: team,
            isSelected: isSelected,
            hasBall: hasBall,
            showDebugAi: controller.showDebugAi,
          ),
        ),
      );
    }

    items.sort((a, b) => a.depth.compareTo(b.depth));
    for (final item in items) {
      item.draw(canvas);
    }

    // 4. Goal celebration particles
    if (state.phase == MatchPhase.goalScored) {
      effectsRenderer.paintGoalCelebrationParticles(
        canvas,
        size,
        state.phaseTimerSeconds,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MatchCanvasPainter oldDelegate) => true;
}
