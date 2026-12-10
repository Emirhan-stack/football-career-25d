import 'package:flutter/material.dart';

import '../../../core/constants/pitch_constants.dart';
import '../../../domain/models/match.dart';
import '../../../domain/models/team.dart';
import '../../game/ball_renderer.dart';
import '../../game/effects_renderer.dart';
import '../../game/game_controller.dart';
import '../../game/pitch_renderer.dart';
import '../../game/player_renderer.dart';
import '../../widgets/match_controls.dart';
import '../../widgets/match_scoreboard.dart';

/// Playable 5v5 2.5D isometric match screen driven by 60Hz [GameController].
class MatchScreen extends StatefulWidget {
  final Team homeTeam;
  final Team awayTeam;
  final DifficultyLevel difficulty;
  final int seed;

  const MatchScreen({
    super.key,
    required this.homeTeam,
    required this.awayTeam,
    this.difficulty = DifficultyLevel.normal,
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

  @override
  void initState() {
    super.initState();
    _controller = GameController(
      homeTeam: widget.homeTeam,
      awayTeam: widget.awayTeam,
      difficulty: widget.difficulty,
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
          backgroundColor: const Color(0xFF132030),
          title: Text(
            'Maç Sonu: ${result.homeTeam.shortName} ${result.homeScore} - ${result.awayScore} ${result.awayTeam.shortName}',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 350,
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
                    constraints: const BoxConstraints(maxHeight: 120),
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
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).pop(result);
              },
              child: const Text('Tamam'),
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
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
          Text(awayVal, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = _controller.state;

    return Scaffold(
      backgroundColor: const Color(0xFF0A121D),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
          return Stack(
            children: [
              RepaintBoundary(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) {
                    _controller.handleScreenTap(details.localPosition, viewportSize);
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
                    isPaused: _controller.isPaused,
                    showDebugAi: _controller.showDebugAi,
                    isPlayingReplay: _controller.isPlayingReplay,
                    onTogglePause: _controller.togglePause,
                    onToggleDebugAi: _controller.toggleDebugAi,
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
                            color: const Color(0xE60D1724),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: Colors.amberAccent, width: 1.5),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'DEVRE ARASI (45\')',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: _controller.resumeSecondHalf,
                                child: const Text('2. Yarıyı Başlat'),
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
                              color: const Color(0xCC0D1724),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.amberAccent,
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
                    onReplayGoal: _controller.triggerLastGoalReplay,
                  ),
                ),
              ),
              if (viewportSize.height > viewportSize.width && !_rotateHintDismissed)
                Positioned(
                  top: 62,
                  left: 16,
                  right: 16,
                  child: Center(
                    child: Material(
                      color: const Color(0xE0132030),
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        onTap: () => setState(() => _rotateHintDismissed = true),
                        borderRadius: BorderRadius.circular(20),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          child: Text(
                            '📱 Yatay oynamak için telefonu yan çevirin (kapatmak için dokun)',
                            style: TextStyle(color: Colors.amberAccent, fontSize: 11.5),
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

    // 1. Stadium backdrop, grass stripes, and futsal lines
    pitchRenderer.paintTurfAndLines(canvas, size, iso);

    // 2. Immediate tap feedback rings on ground
    effectsRenderer.paintTapFeedbacks(canvas, iso, state.tapFeedbacks);

    // 3. Depth-sorted 2.5D entities (left goal, right goal, 10 players, ball)
    final items = <_IsoRenderItem>[
      _IsoRenderItem(
        PitchConstants.minX,
        (c) => pitchRenderer.paintGoal(c, iso, isLeftGoal: true),
      ),
      _IsoRenderItem(
        PitchConstants.maxX,
        (c) => pitchRenderer.paintGoal(c, iso, isLeftGoal: false),
      ),
      _IsoRenderItem(
        snap.ballPosition.x + snap.ballPosition.y + 0.04,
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
          pSnap.position.x + pSnap.position.y,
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
