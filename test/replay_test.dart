import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/screens/session_form.dart';
import 'package:padel_score/screens/sessions.dart';
import 'package:padel_score/store.dart';
import 'package:padel_score/theme.dart';

void main() {
  late AppStore store;
  late Map<String, String> id;

  setUpAll(() => initializeDateFormatting('fr_FR'));

  setUp(() {
    store = AppStore();
    id = {
      for (final n in ['Luc', 'Jérémy', 'Kylian', 'Quentin'])
        n: store.addPlayer(n).id,
    };
    store.saveSession(
      Session(
        id: 's1',
        date: DateTime(2026, 12, 12, 20, 30),
        placeName: 'Le Hangar',
        playerIds: [for (final n in id.keys) id[n]!],
        matches: [
          PadelMatch(
            teamA: [id['Luc']!, id['Jérémy']!],
            teamB: [id['Kylian']!, id['Quentin']!],
            sets: [SetScore(3, 6)],
          ),
        ],
      ),
    );
  });

  Future<void> pump(WidgetTester t, Widget screen) async {
    t.view.physicalSize = const Size(1200, 6000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: ListenableBuilder(
          listenable: store,
          builder: (_, _) => Scaffold(body: screen),
        ),
      ),
    );
  }

  /// Équipe 1 affichée sur la carte du match [n] (à partir de 0).
  String teamA(WidgetTester t, int n) {
    final texts = t
        .widgetList<Text>(find.byType(Text))
        .map((w) => w.textSpan?.toPlainText() ?? w.data ?? '')
        .where((s) => s.contains(' + '))
        .toList();
    return texts[n * 2];
  }

  testWidgets('Rejouer ouvre une nouvelle session pré-remplie', (t) async {
    await pump(t, SessionsScreen(store: store));
    await t.tap(find.text('↻ Rejouer'));
    await t.pumpAndSettle();

    expect(find.text('Nouvelle session'), findsOneWidget);
    expect(find.textContaining('Comme le sam. 12 déc.'), findsOneWidget);
    expect(find.text('JOUEURS · 4 SÉLECTIONNÉ(S)'), findsOneWidget);
    expect(find.text('Match 1'), findsOneWidget);
    expect(find.text('Match 2'), findsNothing);
    expect(teamA(t, 0), 'Luc + Jérémy');
  });

  testWidgets(
    'rejouer puis enregistrer : une 2e session, l\'originale intacte',
    (t) async {
      await pump(t, SessionsScreen(store: store));
      await t.tap(find.text('↻ Rejouer'));
      await t.pumpAndSettle();
      await t.tap(find.byType(TextField).last);
      await t.pump();
      t.testTextInput.enterText('6');
      await t.pump();
      await t.tap(find.text('Enregistrer la session'));
      await t.pumpAndSettle();

      expect(store.sessions, hasLength(2));
      final original = store.sessions.firstWhere((x) => x.id == 's1');
      expect(original.date, DateTime(2026, 12, 12, 20, 30));
      expect(original.matches.single.sets.single.a, 3);
    },
  );

  testWidgets('pas de Rejouer sur une session saisie par un ami', (t) async {
    store.ownSessions.clear();
    store.shared = [
      Session(
        id: 'ami:s9',
        date: DateTime(2026, 12, 10),
        playerIds: [id['Luc']!, id['Kylian']!],
        matches: [
          PadelMatch(
            teamA: [id['Luc']!],
            teamB: [id['Kylian']!],
            sets: [SetScore(6, 1)],
          ),
        ],
        sharedBy: 'Kylian',
      ),
    ];
    await t.runAsync(store.commit);
    await pump(t, SessionsScreen(store: store));
    expect(find.text('Saisie par Kylian'), findsOneWidget);
    expect(find.text('↻ Rejouer'), findsNothing);
  });

  testWidgets('Revanche, Autres paires et Inverser les paires', (t) async {
    await pump(
      t,
      SessionFormScreen(store: store, replayOf: store.sessions.single),
    );

    await t.tap(find.text('↻ Revanche'));
    await t.pump();
    expect(find.text('Match 2'), findsOneWidget);
    expect(teamA(t, 1), 'Luc + Jérémy');

    await t.tap(find.text('⇄ Autres paires'));
    await t.pump();
    expect(teamA(t, 2), 'Luc + Kylian');

    await t.tap(find.text('⇄ Inverser les paires').first);
    await t.pump();
    expect(teamA(t, 0), 'Luc + Kylian');
  });

  testWidgets('pas de bouton Inverser à 2 joueurs', (t) async {
    await pump(t, SessionFormScreen(store: store));
    await t.tap(find.text('Kylian'));
    await t.pump();
    await t.tap(find.text('+ Ajouter un match'));
    await t.pump();
    expect(find.text('Match 1'), findsOneWidget);
    expect(find.text('⇄ Inverser les paires'), findsNothing);
  });
}
