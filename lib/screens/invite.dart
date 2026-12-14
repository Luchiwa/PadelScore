import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../cloud.dart';
import '../theme.dart';
import '../widgets.dart';

/// Mon code d'invitation à partager, et saisie du code d'un ami.
class InviteScreen extends StatefulWidget {
  const InviteScreen({super.key, required this.cloud});

  final Cloud cloud;

  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  final _input = TextEditingController();
  String? _code;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final code = await widget.cloud.createInvite();
      if (mounted) setState(() => _code = code);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _redeem() async {
    final error = await widget.cloud.redeemInvite(_input.text);
    if (!mounted || !toastError(context, error)) return;
    showToast(context, 'Vous êtes maintenant amis.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Inviter un ami')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        const Text(
          'Envoie ce code à ton ami. Dès qu\'il le saisit dans son appli, '
          'vous êtes amis. Personne ne peut te trouver sans ton code.',
          style: TextStyle(fontSize: 15, color: kMuted),
        ),
        const SizedBox(height: 18),
        AppCard(
          padding: 20,
          child: Column(
            children: [
              const Label('Code d\'invitation'),
              const SizedBox(height: 6),
              Text(
                _code ?? (_failed ? '–' : '······'),
                style: const TextStyle(
                  fontFamily: kCondensed,
                  fontSize: 44,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 4,
                ),
              ),
              Text(
                _failed
                    ? 'Impossible de créer un code. Vérifie ta connexion.'
                    : 'Valable 7 jours, utilisable une fois',
                style: const TextStyle(fontSize: 13, color: kMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _code == null
              ? null
              : () => SharePlus.instance.share(
                  ShareParams(
                    text:
                        'Ajoute-moi sur PadelScore : dans Profil > Inviter un '
                        'ami, saisis le code $_code',
                  ),
                ),
          icon: const Icon(Icons.ios_share),
          label: const Text('Partager le code'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            foregroundColor: kText,
            side: const BorderSide(color: kMuted),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: _code == null
              ? null
              : () {
                  Clipboard.setData(ClipboardData(text: _code!));
                  showToast(context, 'Code copié');
                },
          child: const Text('Copier le code'),
        ),
        const SizedBox(height: 24),
        const Center(child: Label('Tu as reçu un code ?')),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                decoration: const InputDecoration(hintText: 'Code d\'un ami'),
                onSubmitted: (_) => _redeem(),
              ),
            ),
            const SizedBox(width: 10),
            TextButton(onPressed: _redeem, child: const Text('Ajouter')),
          ],
        ),
      ],
    ),
  );
}
