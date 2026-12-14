import 'package:flutter_test/flutter_test.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/sharing.dart';

void main() {
  group('mergeRemote', () {
    List<String> merge(
      List<String> local,
      List<String> remote, {
      Set<String> dirty = const {},
      Set<String> tombstones = const {},
    }) {
      // Les éléments sont des chaînes « id=valeur ».
      final list = [...local];
      mergeRemote<String>(
        prefix: 's',
        local: list,
        remote: {for (final r in remote) r.split('=').first: r},
        idOf: (x) => x.split('=').first,
        dirty: dirty,
        tombstones: tombstones,
      );
      return list..sort();
    }

    test('nouveau téléphone : tout ce qui est sur le compte arrive', () {
      expect(merge([], ['a=1', 'b=1']), ['a=1', 'b=1']);
    });

    test('première connexion : le local en attente d\'envoi est gardé', () {
      expect(merge(['a=1'], [], dirty: {'s:a'}), ['a=1']);
    });

    test('supprimé sur un autre appareil : enlevé ici', () {
      expect(merge(['a=1', 'b=1'], ['a=1']), ['a=1']);
    });

    test('supprimé ici, pas encore propagé : ne revient pas', () {
      expect(merge([], ['a=1'], tombstones: {'s:a'}), isEmpty);
    });

    test('modifié des deux côtés : la version locale en attente gagne', () {
      expect(merge(['a=local'], ['a=compte'], dirty: {'s:a'}), ['a=local']);
      expect(merge(['a=local'], ['a=compte']), ['a=compte']);
    });
  });

  group('sessions partagées', () {
    // Alex (compte « alex ») a saisi : lui-même, Tom (rattaché à moi),
    // Karim (rattaché au compte « karim ») et Sarah (simplement saisie).
    final mapId = playerMapper(
      myUserId: 'tom',
      myMeId: 'moi',
      ownerId: 'alex',
      ownerMePlayerId: 'a-alex',
      ownerPlayers: [
        Player(id: 'a-alex', name: 'Alex'),
        Player(
          id: 'a-tom',
          name: 'Tom',
          linkedUserId: 'tom',
          linkStatus: 'accepted',
        ),
        Player(
          id: 'a-karim',
          name: 'Karim',
          linkedUserId: 'karim',
          linkStatus: 'accepted',
        ),
        Player(id: 'a-sarah', name: 'Sarah'),
      ],
      myPlayers: [
        Player(id: 'moi', name: 'Tom'),
        Player(
          id: 'mon-alex',
          name: 'Alex',
          linkedUserId: 'alex',
          linkStatus: 'accepted',
        ),
        // Demande en attente : pas encore une correspondance sûre.
        Player(
          id: 'mon-karim',
          name: 'Karim',
          linkedUserId: 'karim',
          linkStatus: 'pending',
        ),
      ],
    );

    test('les joueurs de l\'ami sont traduits vers les miens', () {
      expect(mapId('a-tom'), 'moi');
      expect(mapId('a-alex'), 'mon-alex');
      expect(mapId('a-karim'), 'alex:a-karim');
      expect(mapId('a-sarah'), 'alex:a-sarah');
    });

    test('la session copiée garde scores et date, en lecture seule', () {
      final source = Session(
        id: 's1',
        date: DateTime(2026, 11, 21, 10, 30),
        placeName: 'Club',
        playerIds: ['a-alex', 'a-tom', 'a-karim', 'a-sarah'],
        matches: [
          PadelMatch(
            teamA: ['a-alex', 'a-karim'],
            teamB: ['a-tom', 'a-sarah'],
            sets: [SetScore(4, 6)],
          ),
        ],
      );
      final s = mapSharedSession(
        source,
        ownerId: 'alex',
        ownerName: 'Alex',
        mapId: mapId,
      );
      expect(s.id, 'alex:s1');
      expect(s.sharedBy, 'Alex');
      expect(s.matches.single.teamB, ['moi', 'alex:a-sarah']);
      expect(s.matches.single.result, -1);
      // Aller-retour par le stockage local.
      expect(Session.fromJson(s.toJson()).sharedBy, 'Alex');

      Session on(int day) => Session(
        id: 'x',
        date: DateTime(2026, 11, day),
        playerIds: [],
        matches: [],
      );
      expect(sameDayAsAny(s, [on(20), on(21)]), isTrue);
      expect(sameDayAsAny(s, [on(20)]), isFalse);
    });
  });

  group('changement de compte', () {
    test('jamais synchronisé, même compte, autre compte', () {
      expect(accountChange(null, 'u1'), AccountChange.guest);
      expect(accountChange('u1', 'u1'), AccountChange.same);
      expect(accountChange('u1', 'u2'), AccountChange.other);
    });

    test('le « moi » du téléphone est remplacé par celui du compte', () {
      final sessions = [
        Session(
          id: 's1',
          date: DateTime(2026, 12, 1),
          playerIds: ['vieux-moi', 'karim'],
          matches: [
            PadelMatch(
              teamA: ['vieux-moi'],
              teamB: ['karim'],
              sets: [SetScore(6, 2)],
            ),
          ],
        ),
        Session(
          id: 's2',
          date: DateTime(2026, 12, 2),
          playerIds: ['karim', 'hugo'],
          matches: [],
        ),
      ];
      final leagues = [
        League(id: 'l1', name: 'Amis', playerIds: ['vieux-moi', 'karim']),
      ];
      final changed = replacePlayer(
        'vieux-moi',
        'moi-du-compte',
        sessions: sessions,
        leagues: leagues,
      );
      expect(changed, {'s:s1', 'l:l1'});
      expect(sessions[0].playerIds, ['moi-du-compte', 'karim']);
      expect(sessions[0].matches.single.teamA, ['moi-du-compte']);
      expect(leagues.single.playerIds, ['moi-du-compte', 'karim']);
      expect(sessions[1].playerIds, ['karim', 'hugo']);
    });
  });

  group('envoi', () {
    test('au départ, les clés quittent l\'attente', () {
      final dirty = {'s:a', 's:b'};
      final tombstones = {'s:c'};
      final outbox = Outbox.take(dirty, tombstones);
      expect(outbox.pushed, {'s:a', 's:b'});
      expect(outbox.dead, {'s:c'});
      // Une modification pendant l'envoi y revient donc d'elle-même, et un
      // envoi réussi n'a plus rien à retirer.
      expect(dirty, isEmpty);
      expect(tombstones, isEmpty);
    });

    test('échec : tout repart, sauf ce qui a changé de camp entre-temps', () {
      final dirty = {'s:a', 's:b'};
      final tombstones = {'s:c', 's:d'};
      final outbox = Outbox.take(dirty, tombstones);
      tombstones.add('s:b'); // « b » supprimée pendant l'envoi
      dirty.add('s:d'); // « d » recréée pendant l'envoi
      outbox.restore();
      expect(dirty, {'s:a', 's:d'});
      expect(tombstones, {'s:b', 's:c'});
    });
  });
}
