import 'package:flutter_test/flutter_test.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/stats.dart';

/// Un match daté ; par défaut un jour après le précédent.
DatedMatch g(
  List<String> a,
  List<String> b,
  List<List<int>> sets, {
  DateTime? date,
  String place = '',
  String session = '',
  int gamesPerSet = 6,
}) => DatedMatch(
  date ?? DateTime(2026, 1, 1),
  place,
  PadelMatch(
    teamA: a,
    teamB: b,
    sets: [for (final s in sets) SetScore(s[0], s[1])],
  ),
  sessionId: session,
  gamesPerSet: gamesPerSet,
);

/// [n] matchs de « me » avec p contre des adversaires différents à chaque
/// fois, un par jour : [won] décide du résultat.
List<DatedMatch> series(int n, {bool Function(int i)? won, int from = 0}) => [
  for (var i = 0; i < n; i++)
    g(['me', 'p'], ['x$i', 'y$i'], [
      (won ?? (_) => true)(i) ? [6, 2] : [2, 6],
    ], date: DateTime(2026, 1, 1).add(Duration(days: from + i))),
];

List<Badge> badges(List<DatedMatch> ms, {List<EloResult> leagues = const []}) =>
    computeBadges('me', ms, computeElo(ms), leagueElos: leagues);

Badge get(List<Badge> bs, String id) => bs.firstWhere((b) => b.id == id);

/// Vrai si le badge [id] est débloqué, par le dernier match de [ms].
void unlockedByLast(List<DatedMatch> ms, String id) {
  final b = get(badges(ms), id);
  expect(b.unlocked, isTrue, reason: id);
  expect(b.unlockedBy, same(ms.last), reason: id);
}

void locked(List<DatedMatch> ms, String id) =>
    expect(get(badges(ms), id).unlocked, isFalse, reason: id);

void main() {
  test('28 badges en 6 catégories, dans l\'ordre', () {
    final bs = badges([]);
    expect(bs, hasLength(28));
    expect(bs.map((b) => b.category).toSet().toList(), [
      'Parcours',
      'Victoires et séries',
      'Scores',
      'Classement',
      'Entre amis',
      'Terrain',
    ]);
    expect(bs.where((b) => b.unlocked), isEmpty);
    expect(bs.map((b) => b.id).toSet(), hasLength(28));
  });

  test('unlockedBy : le premier match qui remplit la condition', () {
    final ms = series(12);
    expect(get(badges(ms), 'first_win').unlockedBy, same(ms.first));
    expect(get(badges(ms), 'm10').unlockedBy, same(ms[9]));
  });

  group('badges existants, même règle', () {
    test('1re victoire : le premier match gagné', () {
      final ms = series(2, won: (i) => i == 1);
      unlockedByLast(ms, 'first_win');
      locked(ms.sublist(0, 1), 'first_win');
    });

    test('10 et 50 matchs, 25 victoires, 5 d\'affilée', () {
      unlockedByLast(series(10, won: (_) => false), 'm10');
      locked(series(9), 'm10');
      unlockedByLast(series(50, won: (_) => false), 'm50');
      unlockedByLast(series(25), 'w25');
      locked(series(25, won: (i) => i != 3), 'w25');
      unlockedByLast(series(5), 'streak5');
      locked(series(6, won: (i) => i != 4), 'streak5');
    });

    test('roue de vélo : un set gagné N-0, N ≥ 4', () {
      unlockedByLast([
        g(['me'], ['x'], [
          [4, 0],
        ]),
      ], 'bagel');
      locked([
        g(['me'], ['x'], [
          [6, 1],
        ]),
      ], 'bagel');
    });
  });

  group('parcours et séries', () {
    test('Centurion : 100 matchs', () {
      unlockedByLast(series(100, won: (_) => false), 'm100');
      final b = get(badges(series(99)), 'm100');
      expect([b.unlocked, b.value, b.target], [false, 99, 100]);
    });

    test('50 victoires', () {
      unlockedByLast(series(50), 'w50');
      locked(series(50, won: (i) => i != 0), 'w50');
    });

    test('Intouchable : 10 d\'affilée', () {
      unlockedByLast(series(10), 'streak10');
      locked(series(11, won: (i) => i != 9), 'streak10');
    });

    test('Fin de série noire : gagner juste après 3 défaites', () {
      unlockedByLast(series(4, won: (i) => i == 3), 'dark_run');
      locked(series(3, won: (i) => i == 2), 'dark_run');
    });
  });

  group('scores', () {
    DatedMatch one(List<List<int>> sets, {int gamesPerSet = 6}) =>
        g(['me', 'p'], ['x', 'y'], sets, gamesPerSet: gamesPerSet);

    test('Bulldozer : 6-0 6-0, pas 6-0 6-1 ni un seul set', () {
      unlockedByLast([
        one([
          [6, 0],
          [6, 0],
        ]),
      ], 'bulldozer');
      locked([
        one([
          [6, 0],
          [6, 1],
        ]),
      ], 'bulldozer');
      locked([
        one([
          [6, 0],
        ]),
      ], 'bulldozer');
      unlockedByLast([
        one([
          [4, 0],
          [4, 0],
        ]),
      ], 'bulldozer');
    });

    test('Remontada : gagner après avoir perdu le 1er set', () {
      unlockedByLast([
        one([
          [3, 6],
          [6, 4],
          [6, 4],
        ]),
      ], 'remontada');
      locked([
        one([
          [6, 3],
          [6, 4],
        ]),
      ], 'remontada');
      locked([
        one([
          [3, 6],
          [6, 4],
          [4, 6],
        ]),
      ], 'remontada');
    });

    test('Nerfs d\'acier : 3 sets gagnés au tie-break', () {
      final ms = [
        one([
          [7, 6],
          [6, 7],
          [7, 6],
        ]),
        one([
          [10, 9],
        ], gamesPerSet: 9),
      ];
      unlockedByLast(ms, 'tiebreak3');
      // 7-6 en 9 jeux n'est pas un tie-break ; 6-7 est perdu.
      final b = get(
        badges([
          ms[0],
          one([
            [7, 6],
          ], gamesPerSet: 9),
        ]),
        'tiebreak3',
      );
      expect([b.unlocked, b.value], [false, 2]);
    });

    test('Marathon : 30 jeux ou plus', () {
      unlockedByLast([
        one([
          [6, 4],
          [4, 6],
          [6, 4],
        ]),
      ], 'marathon');
      locked([
        one([
          [6, 4],
          [4, 6],
          [6, 3],
        ]),
      ], 'marathon');
    });
  });

  group('classement', () {
    test('Exploit : gagner avec moins de 35 % de chances', () {
      // c + d prennent de l'avance, puis me + p les battent.
      final ms = [
        for (var i = 0; i < 6; i++)
          g(['c', 'd'], ['u$i', 'v$i'], [
            [6, 0],
          ], date: DateTime(2026, 1, 1 + i)),
        g(['me', 'p'], ['c', 'd'], [
          [6, 4],
        ], date: DateTime(2026, 1, 10)),
      ];
      expect(computeElo(ms).details['me']!.single.chance, lessThan(0.35));
      unlockedByLast(ms, 'exploit');
      locked(series(1), 'exploit');
      // Peu de chances mais perdu : pas d'exploit.
      final lost = [
        ...ms.sublist(0, 6),
        g(['me', 'p'], ['c', 'd'], [
          [4, 6],
        ], date: DateTime(2026, 1, 10)),
      ];
      locked(lost, 'exploit');
    });

    test('Revanche : battre un duo qui t\'avait battu', () {
      final lost = g(['me', 'p'], ['c', 'd'], [
        [2, 6],
      ]);
      unlockedByLast([
        lost,
        g(['p', 'me'], ['d', 'c'], [
          [6, 2],
        ], date: DateTime(2026, 2, 1)),
      ], 'revenge');
      locked([
        lost,
        g(['me', 'p'], ['c', 'e'], [
          [6, 2],
        ]),
      ], 'revenge');
    });

    test('Sommet : atteindre 1100', () {
      final ms = series(60);
      final elo = computeElo(ms);
      final n = elo.history['me']!.indexWhere((r) => r >= 1100);
      expect(n, greaterThan(0));
      unlockedByLast(ms.sublist(0, n), 'summit');
      // La progression part de 1000 : 2 victoires ≈ +40, soit ≈ 0,4.
      expect(get(badges(series(2)), 'summit').progress, closeTo(0.4, 0.05));
      locked(ms.sublist(0, n - 1), 'summit');
    });

    test('En forme : +50 en 30 jours, pas sur 40 jours', () {
      unlockedByLast(series(3), 'on_fire');
      locked(series(2), 'on_fire');
      final slow = [series(1).single, series(1, from: 40).single];
      final b = get(badges(slow), 'on_fire');
      expect(b.unlocked, isFalse);
      expect(b.value, inInclusiveRange(15, 25));
    });

    test('Numéro 1 : 1er après ses 5 matchs de placement', () {
      unlockedByLast(series(5), 'number_one');
      locked(series(4), 'number_one');
      // Placé, mais c + d sont devant (victoires plus larges).
      final behind = [
        for (var i = 0; i < 5; i++)
          g(['c', 'd'], ['u$i', 'v$i'], [
            [6, 0],
          ], date: DateTime(2026, 1, 1 + i)),
        ...series(5, from: 10),
      ];
      final elo = computeElo(behind);
      expect(elo.ratings['c']!, greaterThan(elo.ratings['me']!));
      locked(behind, 'number_one');
    });

    test('Roi de la ligue : 1er d\'une ligue (Elo de ligue fourni)', () {
      final ms = series(5);
      final b = get(badges(ms, leagues: [computeElo(ms)]), 'league_king');
      expect(b.unlocked, isTrue);
      locked(ms, 'league_king');
    });
  });

  group('entre amis et terrain', () {
    test('Fidèle : 10 matchs avec le même partenaire, indice', () {
      unlockedByLast(series(10, won: (_) => false), 'loyal');
      final b = get(badges(series(9)), 'loyal');
      expect([b.unlocked, b.value, b.hint], [false, 9, 'p']);
    });

    test('Duo de choc : 5 victoires avec le même partenaire', () {
      unlockedByLast(series(5), 'duo');
      locked(series(9, won: (i) => i < 4), 'duo');
    });

    test('Sociable : 10 partenaires différents', () {
      List<DatedMatch> with_(int n) => [
        for (var i = 0; i < n; i++)
          g(['me', 'p$i'], ['x', 'y'], [
            [2, 6],
          ], date: DateTime(2026, 1, 1 + i)),
      ];
      unlockedByLast(with_(10), 'social');
      locked(with_(9), 'social');
    });

    List<DatedMatch> at(List<String> places, {List<DateTime>? dates}) => [
      for (var i = 0; i < places.length; i++)
        g(
          ['me'],
          ['x'],
          [
            [2, 6],
          ],
          place: places[i],
          date: dates?[i] ?? DateTime(2026, 1, 1 + i),
        ),
    ];

    test('Globe-trotter : 3 lieux ; Habitué : 10 matchs au même lieu', () {
      unlockedByLast(at(['A', 'B', 'A', 'C']), 'globetrotter');
      locked(at(['A', 'B', 'A', '']), 'globetrotter');
      unlockedByLast(at(List.filled(10, 'Hangar')), 'regular');
      final b = get(badges(at(List.filled(9, 'Hangar'))), 'regular');
      expect([b.value, b.hint], [9, 'Hangar']);
    });

    test('Assidu : 4 semaines de suite', () {
      // Lundis 5, 12, 19 janvier 2026 et dimanche 1er février.
      final ok = [
        DateTime(2026, 1, 5),
        DateTime(2026, 1, 12),
        DateTime(2026, 1, 25),
        DateTime(2026, 2, 1),
      ];
      unlockedByLast(at(['', '', '', ''], dates: ok), 'weekly');
      final gap = [
        DateTime(2026, 1, 5),
        DateTime(2026, 1, 12),
        DateTime(2026, 1, 26),
        DateTime(2026, 2, 2),
      ];
      final b = get(badges(at(['', '', '', ''], dates: gap)), 'weekly');
      expect([b.unlocked, b.value], [false, 2]);
    });

    test('Grosse session : 5 matchs dans une même session', () {
      List<DatedMatch> session(List<String> ids) => [
        for (final id in ids)
          g(['me'], ['x'], [
            [2, 6],
          ], session: id),
      ];
      unlockedByLast(session(['s', 's', 's', 's', 's']), 'big_session');
      locked(session(['s', 's', 's', 's', 't']), 'big_session');
    });

    test('Oiseau de nuit : session commencée à 21 h ou plus', () {
      DatedMatch atHour(int h, int min) => g(['me'], ['x'], [
        [2, 6],
      ], date: DateTime(2026, 1, 1, h, min));
      unlockedByLast([atHour(21, 0)], 'night_owl');
      locked([atHour(20, 59)], 'night_owl');
    });
  });

  test('un joueur absent des matchs : tout verrouillé, rien ne plante', () {
    expect(
      computeBadges(
        'nobody',
        series(10),
        computeElo(series(10)),
      ).where((b) => b.unlocked),
      isEmpty,
    );
  });
}
