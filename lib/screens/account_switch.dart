import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets.dart';

/// Connexion avec un autre compte alors que le téléphone garde des
/// modifications non sauvegardées de l'ancien : l'utilisateur choisit.
class AccountSwitchPrompt extends StatelessWidget {
  const AccountSwitchPrompt({
    super.key,
    required this.pending,
    required this.email,
    required this.onKeep,
    required this.onSwitch,
  });

  /// Nombre de modifications non sauvegardées.
  final int pending;

  /// Adresse du compte qui vient de se connecter.
  final String? email;

  /// Garder les modifications : on se déconnecte du nouveau compte.
  final VoidCallback onKeep;

  /// Continuer avec le nouveau compte : les modifications sont effacées.
  final VoidCallback onSwitch;

  @override
  Widget build(BuildContext context) {
    final s = pending > 1 ? 's' : '';
    final account = email == null || email!.isEmpty ? 'ce compte' : email!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      children: [
        const Num('Changer de compte ?', size: 34),
        const SizedBox(height: 12),
        Text(
          'Ce téléphone contient $pending modification$s d\'un autre compte '
          'qui n\'${pending > 1 ? 'ont' : 'a'} pas encore pu être '
          'sauvegardée$s. Continuer avec $account '
          '${pending > 1 ? 'les efface' : 'l\'efface'}.',
          style: const TextStyle(fontSize: 15),
        ),
        const SizedBox(height: 8),
        Text(
          'Pour ne rien perdre, garde-${pending > 1 ? 'les' : 'la'} puis '
          'reconnecte-toi avec l\'autre compte : '
          '${pending > 1 ? 'elles seront sauvegardées' : 'elle sera sauvegardée'}.',
          style: const TextStyle(fontSize: 14, color: kMuted),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: onKeep,
          child: Text(
            pending > 1 ? 'Garder les modifications' : 'Garder la modification',
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: onSwitch,
          child: Text(
            pending > 1
                ? 'Continuer et les effacer'
                : 'Continuer et l\'effacer',
            style: const TextStyle(color: kLoss),
          ),
        ),
      ],
    );
  }
}
