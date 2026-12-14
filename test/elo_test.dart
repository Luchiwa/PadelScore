import 'package:flutter_test/flutter_test.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/stats.dart';

DatedMatch m(
  List<String> a,
  List<String> b,
  List<List<int>> sets, {
  int day = 1,
}) => DatedMatch(
  DateTime(2026, 1, 1).add(Duration(days: day - 1)),
  '',
  PadelMatch(
    teamA: a,
    teamB: b,
    sets: [for (final s in sets) SetScore(s[0], s[1])],
  ),
);

void main() {
  test('forces égales, 6-2 au 1er match : ±20 (40 en jeu, score ×1)', () {
    final elo = computeElo([
      m(['a', 'b'], ['c', 'd'], [
        [6, 2],
      ]),
    ]);
    expect(elo.ratings['a'], eloStart + 20);
    expect(elo.ratings['b'], eloStart + 20);
    expect(elo.ratings['c'], eloStart - 20);
    expect(elo.ratings['d'], eloStart - 20);
  });

  test('un match serré rapporte moins qu\'une victoire écrasante', () {
    double gain(List<List<int>> sets) =>
        computeElo([
          m(['a', 'b'], ['c', 'd'], sets),
        ]).ratings['a']! -
        eloStart;
    final serre = gain([
      [7, 6],
    ]);
    final large = gain([
      [6, 0],
    ]);
    expect(serre, lessThan(large));
    expect(serre, closeTo(40 * (2 * 7 / 13 - 0.5) * 0.5, 1e-9));
    expect(large, closeTo(40 * 1.5 * 0.5, 1e-9));
  });

  test('placement : 40 points en jeu les 5 premiers matchs, puis 20', () {
    // 'a' joue avec des partenaires et adversaires toujours nouveaux.
    final matches = [
      for (var i = 0; i < 6; i++)
        m(['a', 'p$i'], ['x$i', 'y$i'], [
          [6, 2],
        ], day: 1 + i * 40),
    ];
    final elo = computeElo(matches);
    expect(elo.lastDetail['a']!.stake, 20);
    expect(elo.lastDetail['p5']!.stake, 40);
    final h = elo.history['a']!;
    expect(h[1] - h[0], closeTo(20, 1e-9)); // 1er match : 40 × 0,5
  });

  test(
    'revanche dans les 30 jours : ×0,75 puis ×0,5, quel que soit le côté',
    () {
      final elo = computeElo([
        m(['a', 'b'], ['c', 'd'], [
          [6, 2],
        ], day: 1),
        m(['d', 'c'], ['b', 'a'], [
          [2, 6],
        ], day: 5),
        m(['b', 'a'], ['c', 'd'], [
          [6, 2],
        ], day: 20),
      ]);
      final h = elo.history['a']!;
      expect(h[1] - h[0], greaterThan(0));
      expect(elo.lastDetail['a']!.rematch, 0.5);
      final elo2 = computeElo([
        m(['a', 'b'], ['c', 'd'], [
          [6, 2],
        ], day: 1),
        m(['a', 'b'], ['c', 'd'], [
          [6, 2],
        ], day: 5),
      ]);
      expect(elo2.lastDetail['a']!.rematch, 0.75);
    },
  );

  test('après 30 jours, la revanche compte de nouveau pleinement', () {
    final elo = computeElo([
      m(['a', 'b'], ['c', 'd'], [
        [6, 2],
      ], day: 1),
      m(['a', 'b'], ['c', 'd'], [
        [6, 2],
      ], day: 32),
    ]);
    expect(elo.lastDetail['a']!.rematch, 1);
  });

  test('un seul partenaire change : ce n\'est pas une revanche', () {
    final elo = computeElo([
      m(['a', 'b'], ['c', 'd'], [
        [6, 2],
      ], day: 1),
      m(['a', 'e'], ['c', 'd'], [
        [6, 2],
      ], day: 2),
    ]);
    expect(elo.lastDetail['a']!.rematch, 1);
  });

  test('le détail reprend les facteurs appliqués', () {
    final elo = computeElo([
      m(['a', 'b'], ['c', 'd'], [
        [6, 2],
      ], day: 1),
      m(['a', 'b'], ['c', 'd'], [
        [3, 6],
        [2, 6],
      ], day: 2),
    ]);
    final d = elo.lastDetail['a']!;
    expect(d.result, -1);
    expect(d.stake, 40);
    expect(d.score, closeTo(2 * 12 / 17 - 0.5, 1e-9));
    expect(d.rematch, 0.75);
    expect(d.base, closeTo(-40 * d.chance, 1e-9));
    expect(d.delta, closeTo(d.base * d.score * d.rematch, 1e-9));
    final h = elo.history['a']!;
    expect(h.last - h[h.length - 2], closeTo(d.delta, 1e-9));
  });

  test('revanche : à 29 jours oui, à 30 jours non', () {
    double rematchAt(int day) => computeElo([
      m(['a', 'b'], ['c', 'd'], [
        [6, 2],
      ], day: 1),
      m(['a', 'b'], ['c', 'd'], [
        [6, 2],
      ], day: day),
    ]).lastDetail['a']!.rematch;
    expect(rematchAt(30), 0.75);
    expect(rematchAt(31), 1);
  });

  test(
    'fenêtre glissante : seuls les matchs des 30 derniers jours comptent',
    () {
      final elo = computeElo([
        for (final day in [1, 20, 40])
          m(['a', 'b'], ['c', 'd'], [
            [6, 2],
          ], day: day),
      ]);
      // Le 1er match (jour 1) est sorti de la fenêtre, pas celui du jour 20.
      expect(elo.lastDetail['a']!.rematch, 0.75);
    },
  );

  test('égalité à forces égales : personne ne bouge', () {
    final elo = computeElo([
      m(['a', 'b'], ['c', 'd'], [
        [6, 4],
        [4, 6],
      ]),
    ]);
    expect(elo.ratings['a'], eloStart);
    expect(elo.lastDetail['a']!.score, 0.5);
  });

  test('égalité contre plus fort : le moins bien classé gagne des points', () {
    final elo = computeElo([
      m(['a', 'b'], ['x', 'y'], [
        [6, 0],
      ], day: 1),
      m(['a', 'b'], ['c', 'd'], [
        [6, 4],
        [4, 6],
      ], day: 2),
    ]);
    final h = elo.history['c']!;
    expect(h[1] - h[0], greaterThan(0));
  });

  test('score : la part de jeux du vainqueur, même s\'il en a moins', () {
    // Gagné aux sets (2-1) avec 14 jeux contre 18 : plancher ×0,5.
    final win = m(['a', 'b'], ['c', 'd'], [
      [7, 6],
      [7, 6],
      [0, 6],
    ]);
    expect(win.match.result, 1);
    expect(eloScoreFactor(win.match), 0.5);
  });
}
