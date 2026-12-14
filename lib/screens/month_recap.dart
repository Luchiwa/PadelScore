import 'package:flutter/material.dart' hide Badge;
import 'package:intl/intl.dart';

import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'badge_sheet.dart';
import 'share_session.dart';

/// « Décembre 2026 ».
String monthTitle(DateTime m) {
  final s = DateFormat('MMMM y', 'fr_FR').format(m);
  return '${s[0].toUpperCase()}${s.substring(1)}';
}

/// « décembre ».
String _monthName(DateTime m) => DateFormat('MMMM', 'fr_FR').format(m);

String _signed(int n) => n > 0 ? '+$n' : (n < 0 ? '−${-n}' : '0');

String _word(int n, String word) => n > 1 ? '${word}s' : word;

String _plural(int n, String word) => '$n ${_word(n, word)}';

/// Mon récap de [month], calculé sur toutes mes sessions. Sans [badges]
/// (résumés de l'accueil et de la liste), pas de bloc badges.
MonthRecap _recapOf(
  AppStore store,
  DateTime month, {
  bool badges = true,
  List<DatedMatch>? all,
  EloResult? elo,
}) {
  final matches = all ?? flattenMatches(store.sessions);
  final me = store.meId!;
  return computeMonthRecap(
    me,
    matches,
    elo ?? computeElo(matches),
    month,
    badges: badges ? badgesOf(store, me) : const [],
  );
}

/// « 6 matchs · 2 victoires · Elo +12 ».
String _summary(MonthRecap r) =>
    '${_plural(r.tally.matches, 'match')} · '
    '${_plural(r.tally.matchesWon, 'victoire')} · '
    'Elo ${_signed((r.eloTo - r.eloFrom).round())}';

void _open(
  BuildContext context,
  AppStore store,
  DateTime month,
  DateTime now,
) => Navigator.push(
  context,
  MaterialPageRoute(
    builder: (_) => MonthRecapScreen(store: store, month: month, now: now),
  ),
);

/// Carte de l'accueil, du 1er au 7 du mois suivant.
class HomeRecapCard extends StatelessWidget {
  const HomeRecapCard({
    super.key,
    required this.store,
    required this.month,
    required this.now,
  });

  final AppStore store;
  final DateTime month;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final r = _recapOf(store, month, badges: false);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _open(context, store, month, now),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 4, 14),
        decoration: const BoxDecoration(
          color: kCard2,
          border: Border(left: BorderSide(color: kAccent, width: 3)),
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TON MOIS DE ${_monthName(month).toUpperCase()}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.5,
                      color: kAccent,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _summary(r),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Text(
                    'Ton duo, ton match du mois, tes badges…',
                    style: TextStyle(fontSize: 13, color: kMuted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: kAccent),
            IconButton(
              tooltip: 'Fermer',
              onPressed: () {
                store.recapDismissed = recapKey(month);
                store.commit();
              },
              icon: const Icon(Icons.close, color: kMuted, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bloc « Mes mois » de Stats.
class MonthList extends StatelessWidget {
  const MonthList({super.key, required this.store, required this.now});

  final AppStore store;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final all = flattenMatches(store.sessions);
    final months = recapMonths(store.meId!, all, now);
    if (months.isEmpty) return const SizedBox.shrink();
    // Un seul calcul d'Elo pour toutes les lignes.
    final elo = computeElo(all);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        child: Column(
          children: [
            const SectionTitle('Mes mois', trailing: 'Elo du mois'),
            for (final m in months)
              _row(
                context,
                m,
                _recapOf(store, m, badges: false, all: all, elo: elo),
                _isCurrent(m, now),
              ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, DateTime m, MonthRecap r, bool current) {
    final d = (r.eloTo - r.eloFrom).round();
    return InkWell(
      onTap: () => _open(context, store, m, now),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        margin: const EdgeInsets.only(top: 6),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: kLine)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    monthTitle(m),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${current ? 'en cours · ' : ''}'
                    '${_plural(r.tally.matches, 'match')} · '
                    '${_plural(r.tally.matchesWon, 'victoire')}',
                    style: const TextStyle(fontSize: 12, color: kMuted),
                  ),
                ],
              ),
            ),
            Num(
              _signed(d),
              size: 18,
              color: d > 0 ? kAccent : (d < 0 ? kLoss : kText),
            ),
            const Icon(Icons.chevron_right, color: kMuted),
          ],
        ),
      ),
    );
  }
}

bool _isCurrent(DateTime m, DateTime now) =>
    m.year == now.year && m.month == now.month;

/// La fiche d'un mois.
class MonthRecapScreen extends StatelessWidget {
  const MonthRecapScreen({
    super.key,
    required this.store,
    required this.month,
    required this.now,
  });

  final AppStore store;
  final DateTime month;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final r = _recapOf(store, month);
    final me = store.meId!;
    final t = r.tally;
    final p = r.previous;
    final vs = DateFormat(
      'MMM',
      'fr_FR',
    ).format(DateTime(month.year, month.month - 1));
    String? delta(num cur, num? before, {String unit = ''}) {
      if (before == null) return null;
      final d = (cur - before).round();
      return d == 0
          ? '= vs $vs'
          : '${d > 0 ? '▲' : '▼'} ${d.abs()}$unit vs $vs';
    }

    final gamePct = (t.gamePct ?? 0) * 100;
    final elo = (r.eloTo - r.eloFrom).round();
    final h = r.highlight;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${monthTitle(month)}${_isCurrent(month, now) ? ' · en cours' : ''}',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          _block('Ton mois', [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _tile(
                    '${t.matches}',
                    _word(t.matches, 'match'),
                    delta(t.matches, p?.matches),
                  ),
                  const SizedBox(width: 8),
                  _tile(
                    '${t.matchesWon}',
                    _word(t.matchesWon, 'victoire'),
                    delta(t.matchesWon, p?.matchesWon),
                    color: kAccent,
                  ),
                  const SizedBox(width: 8),
                  _tile(
                    _signed(elo),
                    'Elo',
                    '${r.eloFrom.round()} → ${r.eloTo.round()}',
                    color: elo < 0 ? kLoss : kAccent,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _tile('${t.setsWon} / ${t.sets}', 'sets', null),
                  const SizedBox(width: 8),
                  _tile(
                    '${gamePct.round()} %',
                    'des jeux',
                    p?.gamePct == null
                        ? null
                        : delta(gamePct, p!.gamePct! * 100, unit: ' pts'),
                  ),
                  const SizedBox(width: 8),
                  _tile('${r.sessions}', _word(r.sessions, 'session'), null),
                ],
              ),
            ),
          ]),
          if (r.duo case final duo?)
            _block('Ton duo du mois', [
              _line(
                store.nameOf(duo.id),
                '${duo.tally.matchesWon} – ${duo.tally.matchesLost}',
              ),
              _sub('${duo.tally.matches} matchs ensemble ce mois-ci'),
            ]),
          if (h != null)
            _block('Ton match du mois', [
              _line(
                _teams(
                  h.match.teamA.contains(me)
                      ? (h.match.teamA, h.match.teamB)
                      : (h.match.teamB, h.match.teamA),
                ),
                scoreLine(h.match, me),
                color: r.highlightWon ? kAccent : kLoss,
              ),
              _sub(
                [
                  fmtDate(h.date),
                  if (h.place.isNotEmpty) h.place,
                  r.highlightWon
                      ? 'ta plus large victoire du mois'
                      : 'ta défaite la plus serrée du mois',
                ].join(' · '),
              ),
            ]),
          if (r.badges.isNotEmpty)
            _block('Débloqués ce mois-ci', [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final b in r.badges)
                    Container(
                      padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
                      decoration: BoxDecoration(
                        color: kCard2,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          BadgeGlyph(b, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            b.label,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ]),
          if (r.rivalry case final rv?)
            _block('Ta rivalité du mois', [
              _line(
                store.teamName(rv.theirs),
                '${rv.tally.matchesWon} – ${rv.tally.matchesLost}',
                color: rv.tally.matchesLost > rv.tally.matchesWon
                    ? kLoss
                    : kAccent,
              ),
              _sub(
                [
                  if (rv.partners(me).isNotEmpty)
                    'avec ${store.teamName(rv.partners(me))}',
                  'au total : ${r.rivalryAll!.matchesWon} – '
                      '${r.rivalryAll!.matchesLost}',
                ].join(' · '),
              ),
            ]),
          const SizedBox(height: 4),
          FilledButton.icon(
            onPressed: () => _share(context, r),
            icon: const Icon(Icons.share),
            label: const Text('Partager mon mois'),
          ),
        ],
      ),
    );
  }

  String _teams((List<String>, List<String>) t) {
    final partners = t.$1.where((p) => p != store.meId).toList();
    return [
      if (partners.isNotEmpty) 'avec ${store.teamName(partners)}',
      'contre ${store.teamName(t.$2)}',
    ].join(' ');
  }

  void _share(BuildContext context, MonthRecap r) {
    final key = GlobalKey();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kCard,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: RepaintBoundary(
                    key: key,
                    child: MonthCard(store: store, recap: r),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => shareImage(key, 'padelscore-mois.png'),
                icon: const Icon(Icons.share),
                label: const Text('Partager l\'image'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _block(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Label(title), const SizedBox(height: 10), ...children],
      ),
    ),
  );

  Widget _line(String left, String right, {Color color = kText}) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(
        child: Text(
          left,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      const SizedBox(width: 8),
      Num(right, size: 24, color: color),
    ],
  );

  Widget _sub(String text) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text(text, style: const TextStyle(fontSize: 13, color: kMuted)),
  );
}

Widget _tile(String value, String label, String? sub, {Color color = kText}) =>
    Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: kBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Num(value, size: 24, color: color),
            ),
            Text(label, style: const TextStyle(fontSize: 12, color: kMuted)),
            if (sub != null)
              Text(
                sub,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: kMuted,
                ),
              ),
          ],
        ),
      ),
    );

/// L'image partagée : pas de rivalité, elle reste dans la fiche.
class MonthCard extends StatelessWidget {
  const MonthCard({super.key, required this.store, required this.recap});

  final AppStore store;
  final MonthRecap recap;

  @override
  Widget build(BuildContext context) {
    final r = recap;
    final elo = (r.eloTo - r.eloFrom).round();
    Widget row(String l, String v) => Container(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      margin: const EdgeInsets.only(top: 6),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: kLine)),
      ),
      child: Row(
        children: [
          Text(l, style: const TextStyle(fontSize: 14, color: kMuted)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              v,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    return Container(
      width: 340,
      padding: const EdgeInsets.all(20),
      color: kBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'PADELSCORE',
            style: TextStyle(
              fontSize: 12,
              letterSpacing: 2,
              fontWeight: FontWeight.w600,
              color: kAccent,
            ),
          ),
          const SizedBox(height: 2),
          Num('Mon mois de ${_monthName(r.month)}', size: 28),
          Text(
            '${store.me?.name ?? ''} · ${r.month.year}',
            style: const TextStyle(fontSize: 14, color: kMuted),
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _tile(
                  '${r.tally.matches}',
                  _word(r.tally.matches, 'match'),
                  null,
                ),
                const SizedBox(width: 8),
                _tile(
                  '${r.tally.matchesWon}',
                  _word(r.tally.matchesWon, 'victoire'),
                  null,
                  color: kAccent,
                ),
                const SizedBox(width: 8),
                _tile(
                  _signed(elo),
                  'Elo',
                  null,
                  color: elo < 0 ? kLoss : kAccent,
                ),
              ],
            ),
          ),
          if (r.duo case final duo?)
            row(
              'Mon duo',
              '${store.nameOf(duo.id)} · ${duo.tally.matches} matchs',
            ),
          if (r.highlight case final h?)
            row(
              r.highlightWon ? 'Match du mois' : 'Plus belle résistance',
              scoreLine(h.match, store.meId!),
            ),
          if (r.badges.isNotEmpty)
            row('Badges', r.badges.map((b) => b.label).join(', ')),
        ],
      ),
    );
  }
}
