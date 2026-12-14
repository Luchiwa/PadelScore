import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/screens/ranking.dart';
import 'package:padel_score/screens/stats_screen.dart';
import 'package:padel_score/store.dart';
import 'package:padel_score/theme.dart';

void main() {
  late AppStore store;
  late Map<String, String> id;

  setUpAll(() => initializeDateFormatting('fr_FR'));

  setUp(() {
    store = AppStore();
    id = {
      for (final n in ['Alex', 'Karim', 'Hugo', 'Inès', 'Sarah'])
        n: store.addPlayer(n).id,
    };
    PadelMatch m(List<String> a, List<String> b, int ga, int gb) => PadelMatch(
      teamA: [for (final n in a) id[n]!],
      teamB: [for (final n in b) id[n]!],
      sets: [SetScore(ga, gb)],
    );
    store.saveSession(
      Session(
        id: 's1',
        date: DateTime(2026, 11, 1),
        playerIds: [id['Alex']!, id['Karim']!, id['Hugo']!, id['Inès']!],
        matches: [
          m(['Alex', 'Karim'], ['Hugo', 'Inès'], 6, 2),
        ],
      ),
    );
    // Session avec une invitée : hors ligue.
    store.saveSession(
      Session(
        id: 's2',
        date: DateTime(2026, 11, 2),
        playerIds: [id['Alex']!, id['Karim']!, id['Hugo']!, id['Sarah']!],
        matches: [
          m(['Alex', 'Sarah'], ['Hugo', 'Karim'], 3, 6),
        ],
      ),
    );
  });

  Future<void> pump(WidgetTester t, Widget screen) => t.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      home: ListenableBuilder(
        listenable: store,
        builder: (_, _) => Scaffold(body: screen),
      ),
    ),
  );

  testWidgets('créer une ligue puis voir son classement', (t) async {
    await pump(t, RankingScreen(store: store));
    expect(find.text('Sarah'), findsOneWidget);

    await t.tap(find.text('+ Ligue'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Collègues');
    for (final n in ['Karim', 'Hugo', 'Inès']) {
      await t.tap(find.text(n));
    }
    await t.pump();
    expect(find.textContaining('1 match déjà joué'), findsOneWidget);
    await t.dragUntilVisible(
      find.text('Créer la ligue'),
      find.byType(ListView).last,
      const Offset(0, -200),
    );
    await t.tap(find.text('Créer la ligue'));
    await t.pumpAndSettle();

    expect(store.leagues.single.playerIds.length, 4);
    expect(find.text('Ligue Collègues'), findsOneWidget);
    expect(find.text('4 joueurs · 1 match'), findsOneWidget);
    // L'invitée n'a joué aucun match de la ligue.
    expect(find.text('Sarah'), findsNothing);
    // Elo de ligue (1 victoire) distinct du global (1 victoire, 1 défaite).
    expect(find.textContaining('Ton Elo ici : 1020 · global : 1003'), findsOne);
    // La fiche « ? » détaille le dernier match de la ligue, pas du global.
    await t.tap(find.byTooltip('Comment sont calculés les points ?'));
    await t.pumpAndSettle();
    expect(find.textContaining('Gagné 6-2 contre Hugo + Inès'), findsOne);
    await t.ensureVisible(find.text('Compris'));
    await t.pumpAndSettle();
    await t.tap(find.text('Compris'));
    await t.pumpAndSettle();

    await t.tap(find.text('Global'));
    await t.pump();
    expect(find.text('Sarah'), findsOneWidget);
  });

  testWidgets('les stats se filtrent par ligue', (t) async {
    store.saveLeague(
      League(
        id: 'l1',
        name: 'Collègues',
        playerIds: [id['Alex']!, id['Karim']!, id['Hugo']!, id['Inès']!],
      ),
    );
    await pump(t, StatsScreen(store: store));
    expect(find.text('50 %'), findsWidgets);
    await t.tap(find.text('Collègues'));
    await t.pump();
    expect(find.text('100 %'), findsWidgets);
    expect(find.text('50 %'), findsNothing);
  });
}
