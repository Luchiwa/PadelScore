import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/screens/session_form.dart';
import 'package:padel_score/screens/stats_screen.dart';
import 'package:padel_score/store.dart';
import 'package:padel_score/theme.dart';

void main() {
  late AppStore store;
  late Map<String, String> id;

  setUpAll(() => initializeDateFormatting('fr_FR'));

  setUp(() {
    store = AppStore();
    final me = store.addPlayer('Luc');
    store.setMe(me);
    id = {
      'Luc': me.id,
      for (final n in ['Jérémy', 'Kylian', 'Quentin', 'Bastien'])
        n: store.addPlayer(n).id,
    };
  });

  Future<void> pump(WidgetTester t) async {
    t.view.physicalSize = const Size(1200, 8000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: ListenableBuilder(
          listenable: store,
          builder: (_, _) => Scaffold(body: StatsScreen(store: store)),
        ),
      ),
    );
  }

  /// [n] défaites de [mine] contre Kylian + Quentin, une par jour de
  /// décembre à partir du [day].
  void losses(int n, List<String> mine, {int day = 1}) {
    for (var i = 0; i < n; i++) {
      store.saveSession(
        Session(
          id: 's${mine.join()}$i',
          date: DateTime(2026, 12, day + i, 19),
          placeName: 'Padel Attitude',
          playerIds: [
            for (final p in [...mine, 'Kylian', 'Quentin']) id[p]!,
          ],
          matches: [
            PadelMatch(
              teamA: [for (final p in mine) id[p]!],
              teamB: [id['Kylian']!, id['Quentin']!],
              sets: [SetScore(4 + i % 2, 6)],
            ),
          ],
        ),
      );
    }
  }

  testWidgets('carte bête noire, page face-à-face et revanche', (t) async {
    losses(3, ['Luc', 'Jérémy']);
    await pump(t);

    expect(find.text('DUO BÊTE NOIRE'), findsOneWidget);
    expect(find.text('avec Jérémy'), findsOneWidget);
    await t.tap(find.text('Kylian + Quentin'));
    await t.pumpAndSettle();

    expect(find.text('Face-à-face'), findsOneWidget);
    expect(find.text('Luc + Jérémy'), findsOneWidget);
    expect(find.text('0 / 3'), findsOneWidget);
    expect(find.textContaining('3 défaites de suite.'), findsOneWidget);
    expect(find.textContaining('Plus belle résistance : 5-6'), findsOneWidget);
    // La date abrégée finit déjà par un point : pas de « déc.. ».
    expect(find.textContaining('déc..'), findsNothing);
    expect(find.text('D'), findsNWidgets(3));

    // 3 défaites : des points Elo laissés.
    expect(find.text('Elo laissés'), findsOneWidget);

    await t.tap(find.text('Revanche'));
    await t.pumpAndSettle();
    // Le formulaire montre les 4 joueurs et un match 1 aux mêmes paires.
    final form = find.byType(SessionFormScreen);
    for (final n in ['Luc', 'Jérémy', 'Kylian', 'Quentin']) {
      expect(
        find.descendant(of: form, matching: find.textContaining(n)),
        findsWidgets,
        reason: n,
      );
    }
    expect(find.textContaining('mêmes joueurs'), findsOneWidget);
    expect(find.text('Match 1'), findsOneWidget);
  });

  testWidgets('un autre partenaire, une autre affiche', (t) async {
    losses(3, ['Luc', 'Jérémy']);
    losses(2, ['Luc', 'Bastien'], day: 10);
    await pump(t);

    await t.tap(find.text('Tous les face-à-face ›'));
    await t.pumpAndSettle();
    expect(find.text('Kylian + Quentin'), findsNWidgets(2));
    expect(find.text('avec Jérémy'), findsOneWidget);
    expect(find.text('avec Bastien'), findsOneWidget);
    expect(find.text('3 matchs · dernier le jeu. 3 déc.'), findsOneWidget);
  });

  testWidgets('moins de 3 matchs : pas de carte, une explication', (t) async {
    losses(2, ['Luc', 'Jérémy']);
    await pump(t);
    expect(find.textContaining('Pas encore de rivalité'), findsOneWidget);
    expect(find.text('DUO BÊTE NOIRE'), findsNothing);
    expect(find.text('Tous les face-à-face ›'), findsOneWidget);
  });

  testWidgets('les rivalités suivent le joueur choisi', (t) async {
    losses(3, ['Luc', 'Jérémy']);
    await pump(t);
    await t.tap(find.text('Luc').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Kylian').last);
    await t.pumpAndSettle();
    // Vu de Kylian : Luc + Jérémy est leur client préféré.
    expect(find.text('CLIENT PRÉFÉRÉ'), findsOneWidget);
    expect(find.text('Luc + Jérémy'), findsOneWidget);
    expect(find.text('avec Quentin'), findsOneWidget);
  });
}
