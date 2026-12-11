import '../core/math/rng.dart';
import '../core/storage/storage_service.dart';
import '../domain/engines/simulation_engine.dart';
import '../domain/models/competition.dart';
import '../domain/models/match.dart';
import '../domain/models/player.dart';
import '../domain/models/team.dart';
import 'fixture_manager.dart';
import 'league_manager.dart';
import 'training_manager.dart';
import 'transfer_manager.dart';

class ManagerProfile {
  final String firstName;
  final String lastName;
  final String region;
  final String nationality;
  final int preferredNumber;

  const ManagerProfile({
    this.firstName = 'Teknik',
    this.lastName = 'Direktör',
    this.region = 'Avrupa',
    this.nationality = 'Türkiye',
    this.preferredNumber = 10,
  });

  String get fullName => '$firstName $lastName';

  factory ManagerProfile.fromJson(Map<String, dynamic> json) {
    return ManagerProfile(
      firstName: (json['firstName'] as String?) ?? 'Teknik',
      lastName: (json['lastName'] as String?) ?? 'Direktör',
      region: (json['region'] as String?) ?? 'Avrupa',
      nationality: (json['nationality'] as String?) ?? 'Türkiye',
      preferredNumber: (json['preferredNumber'] as num?)?.toInt() ?? 10,
    );
  }

  Map<String, dynamic> toJson() => {
        'firstName': firstName,
        'lastName': lastName,
        'region': region,
        'nationality': nationality,
        'preferredNumber': preferredNumber,
      };
}

class NewsItem {
  final String id;
  final String author;
  final String handle;
  final String headline;
  final String tag;
  final int week;
  final int season;

  const NewsItem({
    required this.id,
    this.author = 'Gol Dakikası',
    this.handle = '@goldakikasi',
    required this.headline,
    this.tag = 'HABER',
    required this.week,
    required this.season,
  });

  factory NewsItem.fromJson(Map<String, dynamic> json) {
    return NewsItem(
      id: json['id'] as String,
      author: (json['author'] as String?) ?? 'Gol Dakikası',
      handle: (json['handle'] as String?) ?? '@goldakikasi',
      headline: json['headline'] as String,
      tag: (json['tag'] as String?) ?? 'HABER',
      week: (json['week'] as num).toInt(),
      season: (json['season'] as num?)?.toInt() ?? 1,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'author': author,
        'handle': handle,
        'headline': headline,
        'tag': tag,
        'week': week,
        'season': season,
      };
}

class IncomingOffer {
  final String id;
  final String buyerClubId;
  final String buyerClubName;
  final String playerId;
  final String playerName;
  final double offerMillions;

  const IncomingOffer({
    required this.id,
    required this.buyerClubId,
    required this.buyerClubName,
    required this.playerId,
    required this.playerName,
    required this.offerMillions,
  });

  factory IncomingOffer.fromJson(Map<String, dynamic> json) {
    return IncomingOffer(
      id: json['id'] as String,
      buyerClubId: json['buyerClubId'] as String,
      buyerClubName: json['buyerClubName'] as String,
      playerId: json['playerId'] as String,
      playerName: json['playerName'] as String,
      offerMillions: (json['offerMillions'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'buyerClubId': buyerClubId,
        'buyerClubName': buyerClubName,
        'playerId': playerId,
        'playerName': playerName,
        'offerMillions': offerMillions,
      };
}

/// Complete serializable career state (Section 8 & 9.3).
class CareerState {
  static const String saveSlotKey = 'career_slot1';

  final int version;
  final int seed;
  int season;
  int currentWeek;
  String userClubId;
  ManagerProfile manager;
  List<Team> teams;
  Map<String, PlayerStatus> playerStatuses;
  List<Fixture> fixtures;
  List<MatchResult> playedResults;
  List<NewsItem> newsFeed;
  List<IncomingOffer> incomingOffers;
  List<String> history;
  TrainingFocus trainingFocus;
  int skillPointsAvailable;

  CareerState({
    this.version = 1,
    required this.seed,
    this.season = 1,
    this.currentWeek = 1,
    required this.userClubId,
    ManagerProfile? manager,
    required this.teams,
    required this.playerStatuses,
    required this.fixtures,
    List<MatchResult>? playedResults,
    List<NewsItem>? newsFeed,
    List<IncomingOffer>? incomingOffers,
    List<String>? history,
    this.trainingFocus = TrainingFocus.technical,
    this.skillPointsAvailable = 3,
  })  : manager = manager ?? const ManagerProfile(),
        playedResults = playedResults ?? <MatchResult>[],
        newsFeed = newsFeed ?? <NewsItem>[],
        incomingOffers = incomingOffers ?? <IncomingOffer>[],
        history = history ?? <String>[];

  Team get userClub => teams.firstWhere((t) => t.id == userClubId);

  bool get isTransferWindowOpen =>
      currentWeek <= 2 || (currentWeek >= 9 && currentWeek <= 11);

  Map<String, dynamic> toJson() {
    return {
      'version': version,
      'seed': seed,
      'season': season,
      'currentWeek': currentWeek,
      'userClubId': userClubId,
      'manager': manager.toJson(),
      'trainingFocus': trainingFocus.name,
      'skillPointsAvailable': skillPointsAvailable,
      'teams': teams.map((t) {
        final m = t.toJson();
        m['squad'] = t.squad.map((p) => p.toJson()).toList();
        return m;
      }).toList(),
      'playerStatuses':
          playerStatuses.map((k, v) => MapEntry(k, v.toJson())),
      'fixtures': fixtures
          .map(
            (f) => {
              'id': f.id,
              'matchweek': f.matchweek,
              'homeTeamId': f.homeTeamId,
              'awayTeamId': f.awayTeamId,
              if (f.homeScore != null) 'homeScore': f.homeScore,
              if (f.awayScore != null) 'awayScore': f.awayScore,
            },
          )
          .toList(),
      'newsFeed': newsFeed.map((n) => n.toJson()).toList(),
      'incomingOffers': incomingOffers.map((o) => o.toJson()).toList(),
      'history': history,
    };
  }

  factory CareerState.fromJson(Map<String, dynamic> json) {
    final rawTeams = json['teams'] as List<dynamic>;
    final teams = rawTeams.map((raw) {
      final map = raw as Map<String, dynamic>;
      final squadRaw = (map['squad'] as List<dynamic>?) ?? const [];
      final squad = squadRaw
          .map((p) => Player.fromJson(p as Map<String, dynamic>))
          .toList();
      return Team.fromJson(map, players: squad);
    }).toList();

    final rawStatuses = (json['playerStatuses'] as Map<String, dynamic>?) ?? const {};
    final statuses = rawStatuses.map(
      (k, v) => MapEntry(k, PlayerStatus.fromJson(v as Map<String, dynamic>)),
    );

    final rawFixtures = json['fixtures'] as List<dynamic>;
    final fixtures = rawFixtures.map((raw) {
      final f = raw as Map<String, dynamic>;
      return Fixture(
        id: f['id'] as String,
        matchweek: (f['matchweek'] as num).toInt(),
        homeTeamId: f['homeTeamId'] as String,
        awayTeamId: f['awayTeamId'] as String,
        homeScore: (f['homeScore'] as num?)?.toInt(),
        awayScore: (f['awayScore'] as num?)?.toInt(),
      );
    }).toList();

    final focusName = (json['trainingFocus'] as String?) ?? 'technical';
    final focus = TrainingFocus.values.firstWhere(
      (e) => e.name == focusName,
      orElse: () => TrainingFocus.technical,
    );

    return CareerState(
      version: (json['version'] as num?)?.toInt() ?? 1,
      seed: (json['seed'] as num).toInt(),
      season: (json['season'] as num?)?.toInt() ?? 1,
      currentWeek: (json['currentWeek'] as num?)?.toInt() ?? 1,
      userClubId: json['userClubId'] as String,
      manager: json['manager'] != null
          ? ManagerProfile.fromJson(json['manager'] as Map<String, dynamic>)
          : const ManagerProfile(),
      teams: teams,
      playerStatuses: statuses,
      fixtures: fixtures,
      newsFeed: ((json['newsFeed'] as List<dynamic>?) ?? const [])
          .map((e) => NewsItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      incomingOffers: ((json['incomingOffers'] as List<dynamic>?) ?? const [])
          .map((e) => IncomingOffer.fromJson(e as Map<String, dynamic>))
          .toList(),
      history: ((json['history'] as List<dynamic>?) ?? const [])
          .map((e) => e as String)
          .toList(),
      trainingFocus: focus,
      skillPointsAvailable: (json['skillPointsAvailable'] as num?)?.toInt() ?? 2,
    );
  }
}

/// Manages weekly career loop, persistent saving, "@goldakikasi" news feed,
/// transfer negotiations, attribute boosts, and season transitions.
class CareerManager {
  final SimulationEngine _simulator;
  final FixtureManager _fixtureManager;
  final LeagueManager _leagueManager;
  final TrainingManager _trainingManager;
  final TransferManager _transferManager;

  CareerManager({
    SimulationEngine? simulator,
    FixtureManager? fixtureManager,
    LeagueManager? leagueManager,
    TrainingManager? trainingManager,
    TransferManager? transferManager,
  })  : _simulator = simulator ?? SimulationEngine(),
        _fixtureManager = fixtureManager ?? FixtureManager(),
        _leagueManager = leagueManager ?? LeagueManager(),
        _trainingManager = trainingManager ?? TrainingManager(),
        _transferManager = transferManager ?? TransferManager();

  CareerState startNewCareer({
    required List<Team> teams,
    required String userClubId,
    ManagerProfile manager = const ManagerProfile(),
    int seed = 2026,
  }) {
    final fixtures = createSeasonFixtures(teams);
    final statuses = <String, PlayerStatus>{};
    for (final team in teams) {
      for (final p in team.squad) {
        statuses[p.id] = PlayerStatus();
      }
    }

    final clubName = teams.firstWhere((t) => t.id == userClubId).name;
    final state = CareerState(
      seed: seed,
      userClubId: userClubId,
      manager: manager,
      teams: List<Team>.from(teams),
      playerStatuses: statuses,
      fixtures: fixtures,
      newsFeed: [
        NewsItem(
          id: 'init_1',
          headline:
              'RESMİ: $clubName yeni dönemde teknik patron ${manager.fullName} ile anlaştı!',
          tag: 'SON DAKİKA',
          week: 1,
          season: 1,
        ),
        const NewsItem(
          id: 'init_2',
          headline:
              'Transfer dönemi açık! Kulüpler ilk 5 kadrosunu güçlendirmek için teklif hazırlıyor.',
          tag: 'TRANSFER',
          week: 1,
          season: 1,
        ),
      ],
    );
    _refreshIncomingOffers(state);
    return state;
  }

  Future<void> saveCareer(StorageService storage, CareerState career) async {
    await storage.saveJson(CareerState.saveSlotKey, career.toJson());
  }

  Future<CareerState?> loadCareer(StorageService storage) async {
    final raw = await storage.loadJson(CareerState.saveSlotKey);
    if (raw == null) return null;
    try {
      return CareerState.fromJson(raw);
    } catch (_) {
      return null;
    }
  }

  List<Fixture> createSeasonFixtures(List<Team> teams) {
    return _fixtureManager.generateDoubleRoundRobin(
      teams.map((t) => t.id).toList(),
    );
  }

  Fixture? nextUserFixture(CareerState career) {
    for (final f in career.fixtures) {
      if (f.matchweek == career.currentWeek &&
          (f.homeTeamId == career.userClubId || f.awayTeamId == career.userClubId)) {
        return f;
      }
    }
    return null;
  }

  /// Advances one matchweek given the user's match result (played or simulated).
  void advanceWeek(CareerState career, {MatchResult? userMatchResult}) {
    final weekFixtures = career.fixtures
        .where((f) => f.matchweek == career.currentWeek)
        .toList();

    for (final f in weekFixtures) {
      final home = career.teams.firstWhere((t) => t.id == f.homeTeamId);
      final away = career.teams.firstWhere((t) => t.id == f.awayTeamId);
      final isUserMatch =
          f.homeTeamId == career.userClubId || f.awayTeamId == career.userClubId;

      final result = (isUserMatch && userMatchResult != null)
          ? userMatchResult
          : _simulator.simulateMatch(
              homeTeam: home,
              awayTeam: away,
              seed: Rng.deriveMatchSeed(
                career.seed,
                career.season,
                career.currentWeek,
                home.id,
                away.id,
              ),
            );

      career.playedResults.add(result);
      final idx = career.fixtures.indexWhere((x) => x.id == f.id);
      if (idx >= 0) {
        career.fixtures[idx] = Fixture(
          id: f.id,
          matchweek: f.matchweek,
          homeTeamId: f.homeTeamId,
          awayTeamId: f.awayTeamId,
          homeScore: result.homeScore,
          awayScore: result.awayScore,
        );
      }

      _updatePostMatchTeamState(career, home, result.homeScore, result.awayScore);
      _updatePostMatchTeamState(career, away, result.awayScore, result.homeScore);

      if (isUserMatch) {
        _pushMatchNews(career, result);
      }
    }

    // Weekly training progression + earn 1 manager skill boost point
    final userIdx = career.teams.indexWhere((t) => t.id == career.userClubId);
    if (userIdx >= 0) {
      final userClub = career.teams[userIdx];
      final updatedSquad = userClub.squad.map((p) {
        final st = career.playerStatuses[p.id] ??= PlayerStatus();
        return _trainingManager.applyWeeklyTraining(p, st, career.trainingFocus);
      }).toList();
      career.teams[userIdx] = userClub.copyWith(squad: updatedSquad);
    }

    career.skillPointsAvailable = (career.skillPointsAvailable + 1).clamp(0, 15);
    career.currentWeek += 1;
    _refreshIncomingOffers(career);
  }

  /// Directly boosts a chosen attribute on a user player (Panel 3 '+' / 'OTOMATİK DAĞIT').
  bool boostPlayerAttribute(
    CareerState career, {
    required String playerId,
    required String attributeKey,
  }) {
    if (career.skillPointsAvailable <= 0) return false;
    final clubIdx = career.teams.indexWhere((t) => t.id == career.userClubId);
    if (clubIdx < 0) return false;

    final club = career.teams[clubIdx];
    final pIdx = club.squad.indexWhere((p) => p.id == playerId);
    if (pIdx < 0) return false;

    final p = club.squad[pIdx];
    final updated = switch (attributeKey) {
      'speed' => p.copyWith(speed: (p.speed + 1).clamp(60, 99)),
      'shooting' => p.copyWith(shooting: (p.shooting + 1).clamp(60, 99)),
      'passing' => p.copyWith(passing: (p.passing + 1).clamp(60, 99)),
      'dribbling' => p.copyWith(dribbling: (p.dribbling + 1).clamp(60, 99)),
      'defending' => p.copyWith(defending: (p.defending + 1).clamp(60, 99)),
      'physical' => p.copyWith(physical: (p.physical + 1).clamp(60, 99)),
      _ => p,
    };

    final newOvr = Player.computeOverall(
      pos: updated.pos,
      speed: updated.speed,
      shooting: updated.shooting,
      passing: updated.passing,
      dribbling: updated.dribbling,
      defending: updated.defending,
      physical: updated.physical,
      stamina: updated.stamina,
      gk: updated.gk,
    ).clamp(60, updated.potential);

    final nextSquad = List<Player>.from(club.squad);
    nextSquad[pIdx] = updated.copyWith(overall: newOvr);
    career.teams[clubIdx] = club.copyWith(squad: nextSquad);
    career.skillPointsAvailable -= 1;
    return true;
  }

  void autoDistributePoints(CareerState career, String playerId) {
    final club = career.userClub;
    final p = club.squad.firstWhere((e) => e.id == playerId);
    final keys = switch (p.pos) {
      Position.fwd => ['shooting', 'dribbling', 'speed'],
      Position.mid => ['passing', 'dribbling', 'shooting'],
      Position.def => ['defending', 'physical', 'speed'],
      Position.gk => ['defending', 'physical', 'passing'],
    };
    var idx = 0;
    while (career.skillPointsAvailable > 0) {
      boostPlayerAttribute(
        career,
        playerId: playerId,
        attributeKey: keys[idx % keys.length],
      );
      idx++;
    }
  }

  TransferOfferOutcome attemptBuyPlayer(
    CareerState career, {
    required Team seller,
    required Player target,
    required double offerMillions,
    required int round,
  }) {
    final buyerIdx = career.teams.indexWhere((t) => t.id == career.userClubId);
    final sellerIdx = career.teams.indexWhere((t) => t.id == seller.id);
    if (buyerIdx < 0 || sellerIdx < 0) {
      return const TransferOfferOutcome(accepted: false, message: 'Kulüp bulunamadı.');
    }

    final buyer = career.teams[buyerIdx];
    final costInt = offerMillions.round();
    if (buyer.budgetMillions < costInt) {
      return const TransferOfferOutcome(
        accepted: false,
        message: 'Transfer bütçeniz bu teklif için yetersiz.',
      );
    }

    final outcome = _transferManager.evaluateOffer(
      buyer: buyer,
      seller: seller,
      target: target,
      offerMillions: offerMillions,
      offeredWeeklyWage: _transferManager.estimateWeeklyWage(target),
      negotiationRound: round,
    );

    if (outcome.accepted) {
      final buyerSquad = List<Player>.from(buyer.squad)
        ..add(
          target.copyWith(
            contract: Contract(
              clubId: buyer.id,
              weeklyWage: _transferManager.estimateWeeklyWage(target),
              endSeason: career.season + 3,
            ),
          ),
        );
      final sellerSquad = List<Player>.from(seller.squad)
        ..removeWhere((p) => p.id == target.id);

      career.teams[buyerIdx] = buyer.copyWith(
        squad: buyerSquad,
        budgetMillions: buyer.budgetMillions - costInt,
      );
      career.teams[sellerIdx] = seller.copyWith(
        squad: sellerSquad,
        budgetMillions: seller.budgetMillions + costInt,
      );

      career.newsFeed.insert(
        0,
        NewsItem(
          id: 'tr_${career.season}_${career.currentWeek}_${target.id}',
          headline:
              'RESMİ: ${buyer.name}, ${seller.name} yıldızı ${target.name} için €${offerMillions.toStringAsFixed(1)}M karşılığında el sıkıştı!',
          tag: 'TRANSFER',
          week: career.currentWeek,
          season: career.season,
        ),
      );
    }
    return outcome;
  }

  bool acceptIncomingOffer(CareerState career, IncomingOffer offer) {
    final sellerIdx = career.teams.indexWhere((t) => t.id == career.userClubId);
    final buyerIdx = career.teams.indexWhere((t) => t.id == offer.buyerClubId);
    if (sellerIdx < 0 || buyerIdx < 0) return false;

    final seller = career.teams[sellerIdx];
    if (seller.squad.length <= 8) return false;
    final p = seller.squad.firstWhere((e) => e.id == offer.playerId);
    if (p.isGoalkeeper && seller.squad.where((e) => e.isGoalkeeper).length <= 1) {
      return false;
    }

    final buyer = career.teams[buyerIdx];
    final fee = offer.offerMillions.round();
    final sellerSquad = List<Player>.from(seller.squad)
      ..removeWhere((e) => e.id == p.id);
    final buyerSquad = List<Player>.from(buyer.squad)
      ..add(
        p.copyWith(
          contract: Contract(
            clubId: buyer.id,
            weeklyWage: _transferManager.estimateWeeklyWage(p),
            endSeason: career.season + 3,
          ),
        ),
      );

    career.teams[sellerIdx] = seller.copyWith(
      squad: sellerSquad,
      budgetMillions: seller.budgetMillions + fee,
    );
    career.teams[buyerIdx] = buyer.copyWith(
      squad: buyerSquad,
      budgetMillions: (buyer.budgetMillions - fee).clamp(0, 500),
    );
    career.incomingOffers.removeWhere((o) => o.id == offer.id);
    career.newsFeed.insert(
      0,
      NewsItem(
        id: 'sale_${offer.id}',
        headline:
            '${p.name}, ${seller.name} ekibinden €${offer.offerMillions.toStringAsFixed(1)}M bonservisle ${buyer.name} kulübüne transfer oldu.',
        tag: 'SÖZLEŞME',
        week: career.currentWeek,
        season: career.season,
      ),
    );
    return true;
  }

  /// Finishes the current 18-week season, awards prize money, ages players, and starts next season.
  void startNextSeason(CareerState career) {
    final standings = computeStandingsFromFixtures(career.teams, career.fixtures);
    final champion = standings.first;
    career.history.add(
      'Sezon ${career.season}: Şampiyon ${champion.teamName} (${champion.points} P)',
    );

    final rng = Rng(career.seed + career.season * 97);
    for (var i = 0; i < career.teams.length; i++) {
      final team = career.teams[i];
      final rank = standings.indexWhere((s) => s.teamId == team.id);
      final prize = rank == 0 ? 3 : (rank <= 2 ? 2 : 1);
      final agedSquad = team.squad
          .map((p) => _trainingManager.applyEndOfSeasonProgression(p, rng))
          .toList();
      career.teams[i] = team.copyWith(
        squad: agedSquad,
        budgetMillions: team.budgetMillions + 4 + prize,
        form: 50.0,
        morale: 55.0,
        avgFatigue: 0.0,
      );
    }

    career.season += 1;
    career.currentWeek = 1;
    career.playedResults.clear();
    career.fixtures = createSeasonFixtures(career.teams);
    career.newsFeed.insert(
      0,
      NewsItem(
        id: 'season_${career.season}',
        headline:
            'Sezon ${career.season - 1} şampiyonu ${champion.teamName}! Yeni sezon fikstürü çekildi.',
        tag: 'SEZON',
        week: 1,
        season: career.season,
      ),
    );
    _refreshIncomingOffers(career);
  }

  void _refreshIncomingOffers(CareerState career) {
    career.incomingOffers.clear();
    if (!career.isTransferWindowOpen) return;

    final rng = Rng(
      Rng.deriveMatchSeed(
        career.seed,
        career.season,
        career.currentWeek,
        career.userClubId,
        'offers',
      ),
    );
    final userClub = career.userClub;
    if (userClub.squad.length <= 8) return;

    final sellable = userClub.squad.where((p) => !p.isGoalkeeper).toList();
    if (sellable.isEmpty) return;

    final otherClubs = career.teams.where((t) => t.id != userClub.id).toList();
    for (var i = 0; i < 3 && i < otherClubs.length; i++) {
      final buyer = otherClubs[rng.nextInt(otherClubs.length)];
      final target = sellable[rng.nextInt(sellable.length)];
      final val = _transferManager.estimateValueMillions(target);
      final offerAmount = double.parse((val * rng.range(0.95, 1.25)).toStringAsFixed(1));

      career.incomingOffers.add(
        IncomingOffer(
          id: 'off_${career.season}_${career.currentWeek}_$i',
          buyerClubId: buyer.id,
          buyerClubName: buyer.name,
          playerId: target.id,
          playerName: target.name,
          offerMillions: offerAmount,
        ),
      );
    }
  }

  void _pushMatchNews(CareerState career, MatchResult result) {
    final diff = result.homeScore - result.awayScore;
    final winner = diff > 0
        ? result.homeTeam.name
        : (diff < 0 ? result.awayTeam.name : null);
    final headline = winner != null
        ? '$winner sahadan ${result.homeScore}-${result.awayScore} galip ayrıldı!'
        : '${result.homeTeam.name} ile ${result.awayTeam.name} ${result.homeScore}-${result.awayScore} berabere kaldı.';

    career.newsFeed.insert(
      0,
      NewsItem(
        id: 'm_${career.season}_${career.currentWeek}',
        headline: headline,
        tag: 'MAÇ SONUCU',
        week: career.currentWeek,
        season: career.season,
      ),
    );
    if (career.newsFeed.length > 25) {
      career.newsFeed.removeLast();
    }
  }

  void _updatePostMatchTeamState(
    CareerState career,
    Team team,
    int goalsFor,
    int goalsAgainst,
  ) {
    final idx = career.teams.indexWhere((t) => t.id == team.id);
    if (idx < 0) return;

    final moraleDelta =
        goalsFor > goalsAgainst ? 5.0 : (goalsFor == goalsAgainst ? 0.0 : -5.0);
    final matchRating =
        goalsFor > goalsAgainst ? 7.2 : (goalsFor == goalsAgainst ? 6.2 : 5.4);
    final newForm =
        (0.7 * team.form + 0.3 * (50.0 + 15.0 * (matchRating - 6.0)))
            .clamp(10.0, 95.0);
    final newMorale = (team.morale + moraleDelta).clamp(15.0, 95.0);
    final newFatigue = (team.avgFatigue + 4.0).clamp(0.0, 80.0);

    career.teams[idx] = team.copyWith(
      form: newForm,
      morale: newMorale,
      avgFatigue: newFatigue,
    );
  }

  MatchResult simulateFixture(Team home, Team away, {int? seed}) {
    return _simulator.simulateMatch(homeTeam: home, awayTeam: away, seed: seed);
  }

  List<LeagueTableEntry> computeStandings(
    List<Team> teams,
    List<MatchResult> playedResults,
  ) {
    final base = teams
        .map((t) => LeagueTableEntry(teamId: t.id, teamName: t.name))
        .toList();
    return _leagueManager.computeStandings(
      baseEntries: base,
      results: playedResults,
    );
  }

  List<LeagueTableEntry> computeStandingsFromFixtures(
    List<Team> teams,
    List<Fixture> fixtures,
  ) {
    final base = teams
        .map((t) => LeagueTableEntry(teamId: t.id, teamName: t.name))
        .toList();
    return _leagueManager.computeStandingsFromFixtures(
      baseEntries: base,
      fixtures: fixtures,
    );
  }
}
