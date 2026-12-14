import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/screens/elo_help.dart';
import 'package:padel_score/stats.dart';
import 'package:padel_score/store.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  Future<void> pump(WidgetTester t, AppStore store, EloDetail? last) async {
    t.view.physicalSize = const Size(400, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EloHelp(store: store, last: last),
        ),
      ),
    );
  }

  testWidgets('détaille le dernier match puis les 4 règles', (t) async {
    final store = AppStore();
    final luc = store.addPlayer('Luc');
    final jer = store.addPlayer('Jérémy');
    final ky = store.addPlayer('Kylian');
    final ql = store.addPlayer('Quentin L');
    PadelMatch match(List<List<int>> sets) => PadelMatch(
      teamA: [luc.id, jer.id],
      teamB: [ky.id, ql.id],
      sets: [for (final s in sets) SetScore(s[0], s[1])],
    );
    final elo = computeElo([
      DatedMatch(
        DateTime(2026, 12, 1),
        '',
        match([
          [3, 6],
        ]),
      ),
      DatedMatch(
        DateTime(2026, 12, 3),
        '',
        match([
          [3, 6],
          [2, 6],
        ]),
      ),
    ]);
    final d = elo.lastDetail[luc.id]!;
    await pump(t, store, d);

    expect(
      find.textContaining('Perdu 3-6 2-6 contre Kylian + Quentin L'),
      findsOneWidget,
    );
    expect(
      find.textContaining('2e match contre eux en 30 jours · ×0,75'),
      findsOneWidget,
    );
    // Chaque ligne montre la variation après son coefficient.
    expect(find.text(fmtDelta(d.base)), findsOneWidget);
    expect(find.text(fmtDelta(d.base * d.score)), findsOneWidget);
    expect(find.text(fmtDelta(d.delta)), findsOneWidget);
    expect(find.text('−${d.delta.abs().round()}'), findsOneWidget);
    // 2e match de Luc : encore en placement.
    expect(find.textContaining('40 points en jeu, placement'), findsOneWidget);
    for (final r in [
      'Battre plus fort rapporte plus',
      'Le score compte',
      'Tes 5 premiers matchs comptent double',
      'Les revanches comptent moins',
    ]) {
      expect(find.text(r), findsOneWidget);
    }
  });

  testWidgets('sans match joué : seulement les règles', (t) async {
    await pump(t, AppStore(), null);
    expect(find.textContaining('Ton dernier match'), findsNothing);
    expect(find.text('Battre plus fort rapporte plus'), findsOneWidget);
  });
}
