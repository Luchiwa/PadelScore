import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/store.dart';

void main() {
  late Directory dir;
  late File file;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('padelscore');
    file = File('${dir.path}/padelscore.json');
  });

  tearDown(() => dir.delete(recursive: true));

  Session session(String id, String playerId) => Session(
    id: id,
    date: DateTime(2026, 12, 1, 18, 30),
    placeName: 'Club',
    playerIds: [playerId],
    matches: [
      PadelMatch(
        teamA: [playerId],
        teamB: ['x'],
        sets: [SetScore(6, 3), SetScore(4, 6)],
      ),
    ],
  );

  Future<AppStore> reload() async {
    final s = AppStore(file: file);
    await s.load();
    return s;
  }

  test('la carte de récap fermée le reste après relance', () async {
    final store = AppStore(file: file);
    await store.load();
    store.recapDismissed = '2026-12';
    await store.commit();
    expect((await reload()).recapDismissed, '2026-12');
  });

  test('ce qui est enregistré se relit à l\'identique', () async {
    final store = AppStore(file: file);
    await store.load();
    final me = store.addPlayer('Tom');
    store.saveSession(session('s1', me.id));
    store.saveLeague(League(id: 'l1', name: 'Amis', playerIds: [me.id]));
    store.myLevel = 4;
    await store.commit();

    final back = await reload();
    expect(back.meId, me.id);
    expect(back.myLevel, 4);
    expect(back.players.single.name, 'Tom');
    final s = back.ownSessions.single;
    expect(s.date, DateTime(2026, 12, 1, 18, 30));
    expect(s.matches.single.sets.map((x) => [x.a, x.b]), [
      [6, 3],
      [4, 6],
    ]);
    expect(back.leagues.single.name, 'Amis');
    expect(back.dirty, {'p:${me.id}', 's:s1', 'l:l1'});
  });

  test('des enregistrements rapprochés gardent le dernier état', () async {
    final store = AppStore(file: file);
    await store.load();
    final me = store.addPlayer('Tom');
    for (var i = 0; i < 20; i++) {
      store.saveSession(session('s$i', me.id)); // sans attendre, comme l'UI
    }
    await store.commit();

    expect((await reload()).ownSessions.length, 20);
    expect(File('${file.path}.tmp').existsSync(), isFalse);
  });

  test('fichier abîmé : mis de côté, on repart de la copie', () async {
    final store = AppStore(file: file);
    await store.load();
    final me = store.addPlayer('Tom');
    await store.commit();
    store.saveSession(session('s1', me.id));
    await store.commit();
    // Coupure en pleine écriture du fichier principal.
    file.writeAsStringSync('{"players": [');

    final back = await reload();
    expect(back.players.single.name, 'Tom');
    final aside = dir.listSync().where((f) => f.path.contains('illisible'));
    expect(aside.length, 1);
    expect(File(aside.single.path).readAsStringSync(), '{"players": [');
  });

  test(
    'tout illisible : vide au démarrage, et rien n\'est jamais écrasé',
    () async {
      file.writeAsStringSync('pas du json');
      File('${file.path}.bak').writeAsStringSync('pas du json non plus');

      final back = await reload();
      expect(back.players, isEmpty);
      back.addPlayer('Tom');
      await back.commit();
      back.addPlayer('Karim');
      await back.commit();

      final aside = [
        for (final f in dir.listSync())
          if (f.path.contains('illisible')) File(f.path).readAsStringSync(),
      ];
      expect(aside, unorderedEquals(['pas du json', 'pas du json non plus']));
    },
  );

  test(
    'coupure entre les deux renommages : le temporaire complet sert',
    () async {
      final store = AppStore(file: file);
      await store.load();
      store.addPlayer('Tom');
      await store.commit();
      store.addPlayer('Karim');
      await store.commit();
      // État laissé par une coupure : principal renommé, temporaire complet.
      file.renameSync('${file.path}.tmp');

      expect((await reload()).players.length, 2);
    },
  );

  test('déconnexion : plus rien du compte sur le téléphone', () async {
    final store = AppStore(file: file);
    await store.load();
    store.addPlayer('Tom');
    await store.commit();
    store.addPlayer('Karim'); // crée le .bak
    store.syncUserId = 'u1';
    store.myLevel = 6;
    await store.commit();

    await store.clear();
    final back = await reload();
    expect(back.players, isEmpty);
    expect(back.syncUserId, isNull);
    expect(back.myLevel, isNull);
    expect(File('${file.path}.bak').existsSync(), isFalse);
    expect(dir.listSync().map((f) => f.uri.pathSegments.last), [
      'padelscore.json',
    ]);
  });
}
