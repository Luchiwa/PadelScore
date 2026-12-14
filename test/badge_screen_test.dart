import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/screens/score_box.dart';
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
      for (final n in ['Jérémy', 'Kylian', 'Quentin']) n: store.addPlayer(n).id,
    };
  });

  Future<void> pump(WidgetTester t, Widget home) async {
    t.view.physicalSize = const Size(1200, 8000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: ListenableBuilder(
          listenable: store,
          builder: (_, _) => Scaffold(body: home),
        ),
      ),
    );
  }

  /// Remontada le 1er novembre 2026 à [hour] h : Luc + Jérémy perdent le
  /// 1er set.
  void remontada({int hour = 19}) => store.saveSession(
    Session(
      id: 's1',
      date: DateTime(2026, 11, 1, hour),
      playerIds: [for (final n in id.keys) id[n]!],
      matches: [
        PadelMatch(
          teamA: [id['Luc']!, id['Jérémy']!],
          teamB: [id['Kylian']!, id['Quentin']!],
          sets: [SetScore(3, 6), SetScore(6, 4), SetScore(6, 4)],
        ),
      ],
    ),
  );

  testWidgets('Stats : compteur, fiche débloquée et fiche à faire', (t) async {
    remontada();
    await pump(t, StatsScreen(store: store));

    // 1re victoire et Remontada.
    expect(find.textContaining('/ 28'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && w.textSpan?.toPlainText() == '2 / 28',
      ),
      findsOneWidget,
    );

    await t.tap(find.text('Remontada'));
    await t.pumpAndSettle();
    expect(find.text('DÉBLOQUÉ LE DIM. 1 NOV.'), findsOneWidget);
    expect(find.text('Luc + Jérémy contre Kylian + Quentin'), findsOneWidget);
    await t.tap(find.text('Compris'));
    await t.pumpAndSettle();

    await t.tap(find.text('Fidèle'));
    await t.pumpAndSettle();
    expect(find.text('Avec Jérémy'), findsOneWidget);
    expect(find.text('1 / 10'), findsOneWidget);
  });

  testWidgets('les badges ne dépendent ni de la période ni de la ligue', (
    t,
  ) async {
    remontada();
    // Ligue sans Jérémy : la remontada n'y compte pas.
    store.saveLeague(
      League(
        id: 'l',
        name: 'Boulanger',
        playerIds: [id['Luc']!, id['Kylian']!, id['Quentin']!],
      ),
    );
    await pump(t, StatsScreen(store: store));
    final count = find.byWidgetPredicate(
      (w) => w is Text && w.textSpan?.toPlainText() == '2 / 28',
    );
    await t.tap(find.text('30 jours'));
    await t.pumpAndSettle();
    expect(count, findsOneWidget);
    await t.tap(find.text('Boulanger'));
    await t.pumpAndSettle();
    expect(count, findsOneWidget);
  });

  Future<void> saveSingle(WidgetTester t, String score) async {
    await t.tap(find.text('Nouvelle session'));
    await t.pumpAndSettle();
    await t.tap(find.text('Kylian'));
    await t.pump();
    await t.tap(find.text('+ Ajouter un match'));
    await t.pump();
    await t.tap(
      find
          .descendant(
            of: find.byType(ScoreBox),
            matching: find.byType(TextField),
          )
          .first,
    );
    await t.pump();
    t.testTextInput.enterText(score);
    await t.pump();
    await t.tap(find.text('Enregistrer la session'));
    await t.pumpAndSettle();
  }

  Widget launcher() => Builder(
    builder: (context) => TextButton(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => SessionFormScreen(store: store)),
      ),
      child: const Text('Nouvelle session'),
    ),
  );

  testWidgets('annonce des nouveaux badges après l\'enregistrement', (t) async {
    await pump(t, launcher());
    await saveSingle(t, '6');

    expect(store.sessions, hasLength(1));
    // 6-0 : 1re victoire et Roue de vélo (plus Oiseau de nuit après 21 h :
    // la session est datée de maintenant).
    expect(find.textContaining('NOUVEAUX BADGES'), findsOneWidget);
    expect(find.text('1re victoire'), findsOneWidget);
    expect(find.text('Roue de vélo'), findsOneWidget);
    await t.tap(find.text('Super'));
    await t.pumpAndSettle();
    expect(find.textContaining('NOUVEAU'), findsNothing);
  });

  testWidgets('pas d\'annonce quand rien n\'est débloqué', (t) async {
    remontada(hour: 21); // Oiseau de nuit déjà obtenu.
    await pump(t, launcher());
    await saveSingle(t, '2'); // 2-0 : ni nouvelle victoire ni roue de vélo.
    expect(store.sessions, hasLength(2));
    expect(find.textContaining('NOUVEAU'), findsNothing);
  });
}
