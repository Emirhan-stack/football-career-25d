import '../models/match.dart';

/// Live Turkish broadcast commentary ("Türkçe Spiker") driven by match events
/// and live ball state without requiring large audio narration files up front.
class CommentaryEngine {
  String currentLine = 'Maç başlamak üzere! İki takım da sahadaki yerini aldı.';
  int _lastHandledEventCount = 0;

  void reset(MatchState state) {
    _lastHandledEventCount = state.events.length;
    currentLine =
        '${state.homeTeam.name} - ${state.awayTeam.name} mücadelesi başlıyor!';
  }

  String? updateFromState(MatchState state) {
    if (state.events.length <= _lastHandledEventCount) {
      return null;
    }

    final latest = state.events.last;
    _lastHandledEventCount = state.events.length;
    final teamName = latest.side == MatchSide.home
        ? state.homeTeam.name
        : state.awayTeam.name;

    currentLine = switch (latest.type) {
      MatchEventType.goal =>
        'GOOOOL! ${latest.playerName} ($teamName) topu ağlara gönderdi!',
      MatchEventType.shot =>
        '${latest.playerName} kaleyi yokluyor! Sert bir şut!',
      MatchEventType.save =>
        'İNANILMAZ KURTARIŞ! ${latest.playerName} gole izin vermedi!',
      MatchEventType.tackle =>
        '${latest.playerName} harika bir müdahaleyle topu kaptı.',
      MatchEventType.corner =>
        '$teamName sağ/sol köşe gönderinden korner kullanacak.',
      MatchEventType.kickIn =>
        '${latest.playerName} taç çizgisinden oyunu hızla başlatıyor.',
      MatchEventType.pass =>
        '${latest.playerName} şık bir pasla oyunu açıyor.',
      MatchEventType.halfTime =>
        'İlk yarı düdüğü çaldı! Takımlar soyunma odasına gidiyor.',
      MatchEventType.fullTime =>
        'Maçın son düdüğü geldi! Müthiş bir 5\'e 5 mücadele geride kaldı.',
    };
    return currentLine;
  }
}
