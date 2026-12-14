import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padel_score/screens/session_form.dart';

void main() {
  // Deux sets : ordre attendu A1, B1, A2, B2.
  Future<List<int>> pump(WidgetTester tester, int maxScore) async {
    final values = [0, 0, 0, 0];
    Widget box(int order) => FocusTraversalOrder(
      order: NumericFocusOrder(order.toDouble()),
      child: ScoreBox(
        key: ValueKey(order),
        value: 0,
        won: false,
        maxScore: maxScore,
        last: order == 3,
        onChanged: (v) => values[order] = v,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FocusTraversalGroup(
            policy: OrderedTraversalPolicy(),
            child: Column(
              children: [
                Row(children: [box(0), box(2)]),
                Row(children: [box(1), box(3)]),
              ],
            ),
          ),
        ),
      ),
    );
    return values;
  }

  Future<void> type(WidgetTester tester, String text) async {
    tester.testTextInput.enterText(text);
    await tester.pump();
  }

  bool focused(WidgetTester tester, int order) => tester
      .widget<TextField>(
        find.descendant(
          of: find.byKey(ValueKey(order)),
          matching: find.byType(TextField),
        ),
      )
      .focusNode!
      .hasFocus;

  testWidgets('6 jeux : avance set par set après chaque chiffre', (t) async {
    final values = await pump(t, 7);
    await t.tap(find.byKey(const ValueKey(0)));
    await t.pump();
    await type(t, '6');
    expect(focused(t, 1), isTrue);
    await type(t, '0'); // même score que l'existant
    expect(focused(t, 2), isTrue);
    await type(t, '1');
    expect(focused(t, 3), isTrue);
    await type(t, '6');
    expect(values, [6, 0, 1, 6]);
    expect([0, 1, 2, 3].any((o) => focused(t, o)), isFalse);
  });

  testWidgets('9 jeux : « 1 » attend un éventuel second chiffre', (t) async {
    final values = await pump(t, 10);
    await t.tap(find.byKey(const ValueKey(0)));
    await t.pump();
    await type(t, '1');
    expect(focused(t, 0), isTrue);
    await type(t, '10');
    expect(focused(t, 1), isTrue);
    await type(t, '8');
    expect(focused(t, 2), isTrue);
    expect(values, [10, 8, 0, 0]);
  });

  testWidgets('quitter une case sans rien saisir garde son score', (t) async {
    final values = await pump(t, 7);
    await t.tap(find.byKey(const ValueKey(0)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey(1)));
    await t.pumpAndSettle();
    expect(values, [0, 0, 0, 0]);
    final texts = t
        .widgetList<TextField>(find.byType(TextField))
        .map((f) => f.controller!.text);
    // La case 1 a le focus (vidée), les autres affichent leur score.
    expect(texts, ['0', '0', '', '0']);
  });
}
