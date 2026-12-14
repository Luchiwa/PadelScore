import 'package:flutter/material.dart';

import '../models.dart';
import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'session_form.dart';
import 'share_session.dart';

/// « avec Jérémy », ou « en simple ».
String _with(AppStore store, Rivalry r, String playerId) {
  final p = r.partners(playerId);
  return p.isEmpty ? 'en simple' : 'avec ${store.teamName(p)}';
}

String _record(Rivalry r) => '${r.tally.matchesWon} – ${r.tally.matchesLost}';

/// « · 2 nuls », absents du bilan V – D.
String _draws(Rivalry r) => switch (r.tally.matchesDrawn) {
  0 => '',
  1 => ' · 1 nul',
  final n => ' · $n nuls',
};

/// Le joueur d'abord, puis son partenaire.
List<String> _mineFirst(Rivalry r, String playerId) => [
  playerId,
  ...r.partners(playerId),
];

/// Barre bleue (victoires) et orange (défaites).
class _RecordBar extends StatelessWidget {
  const _RecordBar(this.t);

  final Tally t;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(3),
    child: SizedBox(
      height: 6,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (t.matchesWon > 0)
            Expanded(
              flex: t.matchesWon,
              child: const ColoredBox(color: kAccent),
            ),
          if (t.matchesDrawn > 0)
            Expanded(
              flex: t.matchesDrawn,
              child: const ColoredBox(color: kLine),
            ),
          if (t.matchesLost > 0)
            Expanded(
              flex: t.matchesLost,
              child: const ColoredBox(color: kLoss),
            ),
        ],
      ),
    ),
  );
}

void _open(BuildContext context, Widget screen) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

/// Bloc « Rivalités » de Stats : trois cartes et le lien vers la liste.
class RivalrySection extends StatelessWidget {
  const RivalrySection({
    super.key,
    required this.store,
    required this.playerId,
    required this.rivalries,
  });

  final AppStore store;
  final String playerId;
  final List<Rivalry> rivalries;

  @override
  Widget build(BuildContext context) {
    final h = rivalryHighlights(rivalries);
    String last(Rivalry r) {
      final dm = r.matches.first;
      return 'dernier : ${scoreLine(dm.match, playerId)} le ${fmtDate(dm.date)}';
    }

    String streak(Rivalry r) {
      final n = r.streak.abs();
      if (n < 2) return '';
      return '$n ${r.streak > 0 ? 'victoires' : 'défaites'} de suite · ';
    }

    final cards = [
      if (h.nemesis case final r?)
        _card(
          context,
          'Duo bête noire',
          kLoss,
          r,
          '${streak(r)}${last(r)}${_draws(r)}',
        ),
      if (h.favorite case final r?)
        _card(
          context,
          'Client préféré',
          kAccent,
          r,
          '${streak(r)}${last(r)}${_draws(r)}',
        ),
      if (h.closest case final r?)
        _card(
          context,
          'Duel le plus serré',
          kText,
          r,
          '${(r.tally.gamePct! * 100).round()} % des jeux gagnés · '
              '${r.matches.length} matchs${_draws(r)}',
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Rivalités'),
        const SizedBox(height: 4),
        Text(
          cards.isEmpty
              ? 'Pas encore de rivalité : il faut $rivalryMinMatches matchs '
                    'contre la même paire, avec le même partenaire.'
              : 'Même paire contre même paire, $rivalryMinMatches matchs '
                    'au moins.',
          style: const TextStyle(fontSize: 13, color: kMuted),
        ),
        for (final c in cards) ...[const SizedBox(height: 10), c],
        if (rivalries.isNotEmpty)
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => _open(
              context,
              RivalriesScreen(
                store: store,
                playerId: playerId,
                rivalries: rivalries,
              ),
            ),
            child: const Text(
              'Tous les face-à-face ›',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _card(
    BuildContext context,
    String kicker,
    Color color,
    Rivalry r,
    String sub,
  ) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: () => _open(
      context,
      RivalryScreen(store: store, playerId: playerId, rivalry: r),
    ),
    child: AppCard(
      padding: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  kicker.toUpperCase(),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1,
                    color: color,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right, color: kMuted, size: 20),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.teamName(r.theirs),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      _with(store, r, playerId),
                      style: const TextStyle(fontSize: 12, color: kMuted),
                    ),
                  ],
                ),
              ),
              Num(_record(r), size: 26, color: color),
            ],
          ),
          const SizedBox(height: 8),
          _RecordBar(r.tally),
          const SizedBox(height: 8),
          Text(sub, style: const TextStyle(fontSize: 13, color: kMuted)),
        ],
      ),
    ),
  );
}

/// Tous les face-à-face d'un joueur : une ligne par affiche.
class RivalriesScreen extends StatelessWidget {
  const RivalriesScreen({
    super.key,
    required this.store,
    required this.playerId,
    required this.rivalries,
  });

  final AppStore store;
  final String playerId;
  final List<Rivalry> rivalries;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Tous les face-à-face')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        const Text(
          'Une ligne par affiche : une paire contre une autre. '
          'Trié par nombre de matchs.',
          style: TextStyle(fontSize: 13, color: kMuted),
        ),
        const SizedBox(height: 12),
        AppCard(
          padding: 0,
          child: Column(
            children: [
              for (final (i, r) in rivalries.indexed)
                InkWell(
                  onTap: () => _open(
                    context,
                    RivalryScreen(store: store, playerId: playerId, rivalry: r),
                  ),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                    decoration: BoxDecoration(
                      border: i == 0
                          ? null
                          : const Border(top: BorderSide(color: kLine)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      store.teamName(r.theirs),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Num(_record(r), size: 18),
                                ],
                              ),
                              Text(
                                _with(store, r, playerId),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: kMuted,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _RecordBar(r.tally),
                              const SizedBox(height: 6),
                              Text(
                                r.matches.length == 1
                                    ? '1 match · le '
                                          '${fmtDate(r.matches.first.date)}'
                                    : '${r.matches.length} matchs · dernier '
                                          'le ${fmtDate(r.matches.first.date)}'
                                          '${_draws(r)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: kMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: kMuted),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Un face-à-face : bilan, chiffres, historique, revanche et partage.
class RivalryScreen extends StatelessWidget {
  RivalryScreen({
    super.key,
    required this.store,
    required this.playerId,
    required this.rivalry,
  });

  final AppStore store;
  final String playerId;
  final Rivalry rivalry;
  final _cardKey = GlobalKey();

  void _rematch(BuildContext context) {
    final last = rivalry.matches.first;
    final from = store.sessions.where((s) => s.id == last.sessionId);
    final old = Session(
      id: '',
      date: last.date,
      placeName: last.place,
      placeAddress: from.firstOrNull?.placeAddress ?? '',
      playerIds: [...rivalry.mine, ...rivalry.theirs],
      gamesPerSet: last.gamesPerSet,
      matches: [last.match],
    );
    _open(context, SessionFormScreen(store: store, replayOf: old));
  }

  /// Phrase sur la série et le match marquant.
  String? _story() {
    final r = rivalry;
    final n = r.streak.abs();
    final parts = [
      if (n >= 2) '$n ${r.streak > 0 ? 'victoires' : 'défaites'} de suite.',
      if (r.streak < 0 && r.closestLoss != null)
        'Plus belle résistance : ${scoreLine(r.closestLoss!.match, playerId)} '
            'le ${fmtDate(r.closestLoss!.date)}'
      else if (r.biggestWin != null)
        'Plus large victoire : ${scoreLine(r.biggestWin!.match, playerId)} '
            'le ${fmtDate(r.biggestWin!.date)}',
    ];
    // « 9 déc. » finit déjà par un point.
    return parts.isEmpty
        ? null
        : parts.map((p) => p.endsWith('.') ? p : '$p.').join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final r = rivalry;
    final t = r.tally;
    final elo = r.elo.round();
    final story = _story();
    final loss = t.matchesLost > t.matchesWon;
    final isMe = playerId == store.meId;
    return Scaffold(
      appBar: AppBar(title: const Text('Face-à-face')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          RepaintBoundary(
            key: _cardKey,
            child: AppCard(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _side(
                          !isMe ? '' : (r.mine.length > 1 ? 'VOUS' : 'TOI'),
                          store.teamName(_mineFirst(r, playerId)),
                          kAccent,
                          CrossAxisAlignment.start,
                        ),
                      ),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${t.matchesWon}',
                              style: const TextStyle(color: kAccent),
                            ),
                            const TextSpan(text: ' – '),
                            TextSpan(
                              text: '${t.matchesLost}',
                              style: const TextStyle(color: kLoss),
                            ),
                          ],
                        ),
                        style: const TextStyle(
                          fontFamily: kCondensed,
                          fontSize: 44,
                          fontWeight: FontWeight.w700,
                          height: 1,
                        ),
                      ),
                      Expanded(
                        child: _side(
                          isMe ? 'EUX' : '',
                          store.teamName(r.theirs),
                          kLoss,
                          CrossAxisAlignment.end,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _RecordBar(t),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _stat('${t.setsWon} / ${t.sets}', 'sets gagnés'),
                      const SizedBox(width: 8),
                      _stat('${(t.gamePct! * 100).round()} %', 'des jeux'),
                      const SizedBox(width: 8),
                      _stat(
                        elo > 0 ? '+$elo' : (elo < 0 ? '−${-elo}' : '0'),
                        elo < 0 ? 'Elo laissés' : 'Elo gagnés',
                        color: elo < 0 ? kLoss : kText,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (story != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: kCard2,
                border: Border(
                  left: BorderSide(color: loss ? kLoss : kAccent, width: 3),
                ),
                borderRadius: const BorderRadius.all(Radius.circular(10)),
              ),
              child: Text(story, style: const TextStyle(fontSize: 13)),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            height: 56,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _rematch(context),
                    icon: const Icon(Icons.replay),
                    label: const Text('Revanche'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        shareImage(_cardKey, 'padelscore-face-a-face.png'),
                    icon: const Icon(Icons.ios_share),
                    label: const Text('Partager'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Label('Historique'),
                const SizedBox(height: 4),
                for (final dm in r.matches) _row(dm),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _side(String label, String name, Color color, CrossAxisAlignment a) =>
      Column(
        crossAxisAlignment: a,
        children: [
          if (label.isNotEmpty)
            Text(label, style: const TextStyle(fontSize: 12, color: kMuted)),
          Text(
            name,
            textAlign: a == CrossAxisAlignment.end
                ? TextAlign.right
                : TextAlign.left,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      );

  Widget _stat(String value, String label, {Color color = kText}) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: kBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Num(value, size: 22, color: color),
          Text(label, style: const TextStyle(fontSize: 12, color: kMuted)),
        ],
      ),
    ),
  );

  Widget _row(DatedMatch dm) {
    final res = dm.match.result == 0
        ? 0
        : (rivalry.mine.contains(dm.match.teamA.first)
              ? dm.match.result
              : -dm.match.result);
    final c = res > 0 ? kAccent : (res < 0 ? kLoss : kMuted);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: kLine)),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(color: c, width: 1.5),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              res > 0 ? 'V' : (res < 0 ? 'D' : 'N'),
              style: TextStyle(color: c, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              [fmtDate(dm.date), if (dm.place.isNotEmpty) dm.place].join(' · '),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
          Num(scoreLine(dm.match, playerId), size: 20),
        ],
      ),
    );
  }
}
