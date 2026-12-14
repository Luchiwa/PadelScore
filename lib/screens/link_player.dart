import 'package:flutter/material.dart';

import '../cloud.dart';
import '../models.dart';
import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// Choix du joueur local qui correspond à un ami.
class LinkPlayerScreen extends StatefulWidget {
  const LinkPlayerScreen({
    super.key,
    required this.store,
    required this.cloud,
    required this.friend,
  });

  final AppStore store;
  final Cloud cloud;
  final Friend friend;

  @override
  State<LinkPlayerScreen> createState() => _LinkPlayerScreenState();
}

class _LinkPlayerScreenState extends State<LinkPlayerScreen> {
  String? _playerId;
  bool _sending = false;

  /// Figée à l'ouverture : la liste ne doit pas se vider sous les yeux
  /// pendant l'envoi de la demande.
  late final List<Player> _candidates = widget.store.players
      .where((p) => p.id != widget.store.meId && p.linkedUserId == null)
      .toList();

  Future<void> _send() async {
    setState(() => _sending = true);
    final error = await widget.cloud.requestLink(_playerId!, widget.friend.id);
    if (!mounted) return;
    setState(() => _sending = false);
    if (!toastError(context, error)) return;
    showToast(context, 'Demande envoyée à ${widget.friend.name}.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final name = widget.friend.name;
    final candidates = _candidates;
    final matches = flattenMatches(store.ownSessions);
    String count(Player p) {
      final s = store.ownSessions
          .where((s) => s.playerIds.contains(p.id))
          .length;
      final m = computeStats(p.id, matches).total.matches;
      return '$s session${s > 1 ? 's' : ''} · $m match${m > 1 ? 's' : ''}';
    }

    Widget step(int n, String text) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: kCard2,
            child: Text(
              '$n',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: kAccent,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text('Rattacher $name')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const Label('Quel joueur est-ce dans tes sessions ?'),
          const SizedBox(height: 8),
          if (candidates.isEmpty)
            const Text(
              'Tous tes joueurs sont déjà rattachés. Ajoute d\'abord le '
              'joueur depuis l\'écran Joueurs.',
              style: TextStyle(color: kMuted),
            ),
          for (final p in candidates)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: kCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: _playerId == p.id ? kAccent : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  selected: _playerId == p.id,
                  leading: Icon(
                    _playerId == p.id
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: _playerId == p.id ? kAccent : kMuted,
                  ),
                  title: Text(
                    p.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: kText,
                    ),
                  ),
                  trailing: Text(
                    count(p),
                    style: const TextStyle(fontSize: 13, color: kMuted),
                  ),
                  onTap: () => setState(() => _playerId = p.id),
                ),
              ),
            ),
          const SizedBox(height: 8),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Num('Ce qui va se passer', size: 20),
                step(
                  1,
                  '$name reçoit la liste des sessions et choisit celles '
                  'qu\'il a bien jouées.',
                ),
                step(
                  2,
                  'Une fois acceptées, elles comptent dans ses stats. Les '
                  'tiennes ne changent pas.',
                ),
                step(
                  3,
                  'Tes prochaines sessions avec $name lui arrivent '
                  'directement.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _playerId == null || _sending ? null : _send,
            child: Text('Envoyer la demande à $name'),
          ),
        ],
      ),
    );
  }
}
