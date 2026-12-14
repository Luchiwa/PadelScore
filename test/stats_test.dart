import 'package:flutter_test/flutter_test.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/stats.dart';

PadelMatch match(List<String> a, List<String> b, List<List<int>> sets) =>
    PadelMatch(
      teamA: a,
      teamB: b,
      sets: [for (final s in sets) SetScore(s[0], s[1])],
    );

DatedMatch dated(PadelMatch m, [int day = 1, String place = 'Club']) =>
    DatedMatch(DateTime(2026, 1, day), place, m);

void main() {
  test('résultat : aux sets, puis aux jeux, sinon égalité', () {
    expect(
      match(['a'], ['b'], [
        [6, 4],
        [6, 3],
      ]).result,
      1,
    );
    expect(
      match(['a'], ['b'], [
        [6, 4],
        [2, 6],
      ]).result,
      -1,
    );
    expect(
      match(['a'], ['b'], [
        [6, 4],
        [4, 6],
      ]).result,
      0,
    );
    expect(
      match(['a'], ['b'], [
        [7, 9],
      ]).result,
      -1,
    );
  });

  test('stats joueur : matchs, sets, jeux, partenaires, adversaires', () {
    final matches = [
      dated(
        match(['me', 'k'], ['j', 't'], [
          [6, 4],
          [6, 3],
        ]),
        1,
      ),
      dated(
        match(['k', 't'], ['me', 'j'], [
          [6, 4],
          [7, 6],
        ]),
        2,
      ),
      dated(
        match(['x'], ['y'], [
          [6, 0],
        ]),
        3,
      ),
    ];
    final st = computeStats('me', matches);
    expect(st.total.matches, 2);
    expect(st.total.matchesWon, 1);
    expect(st.total.matchesLost, 1);
    expect(st.total.setsWon, 2);
    expect(st.total.setsLost, 2);
    expect(st.total.gamesWon, 22);
    expect(st.total.gamesLost, 20);
    expect(st.partners['k']!.matchPct, 1.0);
    expect(st.partners['j']!.matchPct, 0.0);
    expect(st.opponents['t']!.matches, 2);
    expect(st.opponents['t']!.matchesWon, 1);
    expect(st.places['Club']!.matches, 2);
    expect(st.results, [1, -1]);
    expect(st.currentStreak, -1);
    expect(st.bestWinStreak, 1);
    expect(st.biggestWinDiff, 5);
  });

  test('séries et roue de vélo', () {
    final win = match(['me'], ['b'], [
      [6, 0],
    ]);
    final st = computeStats('me', [
      dated(win, 1),
      dated(win, 2),
      dated(win, 3),
    ]);
    expect(st.currentStreak, 3);
    expect(st.bestWinStreak, 3);
    expect(st.hasBagel, isTrue);
  });

  test('Elo : à forces égales, chacun gagne ou perd autant', () {
    final elo = computeElo([
      dated(
        match(['a', 'b'], ['c', 'd'], [
          [6, 2],
        ]),
      ),
    ]);
    expect(elo.ratings['a'], eloStart + 20);
    expect(elo.ratings['b'], eloStart + 20);
    expect(elo.ratings['c'], eloStart - 20);
    expect(elo.ranking.take(2).toSet(), {'a', 'b'});
    expect(elo.history['a'], [eloStart, eloStart + 20]);
  });

  test('filtre de période et paires', () {
    final s1 = Session(
      id: '1',
      date: DateTime(2025, 1, 1),
      playerIds: ['a', 'b', 'c', 'd'],
      matches: [
        match(['a', 'b'], ['c', 'd'], [
          [6, 1],
        ]),
      ],
    );
    final s2 = Session(
      id: '2',
      date: DateTime(2026, 1, 1),
      playerIds: ['a', 'b', 'c', 'd'],
      matches: [
        match(['b', 'a'], ['c', 'd'], [
          [1, 6],
        ]),
      ],
    );
    expect(flattenMatches([s2, s1]).first.date.year, 2025);
    expect(flattenMatches([s1, s2], from: DateTime(2025, 6, 1)).length, 1);
    final pairs = computePairs(flattenMatches([s1, s2]));
    expect(pairs['a|b']!.matches, 2);
    expect(pairs['a|b']!.matchesWon, 1);
  });

  test('une ligue ne garde que les matchs entre ses membres', () {
    final matches = [
      dated(
        match(['a', 'b'], ['c', 'd'], [
          [6, 4],
        ]),
        1,
      ),
      dated(
        match(['a', 'b'], ['c', 'x'], [
          [6, 4],
        ]),
        2,
      ),
      dated(
        match(['a'], ['c'], [
          [4, 6],
        ]),
        3,
      ),
    ];
    final league = leagueMatches(matches, ['a', 'b', 'c', 'd']);
    expect(league.map((m) => m.date.day), [1, 3]);
    // L'Elo de la ligue ignore le match avec l'invité.
    expect(computeElo(league).ratings.containsKey('x'), isFalse);
    expect(computeElo(league).history['a']!.length, 3);
  });
}
