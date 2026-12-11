import 'package:flutter/material.dart';

import '../../../career/career_manager.dart';
import '../../../core/math/iso.dart';
import '../../../core/math/rng.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/color_utils.dart';
import '../../../data/repositories/club_repository.dart';
import '../../../domain/engines/simulation_engine.dart';
import '../../../domain/models/match.dart';
import '../../../domain/models/team.dart';
import '../career/career_hub_screen.dart';
import '../match/match_screen.dart';

/// Non-scrolling Dark-Gold landscape entry menu designed to fit every screen cleanly.
class MainMenuScreen extends StatefulWidget {
  final ClubRepository repository;
  final StorageService storage;

  const MainMenuScreen({
    super.key,
    required this.repository,
    required this.storage,
  });

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  final SimulationEngine _simulator = SimulationEngine(seed: 2026);
  final CareerManager _careerManager = CareerManager();

  List<Team> _teams = const [];
  Team? _homeTeam;
  Team? _awayTeam;
  CareerState? _savedCareer;
  DifficultyLevel _difficulty = DifficultyLevel.normal;
  CameraPerspectiveMode _cameraMode = CameraPerspectiveMode.broadcast;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    try {
      final dataset = await widget.repository.loadDataset();
      final saved = await _careerManager.loadCareer(widget.storage);
      if (!mounted) return;
      setState(() {
        _teams = dataset.teams;
        _homeTeam = _teams.isNotEmpty ? _teams[0] : null;
        _awayTeam = _teams.length > 1 ? _teams[1] : _homeTeam;
        _savedCareer = saved;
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

  Future<void> _refreshSavedCareer() async {
    final saved = await _careerManager.loadCareer(widget.storage);
    if (!mounted) return;
    setState(() => _savedCareer = saved);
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
          initialCameraMode: _cameraMode,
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
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.gold),
        ),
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
              const Divider(color: Colors.white24, height: 16),
              if (result.events.isEmpty)
                const Text('Golsüz beraberlik!', style: TextStyle(color: Colors.white60))
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 140),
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

  Future<void> _continueSavedCareer() async {
    final saved = _savedCareer;
    if (saved == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CareerHubScreen(
          teams: _teams,
          selectedClub: saved.userClub,
          storage: widget.storage,
          existingCareer: saved,
          difficulty: _difficulty,
          cameraMode: _cameraMode,
        ),
      ),
    );
    await _refreshSavedCareer();
  }

  Future<void> _openCreateCareerDialog() async {
    final home = _homeTeam;
    if (home == null) return;

    final firstCtrl = TextEditingController(text: 'Arda');
    final lastCtrl = TextEditingController(text: 'Kaya');
    var selectedRegion = 'Avrupa';
    var selectedCountry = 'Türkiye';

    final profile = await showDialog<ManagerProfile>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: AppTheme.gold, width: 1.4),
          ),
          title: const Text(
            'KARAKTERİNİ OLUŞTUR',
            style: TextStyle(
              color: AppTheme.goldBright,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
          content: SizedBox(
            width: 390,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: firstCtrl,
                        decoration: const InputDecoration(
                          labelText: 'İsim',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: lastCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Soyisim',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: selectedRegion,
                        decoration: const InputDecoration(
                          labelText: 'Bölge',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const ['Avrupa', 'Güney Amerika', 'Asya']
                            .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setDialogState(() => selectedRegion = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: selectedCountry,
                        decoration: const InputDecoration(
                          labelText: 'Ülke',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const ['Türkiye', 'İspanya', 'İngiltere', 'İtalya', 'Almanya']
                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setDialogState(() => selectedCountry = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Seçili Kulüp: ${home.name}',
                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('İptal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.neonLime,
                foregroundColor: Colors.black,
              ),
              onPressed: () {
                Navigator.of(ctx).pop(
                  ManagerProfile(
                    firstName: firstCtrl.text.trim().isEmpty
                        ? 'Teknik'
                        : firstCtrl.text.trim(),
                    lastName: lastCtrl.text.trim().isEmpty
                        ? 'Direktör'
                        : lastCtrl.text.trim(),
                    region: selectedRegion,
                    nationality: selectedCountry,
                  ),
                );
              },
              child: const Text(
                'Kariyeri Başlat',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
      ),
    );

    if (profile == null || !mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CareerHubScreen(
          teams: _teams,
          selectedClub: home,
          storage: widget.storage,
          managerProfile: profile,
          difficulty: _difficulty,
          cameraMode: _cameraMode,
        ),
      ),
    );
    await _refreshSavedCareer();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 860),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Header bar
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.sports_soccer, color: AppTheme.goldBright, size: 22),
                                const SizedBox(width: 8),
                                const Text(
                                  'FOOTBALL CAREER 2.5D',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.9,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppTheme.gold.withAlpha(40),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppTheme.gold),
                                  ),
                                  child: const Text(
                                    'TÜRKÇE SPİKER',
                                    style: TextStyle(
                                      color: AppTheme.goldBright,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            // Team selectors
                            Row(
                              children: [
                                Expanded(
                                  child: _ClubSelectorCard(
                                    label: 'Kulübün / Ev Sahibi',
                                    teams: _teams,
                                    selected: _homeTeam!,
                                    onChanged: (t) => setState(() => _homeTeam = t),
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 10),
                                  child: Text(
                                    'VS',
                                    style: TextStyle(
                                      color: AppTheme.goldBright,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: _ClubSelectorCard(
                                    label: 'Rakip / Deplasman',
                                    teams: _teams,
                                    selected: _awayTeam!,
                                    onChanged: (t) => setState(() => _awayTeam = t),
                                  ),
                                ),
                              ],
                            ),

                            // Compact settings row (Difficulty + Camera)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: SegmentedButton<DifficultyLevel>(
                                      showSelectedIcon: false,
                                      style: SegmentedButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      segments: DifficultyLevel.values
                                          .map(
                                            (d) => ButtonSegment(
                                              value: d,
                                              label: Text(d.labelTr, style: const TextStyle(fontSize: 11)),
                                            ),
                                          )
                                          .toList(),
                                      selected: {_difficulty},
                                      onSelectionChanged: (sel) =>
                                          setState(() => _difficulty = sel.first),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: SegmentedButton<CameraPerspectiveMode>(
                                      showSelectedIcon: false,
                                      style: SegmentedButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      segments: CameraPerspectiveMode.values
                                          .map(
                                            (c) => ButtonSegment(
                                              value: c,
                                              label: Text(c.labelTr, style: const TextStyle(fontSize: 11)),
                                            ),
                                          )
                                          .toList(),
                                      selected: {_cameraMode},
                                      onSelectionChanged: (sel) =>
                                          setState(() => _cameraMode = sel.first),
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            // Action buttons row (fits cleanly without scrolling)
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_savedCareer != null) ...[
                                  FilledButton.icon(
                                    onPressed: _continueSavedCareer,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.gold,
                                      foregroundColor: Colors.black,
                                      padding: const EdgeInsets.symmetric(vertical: 9),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    icon: const Icon(Icons.play_circle_fill_rounded, size: 18),
                                    label: Text(
                                      'KARİYERE DEVAM ET (${_savedCareer!.userClub.name} • S${_savedCareer!.season} H${_savedCareer!.currentWeek})',
                                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                ],
                                Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: FilledButton.icon(
                                        onPressed: _openMatch,
                                        style: FilledButton.styleFrom(
                                          backgroundColor: AppTheme.neonLime,
                                          foregroundColor: Colors.black,
                                          padding: const EdgeInsets.symmetric(vertical: 12),
                                        ),
                                        icon: const Icon(Icons.sports_soccer, size: 19),
                                        label: const Text(
                                          '5v5 MAÇI OYNA',
                                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 3,
                                      child: OutlinedButton.icon(
                                        onPressed: _openCreateCareerDialog,
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppTheme.goldBright,
                                          side: const BorderSide(color: AppTheme.gold),
                                          padding: const EdgeInsets.symmetric(vertical: 12),
                                        ),
                                        icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                                        label: const Text(
                                          'Yeni Kariyer',
                                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 2,
                                      child: OutlinedButton.icon(
                                        onPressed: _simulateQuickMatch,
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.white,
                                          side: const BorderSide(color: Colors.white24),
                                          padding: const EdgeInsets.symmetric(vertical: 12),
                                        ),
                                        icon: const Icon(Icons.fast_forward_rounded, size: 18),
                                        label: const Text('Simüle', style: TextStyle(fontSize: 13)),
                                      ),
                                    ),
                                  ],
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: primary.withAlpha(200), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(color: AppTheme.textMuted, fontSize: 10.5)),
          DropdownButton<String>(
            value: selected.id,
            isExpanded: true,
            isDense: true,
            dropdownColor: AppTheme.surface,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w800,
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
          const SizedBox(height: 2),
          Text(
            'GEN ${strength.overall.round()} • HÜC ${strength.attack.round()} • SAV ${strength.defense.round()}',
            style: const TextStyle(color: Colors.white70, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}
