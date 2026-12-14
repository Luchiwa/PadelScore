import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:padel_score/models.dart';
import 'package:padel_score/screens/home.dart';
import 'package:padel_score/screens/sessions.dart';
import 'package:padel_score/store.dart';
import 'package:padel_score/theme.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  Session shared() => Session(
    id: 'alex:s1',
    sharedBy: 'Alex',
    date: DateTime(2026, 11, 21),
    playerIds: ['moi', 'alex:a-alex'],
    matches: [
      PadelMatch(
        teamA: ['moi'],
        teamB: ['alex:a-alex'],
        sets: [SetScore(6, 4)],
      ),
    ],
  );

  test('une session d\'ami ne devient jamais l\'une des miennes', () {
    final store = AppStore();
    expect(() => store.saveSession(shared()), throwsArgumentError);
    expect(store.ownSessions, isEmpty);
    expect(store.dirty, isEmpty);
  });

  for (final (name, build) in <(String, Widget Function(AppStore))>[
    ('Accueil', (store) => HomeScreen(store: store, onSeeAll: () {})),
    ('Sessions', (store) => SessionsScreen(store: store)),
  ]) {
    testWidgets('$name : une session d\'ami s\'ouvre en lecture seule', (
      t,
    ) async {
      final store = AppStore();
      store.setMe(store.addPlayer('Tom'));
      store.shared = [shared()];
      await store.commit();
      await t.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: Scaffold(body: build(store)),
        ),
      );

      await t.ensureVisible(find.text('Saisie par Alex'));
      await t.pumpAndSettle();
      await t.tap(find.text('Saisie par Alex'));
      await t.pumpAndSettle();

      expect(find.text('Retirer de mes stats'), findsOneWidget);
      expect(find.text('Enregistrer la session'), findsNothing);
    });
  }
}
