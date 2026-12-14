import 'package:flutter_test/flutter_test.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/stats.dart';

var _day = 0;

/// Un match daté, un jour après le précédent.
DatedMatch g(List<String> a, List<String> b, List<List<int>> sets) =>
    DatedMatch(
      DateTime(2026, 1, 1).add(Duration(days: _day++)),
      '',
      PadelMatch(
        teamA: a,
        teamB: b,
        sets: [for (final s in sets) SetScore(s[0], s[1])],
      ),
    );

const win = [
  [6, 2],
];
const loss = [
  [2, 6],
];

List<Rivalry> rivals(List<DatedMatch> ms) =>
    computeRivalries('me', ms, computeElo(ms));

void main() {
  setUp(() => _day = 0);

  test('une rivalité par affiche : ma paire contre leur paire', () {
    final rs = rivals([
      g(['me', 'j'], ['k', 'q'], loss),
      // Autre ordre, autre côté : même affiche.
      g(['q', 'k'], ['j', 'me'], [
        [6, 3],
      ]),
      g(['me', 'b'], ['k', 'q'], loss),
      g(['me'], ['k'], win),
      // Sans moi : ignoré.
      g(['j', 'b'], ['k', 'q'], win),
    ]);
    expect(rs, hasLength(3));
    final jk = rs.first;
    expect(jk.mine, ['j', 'me']);
    expect(jk.theirs, ['k', 'q']);
    expect(jk.partners('me'), ['j']);
    expect(jk.tally.matches, 2);
    expect(jk.tally.matchesLost, 2);
    expect(rs.where((r) => r.theirs.length == 1).single.tally.matchesWon, 1);
  });

  test('bilan, sets, jeux, Elo, série et matchs du plus récent', () {
    final ms = [
      g(['me', 'j'], ['k', 'q'], win),
      g(['me', 'j'], ['k', 'q'], [
        [6, 7],
        [6, 4],
        [3, 6],
      ]),
      g(['me', 'j'], ['k', 'q'], [
        [5, 7],
        [4, 6],
      ]),
    ];
    final elo = computeElo(ms);
    final r = computeRivalries('me', ms, elo).single;
    expect(r.tally.matchesWon, 1);
    expect(r.tally.matchesLost, 2);
    expect(r.tally.setsWon, 2);
    expect(r.tally.sets, 6);
    expect(r.tally.gamesWon, 6 + 6 + 6 + 3 + 5 + 4);
    expect(r.streak, -2);
    expect(r.matches.first, same(ms.last));
    expect(r.matches.last, same(ms.first));
    final sum = elo.details['me']!.fold<double>(0, (s, d) => s + d.delta);
    expect(r.elo, closeTo(sum, 1e-9));
    expect(r.margin(ms[2]), -4);
    // Plus belle résistance : la défaite la plus serrée.
    expect(r.closestLoss, same(ms[1]));
    expect(r.biggestWin, same(ms[0]));
  });

  test('Elo : seuls les matchs de la rivalité comptent', () {
    final ms = [
      g(['me', 'j'], ['k', 'q'], win),
      g(['me', 'j'], ['x', 'y'], win),
    ];
    final elo = computeElo(ms);
    final r = computeRivalries(
      'me',
      ms,
      elo,
    ).firstWhere((r) => r.theirs.contains('k'));
    expect(r.elo, closeTo(elo.details['me']!.first.delta, 1e-9));
  });

  test('Elo : relié aux matchs même sur une période filtrée', () {
    Session s(int day, List<List<int>> sets) => Session(
      id: 's$day',
      date: DateTime(2026, 1, day),
      playerIds: ['me', 'j', 'k', 'q'],
      matches: [
        PadelMatch(
          teamA: ['me', 'j'],
          teamB: ['k', 'q'],
          sets: [for (final x in sets) SetScore(x[0], x[1])],
        ),
      ],
    );
    final sessions = [s(1, win), s(2, loss), s(3, win)];
    final elo = computeElo(flattenMatches(sessions));
    final period = flattenMatches(sessions, from: DateTime(2026, 1, 2));
    final r = computeRivalries('me', period, elo).single;
    final d = elo.details['me']!;
    expect(r.tally.matches, 2);
    expect(r.elo, closeTo(d[1].delta + d[2].delta, 1e-9));
    expect(r.elo, isNot(0));
  });

  group('cartes', () {
    List<DatedMatch> vs(String a, String b, List<List<List<int>>> results) => [
      for (final s in results) g(['me', 'j'], [a, b], s),
    ];

    test('bête noire, client préféré, duel serré à partir de 3 matchs', () {
      final h = rivalryHighlights(
        rivals([
          ...vs('k', 'q', [loss, loss, loss]),
          ...vs('m', 'l', [win, win, win]),
          ...vs('b', 'p', [
            win,
            loss,
            [
              [6, 4],
            ],
            loss,
          ]),
          ...vs('g', 'c', [win, win, loss]),
          // 2 matchs : trop peu.
          ...vs('z', 'w', [loss, loss]),
        ]),
      );
      expect(h.nemesis!.theirs, ['k', 'q']);
      expect(h.favorite!.theirs, ['l', 'm']);
      expect(h.closest!.theirs, ['b', 'p']);
    });

    test('rien sous 3 matchs, ni bête noire sans défaites', () {
      final h = rivalryHighlights(
        rivals([
          ...vs('k', 'q', [loss, loss]),
          ...vs('m', 'l', [win, win, win]),
        ]),
      );
      expect(h.nemesis, isNull);
      expect(h.favorite!.theirs, ['l', 'm']);
      // Le client préféré n'est pas aussi le duel serré.
      expect(h.closest, isNull);
    });

    test('les nuls ne comptent ni pour ni contre', () {
      const draw = [
        [6, 4],
        [4, 6],
      ];
      final h = rivalryHighlights(
        rivals([
          ...vs('k', 'q', [win, draw, draw]),
          ...vs('m', 'l', [loss, draw, draw]),
        ]),
      );
      expect(h.favorite!.theirs, ['k', 'q']);
      expect(h.nemesis!.theirs, ['l', 'm']);
    });

    test('à égalité de bilan, le duel serré a les jeux les plus proches', () {
      final h = rivalryHighlights(
        rivals([
          ...vs('a', 'b', [
            [
              [6, 0],
            ],
            [
              [0, 6],
            ],
            [
              [6, 0],
            ],
            [
              [0, 6],
            ],
          ]),
          ...vs('c', 'd', [
            [
              [6, 4],
            ],
            [
              [4, 6],
            ],
            [
              [6, 4],
            ],
            [
              [4, 6],
            ],
          ]),
          ...vs('e', 'f', [
            [
              [6, 0],
            ],
            [
              [5, 7],
            ],
            [
              [6, 1],
            ],
            [
              [4, 6],
            ],
          ]),
        ]),
      );
      expect(h.closest!.theirs, isNot(['e', 'f']));
      expect(h.closest!.tally.gamePct, 0.5);
    });
  });
}
