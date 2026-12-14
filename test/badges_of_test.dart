import 'package:flutter_test/flutter_test.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/screens/badge_sheet.dart';
import 'package:padel_score/store.dart';

void main() {
  test('Roi de la ligue : seulement dans une ligue d\'au moins 4 joueurs', () {
    final store = AppStore();
    final me = store.addPlayer('Luc');
    store.setMe(me);
    final x = store.addPlayer('Kylian').id;
    final y = store.addPlayer('Jérémy').id;
    final z = store.addPlayer('Quentin').id;
    for (var i = 0; i < 5; i++) {
      store.saveSession(
        Session(
          id: 's$i',
          date: DateTime(2026, 1, 1 + i),
          playerIds: [me.id, x],
          matches: [
            PadelMatch(teamA: [me.id], teamB: [x], sets: [SetScore(6, 2)]),
          ],
        ),
      );
    }
    final league = League(id: 'l', name: 'Trio', playerIds: [me.id, x, y]);
    store.saveLeague(league);
    bool king() => badgesOf(
      store,
      me.id,
    ).firstWhere((b) => b.id == 'league_king').unlocked;
    expect(king(), isFalse);

    league.playerIds.add(z);
    store.saveLeague(league);
    expect(king(), isTrue);
  });
}
