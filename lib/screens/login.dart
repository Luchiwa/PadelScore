import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show OAuthProvider;

import '../cloud.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// Connexion : Google, Apple ou lien par e-mail.
class LoginView extends StatefulWidget {
  const LoginView({super.key, required this.store, required this.cloud});

  final AppStore store;
  final Cloud cloud;

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _email = TextEditingController();
  String? _sentTo;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      debugPrint('Connexion impossible : $e');
      if (mounted) {
        showToast(context, 'Connexion impossible. Réessaie plus tard.');
      }
    }
  }

  Future<void> _sendLink() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      showToast(context, 'Saisis ton adresse e-mail');
      return;
    }
    await _run(() async {
      await widget.cloud.signInWithEmail(email);
      if (mounted) setState(() => _sentTo = email);
    });
  }

  Widget _benefit(IconData icon, String title, String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: kCard,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 20, color: kAccent),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            Text(text, style: const TextStyle(fontSize: 13, color: kMuted)),
          ],
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final sessions = store.ownSessions.length;
    final outlined = OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(52),
      foregroundColor: kText,
      side: const BorderSide(color: kMuted),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        const Num('Garde tes sessions, retrouve tes amis', size: 34),
        const SizedBox(height: 8),
        const Text(
          'Le compte est facultatif. Sans lui, l\'appli continue de '
          'fonctionner comme aujourd\'hui.',
          style: TextStyle(fontSize: 15, color: kMuted),
        ),
        const SizedBox(height: 20),
        _benefit(
          Icons.cloud_upload_outlined,
          'Sauvegarde',
          'Tes sessions te suivent si tu changes de téléphone.',
        ),
        const SizedBox(height: 14),
        _benefit(
          Icons.group_outlined,
          'Amis',
          'Rattache un ami à un joueur que tu as déjà saisi : ses matchs '
              'comptent dans ses stats.',
        ),
        const SizedBox(height: 20),
        AppCard(
          padding: 14,
          child: Text(
            '$sessions session${sessions > 1 ? 's' : ''} et '
            '${store.players.length} joueur'
            '${store.players.length > 1 ? 's' : ''} sont déjà sur ce '
            'téléphone. Ils seront envoyés sur ton compte à la connexion.',
            style: const TextStyle(fontSize: 14),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () =>
              _run(() => widget.cloud.signInWith(OAuthProvider.google)),
          child: const Text('Continuer avec Google'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          style: outlined,
          onPressed: () =>
              _run(() => widget.cloud.signInWith(OAuthProvider.apple)),
          child: const Text('Continuer avec Apple'),
        ),
        const SizedBox(height: 20),
        const Center(child: Label('ou par e-mail')),
        const SizedBox(height: 12),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: const InputDecoration(hintText: 'ton@email.fr'),
          onSubmitted: (_) => _sendLink(),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          style: outlined.copyWith(
            foregroundColor: const WidgetStatePropertyAll(kAccent),
            side: const WidgetStatePropertyAll(BorderSide(color: kAccent)),
          ),
          onPressed: _sendLink,
          child: const Text('Recevoir un lien de connexion'),
        ),
        const SizedBox(height: 10),
        Text(
          _sentTo == null
              ? 'Pas de mot de passe : tu ouvres le lien reçu par e-mail.'
              : 'Lien envoyé à $_sentTo. Ouvre-le sur ce téléphone.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: _sentTo == null ? kMuted : kAccent,
          ),
        ),
      ],
    );
  }
}
