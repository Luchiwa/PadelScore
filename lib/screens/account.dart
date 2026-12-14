import 'package:flutter/material.dart';

import '../cloud.dart';
import '../levels.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'account_switch.dart';
import 'invite.dart';
import 'level_picker.dart';
import 'link_player.dart';
import 'link_request.dart';
import 'login.dart';

/// Compte facultatif : connexion, puis profil, amis et rattachements.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key, required this.store, required this.cloud});

  final AppStore store;
  final Cloud cloud;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([store, cloud]),
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: Text(cloud.user == null ? 'Compte' : 'Profil')),
      body: cloud.switchPending != null
          ? AccountSwitchPrompt(
              pending: cloud.switchPending!,
              email: cloud.user?.email,
              onKeep: cloud.cancelSwitch,
              onSwitch: cloud.acceptSwitch,
            )
          : cloud.user == null
          ? LoginView(store: store, cloud: cloud)
          : _Profile(store: store, cloud: cloud),
    ),
  );
}

class _Profile extends StatelessWidget {
  const _Profile({required this.store, required this.cloud});

  final AppStore store;
  final Cloud cloud;

  String get _syncLine {
    if (cloud.syncing) return 'Synchronisation…';
    if (cloud.error != null) return 'Sauvegarde impossible pour l\'instant';
    final n = store.ownSessions.length;
    final at = cloud.lastSync;
    return '$n session${n > 1 ? 's' : ''} sauvegardée${n > 1 ? 's' : ''}'
        '${at == null ? '' : ' · ${TimeOfDay.fromDateTime(at).hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}'}';
  }

  /// Envoie d'abord ce qui reste, puis confirme : les données quittent le
  /// téléphone (elles restent sur le compte).
  Future<void> _signOut(BuildContext context) async {
    final pending = await cloud.flush();
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Se déconnecter ?'),
        content: Text(
          pending == 0
              ? 'Tes sessions restent sur ton compte. Elles sont retirées de '
                    'ce téléphone et reviendront à ta prochaine connexion.'
              : '$pending modification${pending > 1 ? 's' : ''} n\'${pending > 1 ? 'ont' : 'a'} '
                    'pas pu être sauvegardée${pending > 1 ? 's' : ''} (pas de '
                    'connexion ?). En te déconnectant maintenant, tu '
                    '${pending > 1 ? 'les' : 'la'} perds.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Se déconnecter',
              style: TextStyle(color: pending == 0 ? null : kLoss),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    Navigator.popUntil(context, (route) => route.isFirst);
    await cloud.signOut();
  }

  Future<bool> _confirmRemove(
    BuildContext context,
    Friend f,
    Player? player,
  ) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: kCard,
          title: Text('Retirer ${f.name} de tes amis ?'),
          content: Text(
            player == null
                ? 'Vous ne serez plus amis. Il faudra un nouveau code pour '
                      'vous retrouver.'
                : 'Vous ne serez plus amis et ${f.name} sera détaché de ton '
                      'joueur « ${player.name} » : tes sessions ne compteront '
                      'plus dans ses stats.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Retirer', style: TextStyle(color: kLoss)),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> _deleteAccount(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Supprimer ton compte ?'),
        content: const Text(
          'Tes sessions, joueurs, ligues et amis sont effacés du compte et '
          'de ce téléphone. Tes amis gardent les sessions qu\'ils ont '
          'saisies. C\'est définitif.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Supprimer définitivement',
              style: TextStyle(color: kLoss),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final navigator = Navigator.of(context);
    final error = await cloud.deleteAccount();
    if (!context.mounted) return;
    if (toastError(context, error)) {
      navigator.popUntil((route) => route.isFirst);
    }
  }

  Future<void> _pickLevel(BuildContext context) async {
    final picked = await Navigator.push<({int? level})>(
      context,
      MaterialPageRoute(
        builder: (_) => LevelPickerScreen(initial: store.myLevel),
      ),
    );
    if (picked == null || picked.level == store.myLevel) return;
    final error = await cloud.setLevel(picked.level);
    if (context.mounted) toastError(context, error);
  }

  Widget _levelRow(BuildContext context) {
    final level = store.myLevel;
    return InkWell(
      onTap: () => _pickLevel(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: kCard2,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Num(level == null ? '–' : '$level', color: kAccent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Label('Mon niveau'),
                  Text(
                    level == null
                        ? 'Pas indiqué'
                        : '${levelCategory(level)!.name} · grille 1 à 10',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              level == null ? 'Indiquer' : 'Modifier',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: kAccent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _push(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  Widget _friendTile(BuildContext context, Friend f) {
    final player = store.players
        .where((p) => p.linkedUserId == f.id)
        .firstOrNull;
    final accepted = player?.linkStatus == 'accepted';
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 16, right: 4),
      leading: CircleAvatar(
        backgroundColor: kCard2,
        foregroundColor: kText,
        child: Text(
          f.name.isEmpty ? '?' : f.name.substring(0, 1).toUpperCase(),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              f.name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          if (f.level != null) ...[
            const SizedBox(width: 6),
            LevelBadge(f.level!),
          ],
        ],
      ),
      subtitle: Text(
        player == null
            ? 'Pas encore rattaché à un joueur'
            : accepted
            ? 'Rattaché à ton joueur « ${player.name} »'
            : 'Demande envoyée pour « ${player.name} » · en attente',
        style: TextStyle(
          fontSize: 13,
          color: accepted ? kAccent : kMuted,
          fontWeight: accepted ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (player == null)
            TextButton(
              onPressed: () => _push(
                context,
                LinkPlayerScreen(store: store, cloud: cloud, friend: f),
              ),
              child: const Text('Rattacher'),
            ),
          PopupMenuButton<String>(
            color: kCard2,
            onSelected: (action) async {
              // Retirer un ami détache aussi ses joueurs : il perd d'un coup
              // les sessions partagées, d'où la confirmation.
              if (action == 'remove' &&
                  !await _confirmRemove(context, f, player)) {
                return;
              }
              if (!context.mounted) return;
              final error = action == 'unlink'
                  ? await cloud.unlink(player!.id)
                  : await cloud.removeFriend(f.id);
              if (context.mounted) toastError(context, error);
            },
            itemBuilder: (_) => [
              if (player != null)
                PopupMenuItem(
                  value: 'unlink',
                  child: Text(
                    accepted ? 'Détacher du joueur' : 'Annuler la demande',
                  ),
                ),
              const PopupMenuItem(
                value: 'remove',
                child: Text('Retirer des amis'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = store.me;
    final pending = cloud.incoming.where((l) => !l.accepted).toList();
    return RefreshIndicator(
      onRefresh: cloud.sync,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Num(me?.name ?? '', size: 24),
                Text(
                  cloud.user?.email ?? '',
                  style: const TextStyle(fontSize: 13, color: kMuted),
                ),
                const Divider(color: kLine, height: 24),
                _levelRow(context),
                const Divider(color: kLine, height: 24),
                Row(
                  children: [
                    Icon(
                      cloud.error == null
                          ? Icons.cloud_done_outlined
                          : Icons.cloud_off_outlined,
                      size: 18,
                      color: cloud.error == null ? kAccent : kLoss,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _syncLine,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    if (cloud.error != null)
                      TextButton(
                        onPressed: cloud.sync,
                        child: const Text('Réessayer'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          for (final link in pending) ...[
            const SizedBox(height: 16),
            const Label('Demande reçue'),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: kCard,
                border: Border.all(color: kAccent, width: 1.5),
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${link.ownerName} t\'a rattaché à son joueur '
                          '« ${link.playerName} »',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${link.sessions.length} session'
                          '${link.sessions.length > 1 ? 's' : ''} à vérifier',
                          style: const TextStyle(fontSize: 13, color: kMuted),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(64, 44),
                    ),
                    onPressed: () => _push(
                      context,
                      LinkRequestScreen(store: store, cloud: cloud, link: link),
                    ),
                    child: const Text('Voir'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Label('Amis · ${cloud.friends.length}'),
          const SizedBox(height: 8),
          if (cloud.friends.isEmpty)
            const Text(
              'Invite un ami pour pouvoir le rattacher à l\'un de tes joueurs.',
              style: TextStyle(color: kMuted),
            )
          else
            Material(
              color: kCard,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final f in cloud.friends) _friendTile(context, f),
                ],
              ),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _push(context, InviteScreen(cloud: cloud)),
            icon: const Icon(Icons.add),
            label: const Text('Inviter un ami'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _signOut(context),
            child: const Text(
              'Se déconnecter',
              style: TextStyle(color: kMuted),
            ),
          ),
          TextButton(
            onPressed: () => _deleteAccount(context),
            child: const Text(
              'Supprimer mon compte',
              style: TextStyle(color: kLoss),
            ),
          ),
        ],
      ),
    );
  }
}
