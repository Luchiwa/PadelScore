import 'package:flutter_test/flutter_test.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/pairings.dart';

PadelMatch match(List<String> a, List<String> b, [List<int>? set]) =>
    PadelMatch(
      teamA: a,
      teamB: b,
      sets: [SetScore(set?[0] ?? 0, set?[1] ?? 0)],
    );

const four = ['luc', 'jeremy', 'kylian', 'quentin'];

Session old({List<PadelMatch>? matches, List<String> players = four}) =>
    Session(
      id: 'old',
      date: DateTime(2026, 12, 12, 20, 30),
      placeName: 'Le Hangar',
      placeAddress: '1 rue du Port',
      playerIds: [...players],
      gamesPerSet: 9,
      matches:
          matches ??
          [
            match(['luc', 'kylian'], ['jeremy', 'quentin'], [6, 4]),
            match(['luc', 'jeremy'], ['kylian', 'quentin'], [3, 6]),
          ],
    );

void main() {
  group('rejouer une session', () {
    final now = DateTime(2026, 12, 14, 9, 5);

    test(
      'copie joueurs, lieu et format ; date du jour à l\'ancienne heure',
      () {
        final s = replaySession(
          old(),
          id: 'new',
          now: now,
          knownPlayers: four.toSet(),
        );
        expect(s.id, 'new');
        expect(s.playerIds, four);
        expect(s.placeName, 'Le Hangar');
        expect(s.placeAddress, '1 rue du Port');
        expect(s.gamesPerSet, 9);
        expect(s.date, DateTime(2026, 12, 14, 20, 30));
        expect(s.sharedBy, isNull);
      },
    );

    test('le match 1 reprend les paires du dernier match, scores vides', () {
      final s = replaySession(
        old(),
        id: 'new',
        now: now,
        knownPlayers: four.toSet(),
      );
      expect(s.matches, hasLength(1));
      expect(s.matches.single.teamA, ['luc', 'jeremy']);
      expect(s.matches.single.teamB, ['kylian', 'quentin']);
      expect(s.matches.single.sets, hasLength(1));
      expect(s.matches.single.gamesA + s.matches.single.gamesB, 0);
    });

    test('ne touche pas à la session d\'origine', () {
      final o = old();
      final s = replaySession(
        o,
        id: 'new',
        now: now,
        knownPlayers: four.toSet(),
      );
      s.playerIds.add('x');
      s.matches.single.teamA.add('x');
      expect(o.playerIds, four);
      expect(o.matches.last.teamA, ['luc', 'jeremy']);
      expect(o.matches.last.sets.single.a, 3);
    });

    test('un joueur supprimé est retiré, et le match incomplet tombe', () {
      final s = replaySession(
        old(),
        id: 'new',
        now: now,
        knownPlayers: {'luc', 'jeremy', 'kylian'},
      );
      expect(s.playerIds, ['luc', 'jeremy', 'kylian']);
      expect(s.matches, isEmpty);
    });

    test('un joueur supprimé hors du dernier match : le match reste', () {
      final s = replaySession(
        old(
          matches: [
            match(['luc'], ['kylian'], [6, 1]),
          ],
        ),
        id: 'new',
        now: now,
        knownPlayers: {'luc', 'jeremy', 'kylian'},
      );
      expect(s.playerIds, ['luc', 'jeremy', 'kylian']);
      expect(s.matches.single.teamA, ['luc']);
      expect(s.matches.single.teamB, ['kylian']);
    });

    test('sans match dans l\'ancienne session : aucun match', () {
      final s = replaySession(
        old(matches: []),
        id: 'new',
        now: now,
        knownPlayers: four.toSet(),
      );
      expect(s.matches, isEmpty);
    });
  });

  test('revanche : mêmes équipes, un set vide', () {
    final m = match(['luc', 'jeremy'], ['kylian', 'quentin'], [6, 2]);
    final r = rematch(m);
    expect(r.teamA, ['luc', 'jeremy']);
    expect(r.teamB, ['kylian', 'quentin']);
    expect(r.sets, hasLength(1));
    expect(r.gamesA + r.gamesB, 0);
    r.teamA.add('x');
    expect(m.teamA, ['luc', 'jeremy']);
  });

  group('inverser les paires', () {
    test('parcourt les 3 combinaisons puis revient au départ', () {
      var m = match(['luc', 'jeremy'], ['kylian', 'quentin']);
      final seen = <String>[];
      for (var i = 0; i < 3; i++) {
        final p = swapPairs(four, m)!;
        seen.add('${p.a.join('+')} / ${p.b.join('+')}');
        m = match(p.a, p.b);
      }
      expect(seen, [
        'luc+kylian / jeremy+quentin',
        'luc+quentin / jeremy+kylian',
        'luc+jeremy / kylian+quentin',
      ]);
    });

    test('le 1er joueur garde son côté', () {
      final p = swapPairs(
        four,
        match(['kylian', 'quentin'], ['luc', 'jeremy']),
      )!;
      expect(p.b, ['luc', 'kylian']);
      expect(p.a, ['jeremy', 'quentin']);
    });

    test('match incomplet : première combinaison', () {
      final p = swapPairs(four, match(['luc'], ['kylian']))!;
      expect(p.a, ['luc', 'jeremy']);
      expect(p.b, ['kylian', 'quentin']);
    });

    test('sans objet hors double à 4', () {
      expect(swapPairs(['luc', 'kylian'], match(['luc'], ['kylian'])), isNull);
    });
  });

  group('autres paires', () {
    test('une combinaison pas encore jouée', () {
      final p = otherPairs(four, [
        match(['luc', 'jeremy'], ['kylian', 'quentin']),
        match(['luc', 'quentin'], ['jeremy', 'kylian']),
      ]);
      expect(p.a, ['luc', 'kylian']);
      expect(p.b, ['jeremy', 'quentin']);
    });

    test('les 3 jouées : la suivante après le dernier match', () {
      final p = otherPairs(four, [
        match(['luc', 'kylian'], ['jeremy', 'quentin']),
        match(['luc', 'quentin'], ['jeremy', 'kylian']),
        match(['luc', 'jeremy'], ['kylian', 'quentin']),
      ]);
      expect(p.a, ['luc', 'kylian']);
      expect(p.b, ['jeremy', 'quentin']);
    });

    test('équipe incohérente (joueur en double) : pas de plantage', () {
      final p = swapPairs(four, match(['luc', 'luc'], ['kylian', 'quentin']))!;
      expect(p.a, ['luc', 'jeremy']);
    });

    test('aucun match : la première combinaison', () {
      final p = otherPairs(four, []);
      expect(p.a, ['luc', 'jeremy']);
      expect(p.b, ['kylian', 'quentin']);
    });

    test('simple à 2 et 3 joueurs : rotation inchangée', () {
      final two = otherPairs(['a', 'b'], []);
      expect(
        [two.a, two.b],
        [
          ['a'],
          ['b'],
        ],
      );
      final three = otherPairs(
        ['a', 'b', 'c'],
        [
          match(['a'], ['b']),
        ],
      );
      expect(
        [three.a, three.b],
        [
          ['b'],
          ['c'],
        ],
      );
    });
  });
}
