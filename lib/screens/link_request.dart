import 'package:flutter/material.dart';

import '../cloud.dart';
import '../sharing.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// Côté ami : vérifier les sessions puis accepter ou refuser le rattachement.
class LinkRequestScreen extends StatefulWidget {
  const LinkRequestScreen({
    super.key,
    required this.store,
    required this.cloud,
    required this.link,
  });

  final AppStore store;
  final Cloud cloud;
  final IncomingLink link;

  @override
  State<LinkRequestScreen> createState() => _LinkRequestScreenState();
}

class _LinkRequestScreenState extends State<LinkRequestScreen> {
  late final _duplicates = {
    for (final s in widget.link.sessions)
      if (sameDayAsAny(s, widget.store.ownSessions)) s.id,
  };

  /// Les doublons probables sont décochés d'office.
  late final _kept = {
    for (final s in widget.link.sessions)
      if (!_duplicates.contains(s.id)) s.id,
  };
  bool _sending = false;

  Future<void> _respond(bool accept) async {
    setState(() => _sending = true);
    final link = widget.link;
    final error = await widget.cloud.respondLink(
      link,
      accept: accept,
      excluded: link.sessions.where((s) => !_kept.contains(s.id)),
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (toastError(context, error)) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final link = widget.link;
    final store = widget.store;
    final matches = link.sessions.fold(0, (n, s) => n + s.matches.length);
    return Scaffold(
      appBar: AppBar(title: Text('Demande de ${link.ownerName}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text:
                      '${link.ownerName} t\'a rattaché à son joueur '
                      '« ${link.playerName} ». ',
                  style: const TextStyle(
                    color: kText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const TextSpan(
                  text:
                      'Garde cochées les sessions que tu as bien jouées : '
                      'elles compteront dans tes stats.',
                ),
              ],
            ),
            style: const TextStyle(fontSize: 15, color: kMuted),
          ),
          const SizedBox(height: 16),
          Label(
            '${link.sessions.length} session'
            '${link.sessions.length > 1 ? 's' : ''} · $matches match'
            '${matches > 1 ? 's' : ''}',
          ),
          const SizedBox(height: 8),
          Material(
            color: kCard,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final s in link.sessions)
                  CheckboxListTile(
                    value: _kept.contains(s.id),
                    activeColor: kAccent,
                    checkColor: kBg,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      [
                        fmtDate(s.date),
                        if (s.placeName.isNotEmpty) s.placeName,
                      ].join(' · '),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${s.playerIds.map(store.nameOf).join(', ')} · '
                          '${s.matches.length} match'
                          '${s.matches.length > 1 ? 's' : ''}',
                          style: const TextStyle(fontSize: 13, color: kMuted),
                        ),
                        if (_duplicates.contains(s.id))
                          const Text(
                            'Doublon probable : tu as déjà une session ce '
                            'jour-là',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: kLoss,
                            ),
                          ),
                      ],
                    ),
                    onChanged: (v) => setState(
                      () => v == true ? _kept.add(s.id) : _kept.remove(s.id),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            padding: 12,
            child: Text(
              'Les prochaines sessions où ${link.ownerName} te met comme '
              'joueur s\'ajouteront toutes seules. Tu pourras en retirer une '
              'à tout moment.',
              style: const TextStyle(fontSize: 13, color: kMuted),
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _sending ? null : () => _respond(true),
            child: Text(
              'Accepter ${_kept.length} session${_kept.length > 1 ? 's' : ''}',
            ),
          ),
          TextButton(
            onPressed: _sending ? null : () => _respond(false),
            child: const Text(
              'Ce n\'est pas moi, refuser',
              style: TextStyle(color: kMuted),
            ),
          ),
        ],
      ),
    );
  }
}
