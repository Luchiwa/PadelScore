import 'package:flutter_test/flutter_test.dart';
import 'package:padel_score/levels.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/sharing.dart';

void main() {
  group('grille des niveaux', () {
    test('chaque niveau de 1 à 10 tombe dans une seule catégorie', () {
      for (var n = 1; n <= 10; n++) {
        expect(
          kLevelGrid.where((c) => n >= c.min && n <= c.max).length,
          1,
          reason: 'niveau $n',
        );
        final c = levelCategory(n);
        expect(c != null && n >= c.min && n <= c.max, isTrue, reason: '$n');
      }
      expect(levelCategory(0), isNull);
      expect(levelCategory(11), isNull);
    });

    test('5 est Confirmé, 8 Expert, 10 Élite', () {
      expect(levelCategory(5)!.name, 'Confirmé');
      expect(levelCategory(8)!.name, 'Expert');
      expect(levelCategory(10)!.name, 'Élite');
    });
  });

  group('niveau d’un joueur', () {
    final players = [
      Player(id: 'moi', name: 'Alex'),
      Player(
        id: 'tom',
        name: 'Tom',
        linkedUserId: 'u-tom',
        linkStatus: 'accepted',
      ),
      Player(
        id: 'julie',
        name: 'Julie',
        linkedUserId: 'u-julie',
        linkStatus: 'pending',
      ),
      Player(id: 'hugo', name: 'Hugo'),
    ];
    int? of(String id) => playerLevel(
      id,
      meId: 'moi',
      myLevel: 4,
      players: players,
      friendLevels: {'u-tom': 5, 'u-julie': 3},
    );

    test('moi : mon niveau', () => expect(of('moi'), 4));
    test('joueur rattaché à un ami : son niveau', () => expect(of('tom'), 5));
    test('rattachement en attente : aucun', () => expect(of('julie'), isNull));
    test('joueur sans compte : aucun', () => expect(of('hugo'), isNull));
  });
}
