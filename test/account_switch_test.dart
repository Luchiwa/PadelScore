import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padel_score/screens/account_switch.dart';
import 'package:padel_score/sharing.dart';
import 'package:padel_score/theme.dart';

void main() {
  test('accord demandé seulement pour un autre compte avec des modifs', () {
    expect(needsSwitchConfirmation(AccountChange.other, 3), isTrue);
    expect(needsSwitchConfirmation(AccountChange.other, 0), isFalse);
    expect(needsSwitchConfirmation(AccountChange.same, 3), isFalse);
    expect(needsSwitchConfirmation(AccountChange.guest, 3), isFalse);
  });

  Future<List<String>> pump(WidgetTester t, int pending) async {
    final calls = <String>[];
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: AccountSwitchPrompt(
            pending: pending,
            email: 'b@exemple.fr',
            onKeep: () => calls.add('garder'),
            onSwitch: () => calls.add('changer'),
          ),
        ),
      ),
    );
    return calls;
  }

  testWidgets('dit combien de modifications seront perdues', (t) async {
    await pump(t, 3);
    expect(
      find.textContaining(
        '3 modifications d\'un autre compte qui n\'ont pas encore pu être '
        'sauvegardées. Continuer avec b@exemple.fr les efface.',
      ),
      findsOneWidget,
    );
    await pump(t, 1);
    expect(
      find.textContaining('1 modification d\'un autre compte qui n\'a pas'),
      findsOneWidget,
    );
    expect(find.textContaining('l\'efface.'), findsOneWidget);
  });

  testWidgets('chaque bouton appelle le bon choix', (t) async {
    final calls = await pump(t, 2);
    await t.tap(find.text('Garder les modifications'));
    await t.tap(find.text('Continuer et les effacer'));
    expect(calls, ['garder', 'changer']);
  });
}
