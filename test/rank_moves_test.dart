import 'package:flutter_test/flutter_test.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/stats.dart';

/// Un match de la session [session], le [day] janvier.
DatedMatch g(String session, int day, List<String> a, List<String> b) =>
    DatedMatch(
      DateTime(2026, 1, day),
      '',
      PadelMatch(teamA: a, teamB: b, sets: [SetScore(6, 2)]),
      sessionId: session,
    );

void main() {
  test('places gagnées ou perdues à la dernière session', () {
    final ms = [
      g('s1', 1, ['a', 'b'], ['c', 'd']),
      g('s1', 1, ['a', 'b'], ['c', 'd']),
      // Dernière session, deux matchs : c + d passent devant.
      g('s2', 2, ['c', 'd'], ['a', 'b']),
      g('s2', 2, ['c', 'd'], ['a', 'b']),
      g('s2', 2, ['c', 'd'], ['a', 'b']),
    ];
    final before = computeElo(ms.sublist(0, 2)).ranking;
    final now = computeElo(ms).ranking;
    expect(before.take(2).toSet(), {'a', 'b'});
    expect(now.take(2).toSet(), {'c', 'd'});
    final moves = rankMoves(ms);
    for (final id in ['a', 'b', 'c', 'd']) {
      expect(moves[id], before.indexOf(id) - now.indexOf(id), reason: id);
    }
    expect(moves['c']!, greaterThan(0));
    expect(moves['a']!, lessThan(0));
  });

  test('0 si inchangé, absent pour un joueur classé à la dernière session', () {
    final ms = [
      g('s1', 1, ['a', 'b'], ['c', 'd']),
      g('s2', 2, ['a', 'b'], ['e', 'f']),
    ];
    final moves = rankMoves(ms);
    expect(moves['a'], 0);
    expect(moves.containsKey('e'), isFalse);
    expect(moves.containsKey('f'), isFalse);
  });

  test('une seule session ou aucun match : pas d\'évolution', () {
    expect(
      rankMoves([
        g('s1', 1, ['a', 'b'], ['c', 'd']),
        g('s1', 1, ['a', 'b'], ['c', 'd']),
      ]),
      isEmpty,
    );
    expect(rankMoves(const []), isEmpty);
  });

  test('sans id de session : même date et même lieu = même session', () {
    final ms = [
      g('', 1, ['a', 'b'], ['c', 'd']),
      g('', 2, ['c', 'd'], ['a', 'b']),
      g('', 2, ['c', 'd'], ['a', 'b']),
    ];
    final before = computeElo(ms.sublist(0, 1)).ranking;
    final now = computeElo(ms).ranking;
    expect(rankMoves(ms)['a'], before.indexOf('a') - now.indexOf('a'));
  });
}
