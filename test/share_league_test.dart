import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/screens/ranking.dart';
import 'package:padel_score/screens/share_league.dart';
import 'package:padel_score/stats.dart';
import 'package:padel_score/store.dart';
import 'package:padel_score/theme.dart';

void main() {
  late AppStore store;
  late Map<String, String> id;

  setUpAll(() => initializeDateFormatting('fr_FR'));

  setUp(() {
    store = AppStore();
    id = {
      for (final n in ['Alex', 'Karim', 'Hugo', 'Inès'])
        n: store.addPlayer(n).id,
    };
  });

  PadelMatch m(List<String> a, List<String> b, int ga, int gb) => PadelMatch(
    teamA: [for (final n in a) id[n]!],
    teamB: [for (final n in b) id[n]!],
    sets: [SetScore(ga, gb)],
  );

  void session(String sid, int day, List<PadelMatch> matches) =>
      store.saveSession(
        Session(
          id: sid,
          date: DateTime(2026, 11, day),
          playerIds: id.values.toList(),
          matches: matches,
        ),
      );

  Future<void> pump(WidgetTester t, Widget screen) async {
    t.view.physicalSize = const Size(1200, 4000);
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

  Finder inCard(Finder f) =>
      find.descendant(of: find.byType(LeagueCard), matching: f);

  testWidgets('ligue : aperçu avec podium, évolution et meilleure paire', (
    t,
  ) async {
    session('s1', 1, [
      for (var i = 0; i < 3; i++) m(['Alex', 'Karim'], ['Hugo', 'Inès'], 6, 2),
    ]);
    // Dernière session : Hugo + Inès gagnent et passent devant.
    session('s2', 2, [
      for (var i = 0; i < 3; i++) m(['Hugo', 'Inès'], ['Alex', 'Karim'], 6, 0),
    ]);
    store.saveLeague(
      League(id: 'l', name: 'Boulanger', playerIds: id.values.toList()),
    );
    await pump(t, RankingScreen(store: store));

    // Pas de bouton sur « Global ».
    expect(find.byTooltip('Partager le classement'), findsNothing);
    await t.tap(find.text('Boulanger'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Partager le classement'));
    await t.pumpAndSettle();

    expect(inCard(find.text('Ligue Boulanger')), findsOneWidget);
    expect(
      inCard(find.textContaining(RegExp(r'^Classement au .* · 6 matchs$'))),
      findsOneWidget,
    );
    // Podium : les 3 premiers avec leur rang, le 4e en liste.
    for (final r in ['1', '2', '3', '4']) {
      expect(inCard(find.text(r)), findsOneWidget, reason: r);
    }
    final podium = find.byKey(const Key('podium'));
    for (final r in ['1', '2', '3']) {
      expect(
        find.descendant(of: podium, matching: find.text(r)),
        findsOneWidget,
      );
    }
    expect(find.descendant(of: podium, matching: find.text('4')), findsNothing);
    final moves = rankMoves(
      leagueMatches(flattenMatches(store.sessions), id.values),
    );
    expect(moves[id['Hugo']], greaterThan(0));
    expect(inCard(find.text('▲${moves[id['Hugo']]}')), findsWidgets);
    expect(inCard(find.text('▼${-moves[id['Alex']]!}')), findsWidgets);
    expect(inCard(find.textContaining('dernière session')), findsOneWidget);
    expect(inCard(find.text('MEILLEURE PAIRE')), findsOneWidget);
    expect(find.text('Partager l\'image'), findsOneWidget);
  });

  testWidgets('2 joueurs, une session : liste sans podium ni flèches', (
    t,
  ) async {
    session('s1', 1, [
      m(['Alex'], ['Karim'], 6, 2),
    ]);
    final league = League(
      id: 'l',
      name: 'Duo',
      playerIds: [id['Alex']!, id['Karim']!],
    );
    final matches = leagueMatches(
      flattenMatches(store.sessions),
      league.playerIds,
    );
    await pump(
      t,
      LeagueCard(
        store: store,
        league: league,
        matches: matches,
        elo: computeElo(matches),
        bestPair: null,
        date: DateTime(2026, 12, 14),
      ),
    );
    expect(
      find.text('Classement au 14 décembre 2026 · 1 match'),
      findsOneWidget,
    );
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('3'), findsNothing);
    expect(find.byKey(const Key('podium')), findsNothing);
    expect(find.textContaining('dernière session'), findsNothing);
    expect(find.textContaining('▲'), findsNothing);
    expect(find.text('MEILLEURE PAIRE'), findsNothing);
  });

  testWidgets('3 joueurs : podium ; place inchangée : =', (t) async {
    session('s1', 1, [
      m(['Alex'], ['Karim'], 6, 0),
      m(['Karim'], ['Hugo'], 6, 0),
    ]);
    session('s2', 2, [
      m(['Alex'], ['Hugo'], 6, 4),
    ]);
    final league = League(
      id: 'l',
      name: 'Trio',
      playerIds: [id['Alex']!, id['Karim']!, id['Hugo']!],
    );
    final matches = leagueMatches(
      flattenMatches(store.sessions),
      league.playerIds,
    );
    expect(rankMoves(matches).values, everyElement(0));
    await pump(
      t,
      LeagueCard(
        store: store,
        league: league,
        matches: matches,
        elo: computeElo(matches),
        bestPair: null,
        date: DateTime(2026, 12, 14),
      ),
    );
    expect(find.byKey(const Key('podium')), findsOneWidget);
    expect(find.text('='), findsNWidgets(3));
  });

  testWidgets('ligue sans match : pas de bouton Partager', (t) async {
    store.saveLeague(
      League(id: 'l', name: 'Vide', playerIds: id.values.toList()),
    );
    await pump(t, RankingScreen(store: store));
    await t.tap(find.text('Vide'));
    await t.pumpAndSettle();
    expect(find.text('Ligue Vide'), findsOneWidget);
    expect(find.byTooltip('Partager le classement'), findsNothing);
  });
}
