import 'package:flutter/material.dart';

import '../../../career/career_manager.dart';
import '../../../career/training_manager.dart';
import '../../../career/transfer_manager.dart';
import '../../../core/math/iso.dart';
import '../../../core/math/rng.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/models/competition.dart';
import '../../../domain/models/match.dart';
import '../../../domain/models/player.dart';
import '../../../domain/models/team.dart';
import '../../widgets/career_navigation.dart';
import '../../widgets/player_card_widget.dart';
import '../match/match_screen.dart';

/// Gold-Dark 2-column Split-Screen Career Hub:
/// - Merkez: "@goldakikasi" social news feed + Next Match ("Oyna" / "Simüle Et")
/// - Kadro & Kart: Metallic FC Player Card + Attribute '+' / "OTOMATİK DAĞIT" + Tactics
/// - Transfer: Incoming Offers + Contract Table negotiation
/// - Lig & Fikstür: Standings + 18-Week schedule + Season rollover
class CareerHubScreen extends StatefulWidget {
  final List<Team> teams;
  final Team selectedClub;
  final StorageService storage;
  final CareerState? existingCareer;
  final ManagerProfile managerProfile;
  final DifficultyLevel difficulty;
  final CameraPerspectiveMode cameraMode;

  const CareerHubScreen({
    super.key,
    required this.teams,
    required this.selectedClub,
    required this.storage,
    this.existingCareer,
    this.managerProfile = const ManagerProfile(),
    this.difficulty = DifficultyLevel.normal,
    this.cameraMode = CameraPerspectiveMode.broadcast,
  });

  @override
  State<CareerHubScreen> createState() => _CareerHubScreenState();
}

class _CareerHubScreenState extends State<CareerHubScreen> {
  final CareerManager _careerManager = CareerManager();
  final TransferManager _transferManager = TransferManager();

  late CareerState _career;
  int _tabIndex = 0;
  late String _selectedPlayerId;
  String? _selectedSellerTeamId;
  String? _selectedTargetPlayerId;
  double _offerSliderMillions = 5.0;
  int _negotiationRound = 1;
  String? _transferStatusMsg;

  @override
  void initState() {
    super.initState();
    _career = widget.existingCareer ??
        _careerManager.startNewCareer(
          teams: widget.teams,
          userClubId: widget.selectedClub.id,
          manager: widget.managerProfile,
        );
    _selectedPlayerId = _career.userClub.squad.first.id;
    _initMarketSelection();
    _persist();
  }

  void _initMarketSelection() {
    final otherTeams = _career.teams.where((t) => t.id != _career.userClubId).toList();
    if (otherTeams.isNotEmpty) {
      _selectedSellerTeamId = otherTeams.first.id;
      if (otherTeams.first.squad.isNotEmpty) {
        final target = otherTeams.first.squad.first;
        _selectedTargetPlayerId = target.id;
        _offerSliderMillions = _transferManager.estimateValueMillions(target);
      }
    }
  }

  Future<void> _persist() async {
    await _careerManager.saveCareer(widget.storage, _career);
  }

  Future<void> _playCurrentMatch() async {
    final f = _careerManager.nextUserFixture(_career);
    if (f == null) return;

    final home = _career.teams.firstWhere((t) => t.id == f.homeTeamId);
    final away = _career.teams.firstWhere((t) => t.id == f.awayTeamId);

    final result = await Navigator.of(context).push<MatchResult>(
      MaterialPageRoute<MatchResult>(
        builder: (_) => MatchScreen(
          homeTeam: home,
          awayTeam: away,
          difficulty: widget.difficulty,
          initialCameraMode: widget.cameraMode,
          seed: Rng.deriveMatchSeed(
            _career.seed,
            _career.season,
            _career.currentWeek,
            home.id,
            away.id,
          ),
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _careerManager.advanceWeek(_career, userMatchResult: result);
      });
      await _persist();
    }
  }

  Future<void> _simulateCurrentWeek() async {
    setState(() {
      _careerManager.advanceWeek(_career);
    });
    await _persist();
  }

  Future<void> _startNextSeason() async {
    setState(() {
      _careerManager.startNextSeason(_career);
    });
    await _persist();
  }

  @override
  Widget build(BuildContext context) {
    final userClub = _career.userClub;
    final table = _careerManager.computeStandingsFromFixtures(
      _career.teams,
      _career.fixtures,
    );

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        toolbarHeight: 44,
        title: Row(
          children: [
            Text(
              '${userClub.name} • Sezon ${_career.season} Hafta ${_career.currentWeek.clamp(1, 18)}/18',
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: AppTheme.gold.withAlpha(35),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.gold.withAlpha(140)),
              ),
              child: Text(
                'Bütçe: €${userClub.budgetMillions}M  •  Puan: ${_career.skillPointsAvailable} GP',
                style: const TextStyle(
                  color: AppTheme.goldBright,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
      body: switch (_tabIndex) {
        0 => _buildCenterTab(userClub, table),
        1 => _buildSquadTab(userClub),
        2 => _buildTransferTab(userClub),
        _ => _buildLeagueTab(userClub, table),
      },
      bottomNavigationBar: CareerNavigation(
        currentIndex: _tabIndex,
        onSelect: (idx) => setState(() => _tabIndex = idx),
      ),
    );
  }

  // TAB 0: "@goldakikasi" social news feed (left) + Next Match & Season Card (right)
  Widget _buildCenterTab(Team userClub, List<LeagueTableEntry> table) {
    final nextFixture = _careerManager.nextUserFixture(_career);
    final teamNames = {for (final t in _career.teams) t.id: t.name};

    return Row(
      children: [
        Expanded(
          flex: 5,
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 8, 6, 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.bolt_rounded, color: AppTheme.goldBright, size: 16),
                    SizedBox(width: 6),
                    Text(
                      'GOL DAKİKASI AKIŞI',
                      style: TextStyle(
                        color: AppTheme.goldBright,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.separated(
                    itemCount: _career.newsFeed.length,
                    separatorBuilder: (_, __) => const Divider(color: Colors.white10, height: 10),
                    itemBuilder: (_, i) {
                      final item = _career.newsFeed[i];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                '${item.author} ${item.handle}',
                                style: const TextStyle(
                                  color: AppTheme.cyanAccent,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'H${item.week}',
                                style: const TextStyle(color: AppTheme.textMuted, fontSize: 10),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.headline,
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          flex: 5,
          child: Container(
            margin: const EdgeInsets.fromLTRB(6, 8, 12, 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.gold.withAlpha(130)),
            ),
            child: nextFixture == null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.emoji_events, color: AppTheme.goldBright, size: 40),
                      const SizedBox(height: 8),
                      Text(
                        'SEZON ${_career.season} TAMAMLANDI!\nŞampiyon: ${table.first.teamName}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.neonLime,
                          foregroundColor: Colors.black,
                        ),
                        onPressed: _startNextSeason,
                        icon: const Icon(Icons.skip_next_rounded),
                        label: const Text(
                          'Yeni Sezona Geç',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SIRADAKİ MAÇ • ${nextFixture.matchweek}. HAFTA',
                            style: const TextStyle(
                              color: AppTheme.goldBright,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${teamNames[nextFixture.homeTeamId]}  vs  ${teamNames[nextFixture.awayTeamId]}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Menajer: ${_career.manager.fullName} • Taktik: ${userClub.tactic.labelTr}',
                            style: const TextStyle(color: AppTheme.textMuted, fontSize: 11.5),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Form: ${userClub.form.round()} • Moral: ${userClub.morale.round()} • Yorgunluk: ${userClub.avgFatigue.round()}',
                            style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _playCurrentMatch,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.neonLime,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(vertical: 13),
                              ),
                              icon: const Icon(Icons.sports_soccer),
                              label: const Text(
                                '5v5 OYNA',
                                style: TextStyle(fontWeight: FontWeight.w900),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _simulateCurrentWeek,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.goldBright,
                                side: const BorderSide(color: AppTheme.gold),
                                padding: const EdgeInsets.symmetric(vertical: 13),
                              ),
                              icon: const Icon(Icons.fast_forward_rounded),
                              label: const Text('SİMÜLE ET'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  // TAB 1: Metallic FC Player Card (left) + Squad & Attribute Upgrade / Tactics (right)
  Widget _buildSquadTab(Team userClub) {
    final selected = userClub.squad.firstWhere(
      (p) => p.id == _selectedPlayerId,
      orElse: () => userClub.squad.first,
    );
    final isStarter = userClub.startingFive.any((s) => s.id == selected.id);

    return Row(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: SingleChildScrollView(
            child: Column(
              children: [
                PlayerCardWidget(
                  player: selected,
                  club: userClub,
                  isStarter: isStarter,
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: 215,
                  child: FilledButton.icon(
                    onPressed: _career.skillPointsAvailable > 0
                        ? () async {
                            setState(() {
                              _careerManager.autoDistributePoints(_career, selected.id);
                            });
                            await _persist();
                          }
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.neonLime,
                      foregroundColor: Colors.black,
                    ),
                    icon: const Icon(Icons.auto_awesome, size: 16),
                    label: Text(
                      'OTOMATİK DAĞIT (${_career.skillPointsAvailable})',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final t in TacticStyle.values)
                    ChoiceChip(
                      label: Text(t.labelTr, style: const TextStyle(fontSize: 11)),
                      selected: userClub.tactic == t,
                      onSelected: (_) async {
                        final idx = _career.teams.indexWhere((e) => e.id == userClub.id);
                        if (idx >= 0) {
                          setState(() {
                            _career.teams[idx] = userClub.copyWith(tactic: t);
                          });
                          await _persist();
                        }
                      },
                    ),
                  for (final f in TrainingFocus.values)
                    ChoiceChip(
                      label: Text('Antrenman: ${f.labelTr}', style: const TextStyle(fontSize: 11)),
                      selected: _career.trainingFocus == f,
                      onSelected: (_) async {
                        setState(() => _career.trainingFocus = f);
                        await _persist();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _boostChip(selected, 'HIZ', 'speed', selected.speed),
                  _boostChip(selected, 'ŞUT', 'shooting', selected.shooting),
                  _boostChip(selected, 'PAS', 'passing', selected.passing),
                  _boostChip(selected, 'DRİ', 'dribbling', selected.dribbling),
                  _boostChip(selected, 'SAV', 'defending', selected.defending),
                  _boostChip(selected, 'FİZ', 'physical', selected.physical),
                ],
              ),
              const Divider(color: Colors.white12, height: 16),
              for (final p in userClub.squad)
                ListTile(
                  dense: true,
                  selected: p.id == selected.id,
                  selectedTileColor: AppTheme.gold.withAlpha(35),
                  onTap: () => setState(() => _selectedPlayerId = p.id),
                  leading: CircleAvatar(
                    radius: 14,
                    backgroundColor: AppTheme.surfaceElevated,
                    child: Text(p.position, style: const TextStyle(fontSize: 10)),
                  ),
                  title: Text('#${p.jerseyNumber} ${p.name}', style: const TextStyle(fontSize: 13)),
                  subtitle: Text('Yaş ${p.age} • Pot ${p.potential}', style: const TextStyle(fontSize: 11)),
                  trailing: Text(
                    '${p.overall}${userClub.startingFive.any((s) => s.id == p.id) ? " ★" : ""}',
                    style: const TextStyle(
                      color: AppTheme.goldBright,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _boostChip(Player player, String label, String key, int value) {
    return ActionChip(
      backgroundColor: AppTheme.surfaceElevated,
      side: const BorderSide(color: Colors.white24),
      label: Text('$label $value  +', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
      onPressed: _career.skillPointsAvailable > 0
          ? () async {
              setState(() {
                _careerManager.boostPlayerAttribute(
                  _career,
                  playerId: player.id,
                  attributeKey: key,
                );
              });
              await _persist();
            }
          : null,
    );
  }

  // TAB 2: Incoming Offers (left) + Contract & Market Table (right)
  Widget _buildTransferTab(Team userClub) {
    final sellers = _career.teams.where((t) => t.id != userClub.id).toList();
    final seller = sellers.firstWhere(
      (t) => t.id == _selectedSellerTeamId,
      orElse: () => sellers.first,
    );
    final target = seller.squad.firstWhere(
      (p) => p.id == _selectedTargetPlayerId,
      orElse: () => seller.squad.first,
    );

    return Row(
      children: [
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 8, 6, 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GELEN TEKLİFLER (${_career.incomingOffers.length})',
                  style: const TextStyle(
                    color: AppTheme.goldBright,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: _career.incomingOffers.isEmpty
                      ? Center(
                          child: Text(
                            _career.isTransferWindowOpen
                                ? 'Şu an aktif teklif yok.'
                                : 'Transfer dönemi kapalı (Hafta 1-2 ve 9-11 açık).',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                          ),
                        )
                      : ListView.builder(
                          itemCount: _career.incomingOffers.length,
                          itemBuilder: (_, i) {
                            final off = _career.incomingOffers[i];
                            return Card(
                              child: ListTile(
                                dense: true,
                                title: Text('${off.buyerClubName} → ${off.playerName}'),
                                subtitle: Text('Teklif: €${off.offerMillions.toStringAsFixed(1)}M'),
                                trailing: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppTheme.neonLime,
                                    foregroundColor: Colors.black,
                                  ),
                                  onPressed: () async {
                                    final ok = _careerManager.acceptIncomingOffer(_career, off);
                                    setState(() {
                                      _transferStatusMsg = ok
                                          ? '${off.playerName} satıldı!'
                                          : 'Satış kadro limiti nedeniyle yapılamadı.';
                                    });
                                    await _persist();
                                  },
                                  child: const Text('Sat', style: TextStyle(fontWeight: FontWeight.w800)),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(6, 8, 12, 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.gold.withAlpha(130)),
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'SÖZLEŞME MASASI (OYUNCU AL)',
                    style: TextStyle(
                      color: AppTheme.goldBright,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButton<String>(
                          value: seller.id,
                          isExpanded: true,
                          isDense: true,
                          dropdownColor: AppTheme.surface,
                          items: sellers
                              .map((t) => DropdownMenuItem(value: t.id, child: Text(t.name)))
                              .toList(),
                          onChanged: (id) {
                            if (id == null) return;
                            final nextSeller = sellers.firstWhere((t) => t.id == id);
                            final nextP = nextSeller.squad.first;
                            setState(() {
                              _selectedSellerTeamId = id;
                              _selectedTargetPlayerId = nextP.id;
                              _negotiationRound = 1;
                              _offerSliderMillions =
                                  _transferManager.estimateValueMillions(nextP).clamp(1.0, 60.0);
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButton<String>(
                          value: target.id,
                          isExpanded: true,
                          isDense: true,
                          dropdownColor: AppTheme.surface,
                          items: seller.squad
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p.id,
                                  child: Text('${p.name} (${p.overall})'),
                                ),
                              )
                              .toList(),
                          onChanged: (id) {
                            if (id == null) return;
                            final nextP = seller.squad.firstWhere((p) => p.id == id);
                            setState(() {
                              _selectedTargetPlayerId = id;
                              _negotiationRound = 1;
                              _offerSliderMillions =
                                  _transferManager.estimateValueMillions(nextP).clamp(1.0, 60.0);
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Piyasa Değeri: €${_transferManager.estimateValueMillions(target).toStringAsFixed(1)}M  •  Teklifin: €${_offerSliderMillions.toStringAsFixed(1)}M',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  Slider(
                    value: _offerSliderMillions.clamp(1.0, 60.0),
                    min: 1.0,
                    max: 60.0,
                    activeColor: AppTheme.goldBright,
                    onChanged: (v) => setState(() => _offerSliderMillions = v),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.gold,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () async {
                      final out = _careerManager.attemptBuyPlayer(
                        _career,
                        seller: seller,
                        target: target,
                        offerMillions: _offerSliderMillions,
                        round: _negotiationRound,
                      );
                      setState(() {
                        _transferStatusMsg = out.message;
                        if (!out.accepted && out.counterPriceMillions != null) {
                          _negotiationRound += 1;
                          _offerSliderMillions = out.counterPriceMillions!.toDouble().clamp(1.0, 60.0);
                        } else {
                          _negotiationRound = 1;
                        }
                      });
                      await _persist();
                    },
                    child: const Text(
                      'Teklif Gönder',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                  if (_transferStatusMsg != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _transferStatusMsg!,
                      style: const TextStyle(color: AppTheme.neonLime, fontSize: 11.5),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // TAB 3: League Standings (left) + 18-Week Fixtures (right)
  Widget _buildLeagueTab(Team userClub, List<LeagueTableEntry> table) {
    final teamNames = {for (final t in _career.teams) t.id: t.name};

    return Row(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
            itemCount: table.length,
            itemBuilder: (_, i) {
              final row = table[i];
              final isMine = row.teamId == userClub.id;
              return ListTile(
                dense: true,
                tileColor: isMine ? AppTheme.gold.withAlpha(35) : null,
                leading: Text(
                  '${i + 1}.',
                  style: TextStyle(
                    color: i == 0 ? AppTheme.goldBright : Colors.white70,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                title: Text(row.teamName, style: const TextStyle(fontSize: 13)),
                trailing: Text(
                  'O:${row.played}  AV:${row.goalDifference}  P:${row.points}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
              );
            },
          ),
        ),
        const VerticalDivider(color: Colors.white12, width: 1),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
            itemCount: _career.fixtures.length,
            itemBuilder: (_, i) {
              final f = _career.fixtures[i];
              final score = f.isPlayed ? '  (${f.homeScore}-${f.awayScore})' : '';
              return ListTile(
                dense: true,
                leading: Text('H${f.matchweek}', style: const TextStyle(color: AppTheme.textMuted)),
                title: Text(
                  '${teamNames[f.homeTeamId] ?? f.homeTeamId} vs ${teamNames[f.awayTeamId] ?? f.awayTeamId}$score',
                  style: const TextStyle(fontSize: 12.5),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
