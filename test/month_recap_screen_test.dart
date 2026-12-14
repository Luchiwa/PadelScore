import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/screens/home.dart';
import 'package:padel_score/screens/month_recap.dart';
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

  /// Luc + Jérémy contre Kylian + Quentin, le [day] du mois [month].
  void play(int month, int day, int a, int b, {int year = 2026}) =>
      store.saveSession(
        Session(
          id: 's$year$month$day',
          date: DateTime(year, month, day, 19),
          placeName: 'Padel Attitude',
          playerIds: id.values.toList(),
          matches: [
            PadelMatch(
              teamA: [id['Luc']!, id['Jérémy']!],
              teamB: [id['Kylian']!, id['Quentin']!],
              sets: [SetScore(a, b)],
            ),
          ],
        ),
      );

  Future<void> pump(WidgetTester t, Widget Function() screen) async {
    t.view.physicalSize = const Size(1200, 6000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: ListenableBuilder(
          listenable: store,
          builder: (_, _) => Scaffold(body: screen()),
        ),
      ),
    );
  }

  testWidgets('accueil : carte du mois, ouverture puis fermeture', (t) async {
    play(12, 2, 6, 1);
    play(12, 9, 3, 6);
    await pump(
      t,
      () =>
          HomeScreen(store: store, onSeeAll: () {}, now: DateTime(2027, 1, 3)),
    );
    expect(find.text('TON MOIS DE DÉCEMBRE'), findsOneWidget);
    expect(find.textContaining('2 matchs · 1 victoire · Elo'), findsOneWidget);

    await t.tap(find.text('TON MOIS DE DÉCEMBRE'));
    await t.pumpAndSettle();
    expect(find.byType(MonthRecapScreen), findsOneWidget);
    expect(find.text('Décembre 2026'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();

    await t.runAsync(() async {
      await t.tap(find.byTooltip('Fermer'));
      await t.pump();
    });
    await t.pump();
    expect(store.recapDismissed, '2026-12');
    expect(find.text('TON MOIS DE DÉCEMBRE'), findsNothing);
  });

  testWidgets('accueil : pas de carte après le 7', (t) async {
    play(12, 2, 6, 1);
    play(12, 9, 3, 6);
    await pump(
      t,
      () =>
          HomeScreen(store: store, onSeeAll: () {}, now: DateTime(2027, 1, 8)),
    );
    expect(find.text('TON MOIS DE DÉCEMBRE'), findsNothing);
  });

  testWidgets(
    'fiche : comparaison, duo, match, rivalité ; image sans rivalité',
    (t) async {
      play(12, 2, 6, 1);
      play(12, 9, 3, 6);
      play(1, 5, 6, 4, year: 2027);
      play(1, 12, 6, 3, year: 2027);
      play(1, 19, 6, 2, year: 2027);
      await pump(
        t,
        () => MonthRecapScreen(
          store: store,
          month: DateTime(2027, 1),
          now: DateTime(2027, 2, 2),
        ),
      );
      expect(find.text('Janvier 2027'), findsOneWidget);
      expect(find.text('▲ 1 vs déc.'), findsOneWidget);
      expect(find.text('▲ 2 vs déc.'), findsOneWidget);
      // Part des jeux : 9/16 en décembre, 18/27 en janvier.
      expect(find.text('▲ 10 pts vs déc.'), findsOneWidget);
      expect(find.text('TON DUO DU MOIS'), findsOneWidget);
      expect(find.text('Jérémy'), findsOneWidget);
      expect(find.text('TON MATCH DU MOIS'), findsOneWidget);
      expect(find.text('6-2'), findsOneWidget);
      expect(find.text('TA RIVALITÉ DU MOIS'), findsOneWidget);
      expect(find.textContaining('au total : 4 – 1'), findsOneWidget);

      await t.tap(find.text('Partager mon mois'));
      await t.pumpAndSettle();
      final card = find.byType(MonthCard);
      expect(
        find.descendant(of: card, matching: find.text('Mon mois de janvier')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.textContaining('Kylian')),
        findsNothing,
      );
    },
  );

  testWidgets('fiche : sans mois précédent ni badge, blocs masqués', (t) async {
    play(12, 2, 2, 6);
    play(12, 9, 3, 6);
    await pump(
      t,
      () => MonthRecapScreen(
        store: store,
        month: DateTime(2026, 12),
        now: DateTime(2026, 12, 15),
      ),
    );
    expect(find.text('Décembre 2026 · en cours'), findsOneWidget);
    expect(find.textContaining('vs nov.'), findsNothing);
    expect(find.text('DÉBLOQUÉS CE MOIS-CI'), findsNothing);
    expect(find.textContaining('défaite la plus serrée'), findsOneWidget);
  });

  testWidgets('fiche : les badges débloqués dans le mois', (t) async {
    play(12, 2, 6, 1);
    play(12, 9, 3, 6);
    await pump(
      t,
      () => MonthRecapScreen(
        store: store,
        month: DateTime(2026, 12),
        now: DateTime(2026, 12, 15),
      ),
    );
    expect(find.text('DÉBLOQUÉS CE MOIS-CI'), findsOneWidget);
  });

  testWidgets('fiche : que des défaites', (t) async {
    play(12, 2, 2, 6);
    play(12, 9, 3, 6);
    await pump(
      t,
      () => MonthRecapScreen(
        store: store,
        month: DateTime(2026, 12),
        now: DateTime(2026, 12, 15),
      ),
    );
    // Que des défaites : la plus serrée.
    expect(find.textContaining('défaite la plus serrée'), findsOneWidget);
  });

  Future<void> scrollTo(WidgetTester t, Finder f) =>
      t.scrollUntilVisible(f, 500, scrollable: find.byType(Scrollable).first);

  testWidgets('Stats : « Mes mois » ouvre la fiche', (t) async {
    play(11, 20, 6, 1);
    play(11, 21, 6, 1);
    play(12, 2, 6, 1);
    play(12, 9, 3, 6);
    await pump(t, () => StatsScreen(store: store, now: DateTime(2026, 12, 15)));
    // « Mes mois » est en bas de Stats.
    await scrollTo(t, find.text('Mes mois'));
    expect(find.text('Décembre 2026'), findsOneWidget);
    // Novembre : avant le premier récap.
    expect(find.text('Novembre 2026'), findsNothing);
    expect(find.textContaining('en cours · 2 matchs'), findsOneWidget);
    await t.tap(find.text('Décembre 2026'));
    await t.pumpAndSettle();
    expect(find.byType(MonthRecapScreen), findsOneWidget);
  });

  testWidgets('Stats : pas de « Mes mois » pour un autre joueur', (t) async {
    play(12, 2, 6, 1);
    play(12, 9, 3, 6);
    await pump(t, () => StatsScreen(store: store, now: DateTime(2026, 12, 15)));
    await t.tap(find.text('Luc').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Kylian').last);
    await t.pumpAndSettle();
    // Jusqu'en bas : les badges sont le dernier bloc.
    await scrollTo(t, find.text('Badges'));
    await t.drag(find.byType(Scrollable).first, const Offset(0, -4000));
    await t.pumpAndSettle();
    expect(find.text('Mes mois'), findsNothing);
  });
}
