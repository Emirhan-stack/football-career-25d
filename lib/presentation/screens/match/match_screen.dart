import 'package:flutter/material.dart';

import '../../../core/constants/pitch_constants.dart';
import '../../../domain/models/match.dart';
import '../../../domain/models/team.dart';
import '../../game/ball_renderer.dart';
import '../../game/game_controller.dart';
import '../../game/pitch_renderer.dart';
import '../../game/player_renderer.dart';
import '../../widgets/match_controls.dart';
import '../../widgets/match_scoreboard.dart';

/// Playable 5v5 2.5D isometric match screen driven by [GameController].
class MatchScreen extends StatefulWidget {
  final Team homeTeam;
  final Team awayTeam;

  const MatchScreen({
    super.key,
    required this.homeTeam,
    required this.awayTeam,
  });

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen>
    with SingleTickerProviderStateMixin {
  late final GameController _controller;
  final PitchRenderer _pitchRenderer = const PitchRenderer();
  final PlayerRenderer _playerRenderer = const PlayerRenderer();
  final BallRenderer _ballRenderer = const BallRenderer();
  bool _fullTimeDialogShown = false;

  @override
  void initState() {
    super.initState();
    _controller = GameController(
      homeTeam: widget.homeTeam,
      awayTeam: widget.awayTeam,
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
            width: 340,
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
                _statRow('Korner', '${stats.homeCorners}', '${stats.awayCorners}'),
                if (result.events.isNotEmpty) ...[
                  const Divider(color: Colors.white24, height: 20),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 130),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: result.events.length,
                      itemBuilder: (_, i) {
                        final ev = result.events[i];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            ev.description,
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        );
                      },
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
                Navigator.of(context).pop();
              },
              child: const Text('Menüye Dön'),
            ),
          ],
        );
      },
    );
  }

  Widget _statRow(String label, String homeVal, String awayVal) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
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
      backgroundColor: const Color(0xFF0D1724),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
          return Stack(
            children: [
              GestureDetector(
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
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: MatchScoreboard(
                  state: state,
                  isPaused: _controller.isPaused,
                  onTogglePause: _controller.togglePause,
                  onExit: () => Navigator.of(context).pop(),
                ),
              ),
              if (state.statusBanner != null)
                Center(
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xCC0D1724),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.amberAccent, width: 1.5),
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
                child: MatchControls(
                  state: state,
                  onQuickPass: _controller.quickPass,
                  onQuickShoot: _controller.quickShoot,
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

  _MatchCanvasPainter({
    required this.controller,
    required this.pitchRenderer,
    required this.playerRenderer,
    required this.ballRenderer,
  }) : super(repaint: controller);

  @override
  void paint(Canvas canvas, Size size) {
    final state = controller.state;
    final proj = controller.camera.projectionFor(size);

    // 1. Stadium backdrop, grass stripes, and lines
    pitchRenderer.paintTurfAndLines(canvas, size, proj);

    // 2. Active tap indicator on ground
    final tapPos = controller.lastTapWorld;
    if (tapPos != null) {
      playerRenderer.paintMoveTarget(canvas, proj, tapPos);
    }

    // 3. Depth-sorted 2.5D entities (left goal, right goal, 10 players, ball)
    final items = <_IsoRenderItem>[
      _IsoRenderItem(
        0.0 + PitchConstants.halfWidth,
        (c) => pitchRenderer.paintGoal(c, proj, isLeftGoal: true),
      ),
      _IsoRenderItem(
        PitchConstants.length + PitchConstants.halfWidth,
        (c) => pitchRenderer.paintGoal(c, proj, isLeftGoal: false),
      ),
      _IsoRenderItem(
        state.ball.position.x + state.ball.position.y + 0.05,
        (c) => ballRenderer.paintBall(c, proj, state.ball),
      ),
    ];

    for (final p in state.players) {
      final team = p.side == MatchSide.home ? state.homeTeam : state.awayTeam;
      final isSelected = p.player.id == state.selectedHomePlayerId;
      final hasBall = state.ball.ownerPlayerId == p.player.id;
      final depth = p.position.x + p.position.y;
      items.add(
        _IsoRenderItem(
          depth,
          (c) => playerRenderer.paintPlayer(
            c,
            proj,
            p,
            team: team,
            isSelected: isSelected,
            hasBall: hasBall,
          ),
        ),
      );
    }

    items.sort((a, b) => a.depth.compareTo(b.depth));
    for (final item in items) {
      item.draw(canvas);
    }
  }

  @override
  bool shouldRepaint(covariant _MatchCanvasPainter oldDelegate) => true;
}
