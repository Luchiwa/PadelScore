import 'package:flutter_test/flutter_test.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/stats.dart';

/// Un match de « me » avec [mine] contre [theirs], le [date].
DatedMatch g(
  DateTime date,
  List<String> mine,
  List<String> theirs,
  List<List<int>> sets, {
  String session = '',
}) => DatedMatch(
  date,
  '',
  PadelMatch(
    teamA: ['me', ...mine],
    teamB: theirs,
    sets: [for (final s in sets) SetScore(s[0], s[1])],
  ),
  sessionId: session,
);

const win = [
  [6, 2],
];
const loss = [
  [2, 6],
];
final dec = DateTime(2026, 12);
final jan = DateTime(2027, 1);

MonthRecap recap(List<DatedMatch> ms, DateTime month, {List<Badge>? badges}) =>
    computeMonthRecap('me', ms, computeElo(ms), month, badges: badges ?? []);

void main() {
  test('chiffres du mois, sessions et Elo du début à la fin', () {
    final ms = [
      // 30 novembre à 23h : novembre.
      g(DateTime(2026, 11, 30, 23), ['j'], ['k', 'q'], win, session: 'n'),
      g(DateTime(2026, 12, 1), ['j'], ['k', 'q'], win, session: 'a'),
      g(DateTime(2026, 12, 1), ['j'], ['k', 'q'], loss, session: 'a'),
      g(DateTime(2026, 12, 9), ['b'], ['x', 'y'], win, session: 'b'),
      // Après le mois : ne change pas l'Elo de fin de décembre.
      g(DateTime(2027, 1, 3), ['b'], ['x', 'y'], win, session: 'c'),
    ];
    final elo = computeElo(ms);
    final r = computeMonthRecap('me', ms, elo, dec);
    expect(r.tally.matches, 3);
    expect(r.tally.matchesWon, 2);
    expect(r.tally.setsWon, 2);
    expect(r.sessions, 2);
    final h = elo.history['me']!;
    expect(r.eloFrom, h[1]);
    expect(r.eloTo, h[4]);
    expect(r.eloTo, isNot(elo.ratings['me']));
  });

  test('comparaison avec le mois précédent, absente s\'il est vide', () {
    final ms = [
      g(DateTime(2026, 12, 2), ['j'], ['k', 'q'], win),
      g(DateTime(2026, 12, 3), ['j'], ['k', 'q'], loss),
      g(DateTime(2027, 1, 5), ['j'], ['k', 'q'], win),
      g(DateTime(2027, 1, 6), ['j'], ['k', 'q'], win),
      g(DateTime(2027, 1, 7), ['j'], ['k', 'q'], win),
    ];
    expect(recap(ms, jan).previous!.matches, 2);
    expect(recap(ms, jan).previous!.matchesWon, 1);
    expect(recap(ms, dec).previous, isNull);
  });

  test('duo du mois : partenaire le plus joué, 2 matchs au moins', () {
    final ms = [
      // Bastien d'abord : le duo est le plus joué, pas le premier.
      g(DateTime(2026, 12, 1), ['b'], ['k', 'q'], win),
      g(DateTime(2026, 12, 2), ['j'], ['k', 'q'], win),
      g(DateTime(2026, 12, 3), ['j'], ['k', 'q'], loss),
    ];
    final r = recap(ms, dec);
    expect(r.duo!.id, 'j');
    expect(r.duo!.tally.matches, 2);
    expect(r.duo!.tally.matchesWon, 1);
    expect(recap(ms.sublist(0, 2), dec).duo, isNull);
  });

  test('match du mois : plus large victoire, sinon défaite la plus serrée', () {
    final wide = g(DateTime(2026, 12, 2), ['j'], ['k', 'q'], [
      [6, 0],
      [6, 1],
    ]);
    final ms = [
      g(DateTime(2026, 12, 1), ['j'], ['k', 'q'], win),
      wide,
      g(DateTime(2026, 12, 3), ['j'], ['k', 'q'], loss),
    ];
    expect(recap(ms, dec).highlight, same(wide));
    expect(recap(ms, dec).highlightWon, isTrue);

    final close = g(DateTime(2026, 12, 5), ['j'], ['k', 'q'], [
      [6, 7],
    ]);
    final lost = [
      g(DateTime(2026, 12, 4), ['j'], ['k', 'q'], loss),
      close,
      // Plus récente mais moins serrée.
      g(DateTime(2026, 12, 6), ['j'], ['k', 'q'], loss),
    ];
    expect(recap(lost, dec).highlight, same(close));
    expect(recap(lost, dec).highlightWon, isFalse);
  });

  test('match du mois : une victoire aux sets avec moins de jeux compte', () {
    final won = g(DateTime(2026, 12, 2), ['j'], ['k', 'q'], [
      [7, 6],
      [0, 6],
      [7, 6],
    ]);
    final ms = [
      won,
      g(DateTime(2026, 12, 3), ['j'], ['k', 'q'], loss),
    ];
    expect(recap(ms, dec).highlight, same(won));
    expect(recap(ms, dec).highlightWon, isTrue);
  });

  test('badges débloqués dans le mois seulement', () {
    final nov = g(DateTime(2026, 11, 20), ['j'], ['k', 'q'], win);
    final d = g(DateTime(2026, 12, 2), ['j'], ['k', 'q'], win);
    Badge b(String id, DatedMatch? by) => Badge(
      id: id,
      category: '',
      label: id,
      condition: '',
      value: by == null ? 0 : 1,
      target: 1,
      unlockedBy: by,
    );
    final r = recap(
      [nov, d],
      dec,
      badges: [b('a', nov), b('b', d), b('c', null)],
    );
    expect([for (final x in r.badges) x.id], ['b']);
  });

  test('rivalité du mois : la plus jouée, bilan du mois et total', () {
    final ms = [
      g(DateTime(2026, 11, 20), ['j'], ['k', 'q'], loss),
      g(DateTime(2026, 12, 1), ['j'], ['k', 'q'], loss),
      g(DateTime(2026, 12, 2), ['j'], ['q', 'k'], win),
      g(DateTime(2026, 12, 3), ['b'], ['x', 'y'], win),
      // Après le mois : hors du bilan total.
      g(DateTime(2027, 1, 3), ['j'], ['k', 'q'], win),
    ];
    final r = recap(ms, dec);
    expect(r.rivalry!.theirs, ['k', 'q']);
    expect(r.rivalry!.tally.matches, 2);
    expect(r.rivalryAll!.matches, 3);
    expect(r.rivalryAll!.matchesLost, 2);
    // Une seule rencontre dans le mois : pas de rivalité du mois.
    expect(recap(ms.sublist(0, 2), dec).rivalry, isNull);
  });

  test(
    'mois disponibles : dès décembre 2026, 2 matchs, plus récent d\'abord',
    () {
      final ms = [
        g(DateTime(2026, 11, 1), ['j'], ['k', 'q'], win),
        g(DateTime(2026, 11, 2), ['j'], ['k', 'q'], win),
        g(DateTime(2026, 12, 1), ['j'], ['k', 'q'], win),
        g(DateTime(2026, 12, 2), ['j'], ['k', 'q'], win),
        g(DateTime(2027, 1, 1), ['j'], ['k', 'q'], win),
        g(DateTime(2027, 2, 1), ['j'], ['k', 'q'], win),
        g(DateTime(2027, 2, 2), ['j'], ['k', 'q'], win),
      ];
      expect(recapMonths('me', ms, DateTime(2027, 2, 10)), [
        DateTime(2027, 2),
        dec,
      ]);
      // Un mois à venir n'apparaît pas.
      expect(recapMonths('me', ms, DateTime(2027, 1, 10)), [dec]);
    },
  );

  test('carte d\'accueil : du 1er au 7, mois précédent joué, non fermée', () {
    final ms = [
      g(DateTime(2026, 12, 1), ['j'], ['k', 'q'], win),
      g(DateTime(2026, 12, 2), ['j'], ['k', 'q'], win),
    ];
    expect(homeRecapMonth('me', ms, DateTime(2027, 1, 1), null), dec);
    expect(homeRecapMonth('me', ms, DateTime(2027, 1, 7, 23), null), dec);
    expect(homeRecapMonth('me', ms, DateTime(2027, 1, 8), null), isNull);
    expect(homeRecapMonth('me', ms, DateTime(2027, 1, 3), '2026-12'), isNull);
    expect(homeRecapMonth('me', ms, DateTime(2027, 1, 3), '2026-11'), dec);
    // Novembre, même joué : avant le premier récap.
    final nov = [
      g(DateTime(2026, 11, 1), ['j'], ['k', 'q'], win),
      g(DateTime(2026, 11, 2), ['j'], ['k', 'q'], win),
    ];
    expect(homeRecapMonth('me', nov, DateTime(2026, 12, 3), null), isNull);
    // Février : janvier n'a pas 2 matchs.
    expect(homeRecapMonth('me', ms, DateTime(2027, 2, 3), null), isNull);
    expect(recapKey(dec), '2026-12');
  });
}
