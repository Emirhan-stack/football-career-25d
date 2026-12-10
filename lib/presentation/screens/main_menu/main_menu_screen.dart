import 'package:flutter/material.dart';

import '../../../core/math/rng.dart';
import '../../../core/utilities/color_utils.dart';
import '../../../data/repositories/club_repository.dart';
import '../../../domain/engines/simulation_engine.dart';
import '../../../domain/models/match.dart';
import '../../../domain/models/team.dart';
import '../career/career_hub_screen.dart';
import '../match/match_screen.dart';

/// Entry screen allowing immediate 5v5 playable match, match simulation, or full career mode.
class MainMenuScreen extends StatefulWidget {
  final ClubRepository repository;

  const MainMenuScreen({super.key, required this.repository});

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  final SimulationEngine _simulator = SimulationEngine(seed: 2026);
  List<Team> _teams = const [];
  Team? _homeTeam;
  Team? _awayTeam;
  DifficultyLevel _difficulty = DifficultyLevel.normal;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadClubs();
  }

  Future<void> _loadClubs() async {
    try {
      final dataset = await widget.repository.loadDataset();
      if (!mounted) return;
      setState(() {
        _teams = dataset.teams;
        _homeTeam = _teams.isNotEmpty ? _teams[0] : null;
        _awayTeam = _teams.length > 1 ? _teams[1] : _homeTeam;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Takım verileri yüklenemedi: $e';
        _loading = false;
      });
    }
  }

  void _openMatch() {
    final home = _homeTeam;
    final away = _awayTeam;
    if (home == null || away == null) return;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MatchScreen(
          homeTeam: home,
          awayTeam: away,
          difficulty: _difficulty,
          seed: Rng.deriveMatchSeed(2026, 1, 1, home.id, away.id),
        ),
      ),
    );
  }

  void _simulateQuickMatch() {
    final home = _homeTeam;
    final away = _awayTeam;
    if (home == null || away == null) return;

    final result = _simulator.simulateMatch(
      homeTeam: home,
      awayTeam: away,
      seed: DateTime.now().millisecondsSinceEpoch,
    );
    _showSimulationDialog(result);
  }

  void _showSimulationDialog(MatchResult result) {
    final stats = result.statistics;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF132030),
        title: Text(
          '${result.homeTeam.name} ${result.homeScore} - ${result.awayScore} ${result.awayTeam.name}',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Şut: ${stats.homeShots} - ${stats.awayShots}  |  İsabetli: ${stats.homeShotsOnTarget} - ${stats.awayShotsOnTarget}',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                'Topa Sahip Olma: %${stats.homePossessionPercent} - %${stats.awayPossessionPercent}  |  Korner: ${stats.homeCorners} - ${stats.awayCorners}',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const Divider(color: Colors.white24, height: 20),
              if (result.events.isEmpty)
                const Text(
                  'Golsüz beraberlik!',
                  style: TextStyle(color: Colors.white60),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 160),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: result.events.length,
                    itemBuilder: (_, i) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        result.events[i].description,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }

  void _openCareer() {
    final home = _homeTeam;
    if (home == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CareerHubScreen(
          teams: _teams,
          selectedClub: home,
          difficulty: _difficulty,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1724),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 700),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              '⚽ FOOTBALL CAREER 2.5D',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              '60 Hz Belirlenimci 5v5 Motor • 10 Kulüp • 90 Futbolcu',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: _ClubSelectorCard(
                                    label: 'Ev Sahibi',
                                    teams: _teams,
                                    selected: _homeTeam!,
                                    onChanged: (t) => setState(() => _homeTeam = t),
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  child: Text(
                                    'VS',
                                    style: TextStyle(
                                      color: Colors.amberAccent,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: _ClubSelectorCard(
                                    label: 'Deplasman',
                                    teams: _teams,
                                    selected: _awayTeam!,
                                    onChanged: (t) => setState(() => _awayTeam = t),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text(
                                  'Zorluk: ',
                                  style: TextStyle(color: Colors.white70, fontSize: 13),
                                ),
                                const SizedBox(width: 8),
                                SegmentedButton<DifficultyLevel>(
                                  segments: DifficultyLevel.values
                                      .map(
                                        (d) => ButtonSegment(
                                          value: d,
                                          label: Text(d.labelTr, style: const TextStyle(fontSize: 12)),
                                        ),
                                      )
                                      .toList(),
                                  selected: {_difficulty},
                                  onSelectionChanged: (sel) =>
                                      setState(() => _difficulty = sel.first),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            FilledButton.icon(
                              onPressed: _openMatch,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF2E7D32),
                                padding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                              icon: const Icon(Icons.sports_soccer),
                              label: const Text(
                                '5v5 MAÇI OYNA (2.5D)',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _simulateQuickMatch,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: const BorderSide(color: Colors.white30),
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                    ),
                                    icon: const Icon(Icons.fast_forward_rounded),
                                    label: const Text('Maçı Simüle Et'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _openCareer,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: const BorderSide(color: Colors.white30),
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                    ),
                                    icon: const Icon(Icons.emoji_events_outlined),
                                    label: const Text('Kariyer Başlat'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
      ),
    );
  }
}

class _ClubSelectorCard extends StatelessWidget {
  final String label;
  final List<Team> teams;
  final Team selected;
  final ValueChanged<Team> onChanged;

  const _ClubSelectorCard({
    required this.label,
    required this.teams,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final primary = ColorUtils.fromHex(selected.primaryColorHex);
    final strength = selected.computeStrength();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF162436),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: primary.withAlpha(178), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white60, fontSize: 11.5),
          ),
          const SizedBox(height: 6),
          DropdownButton<String>(
            value: selected.id,
            isExpanded: true,
            dropdownColor: const Color(0xFF162436),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
            underline: const SizedBox.shrink(),
            items: teams
                .map(
                  (t) => DropdownMenuItem(
                    value: t.id,
                    child: Text(t.name, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (id) {
              if (id == null) return;
              onChanged(teams.firstWhere((t) => t.id == id));
            },
          ),
          const SizedBox(height: 6),
          Text(
            'GEN ${strength.overall.round()} • HÜC ${strength.attack.round()} • SAV ${strength.defense.round()}',
            style: const TextStyle(color: Colors.white70, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}
