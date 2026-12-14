import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padel_score/levels.dart';
import 'package:padel_score/screens/level_picker.dart';

/// Ouvre l'écran de choix ; [onResult] reçoit ce qu'il rend en se fermant.
Future<void> _open(
  WidgetTester tester, {
  int? initial,
  void Function(({int? level})?)? onResult,
}) async {
  // Écran assez haut pour toute la grille : pas de défilement à simuler.
  tester.view.physicalSize = const Size(400, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            final r = await Navigator.push<({int? level})>(
              context,
              MaterialPageRoute(
                builder: (_) => LevelPickerScreen(initial: initial),
              ),
            );
            onResult?.call(r);
          },
          child: const Text('ouvrir'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('ouvrir'));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('la grille montre chaque catégorie et sa description', (
    tester,
  ) async {
    await _open(tester);
    for (final c in kLevelGrid) {
      expect(find.text(c.description), findsOneWidget);
      expect(find.text(c.name), findsOneWidget);
    }
  });

  testWidgets('toucher 5 puis Enregistrer renvoie 5', (tester) async {
    ({int? level})? result;
    await _open(tester, onResult: (r) => result = r);
    await _tap(tester, '5');
    await _tap(tester, 'Enregistrer · niveau 5');
    expect(result, (level: 5));
  });

  testWidgets('« Ne pas indiquer » renvoie aucun niveau', (tester) async {
    ({int? level})? result = (level: 4);
    await _open(tester, initial: 4, onResult: (r) => result = r);
    await _tap(tester, 'Ne pas indiquer de niveau');
    expect(result, (level: null));
  });
}
