import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show OAuthProvider;

import '../cloud.dart';
import '../models.dart';
import '../sharing.dart';
import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'account_switch.dart';

void _toast(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

/// Affiche l'erreur éventuelle d'une action sur le compte. Vrai si tout va bien.
bool _ok(BuildContext context, String? error) {
  if (error != null && context.mounted) _toast(context, error);
  return error == null;
}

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
          ? _Login(store: store, cloud: cloud)
          : _Profile(store: store, cloud: cloud),
    ),
  );
}

class _Login extends StatefulWidget {
  const _Login({required this.store, required this.cloud});

  final AppStore store;
  final Cloud cloud;

  @override
  State<_Login> createState() => _LoginState();
}

class _LoginState extends State<_Login> {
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
      if (mounted) _toast(context, 'Connexion impossible. Réessaie plus tard.');
    }
  }

  Future<void> _sendLink() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      _toast(context, 'Saisis ton adresse e-mail');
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
    if (_ok(context, error)) navigator.popUntil((route) => route.isFirst);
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
      title: Text(f.name, style: const TextStyle(fontWeight: FontWeight.w700)),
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
              if (context.mounted) _ok(context, error);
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
    if (!mounted || !_ok(context, error)) return;
    _toast(context, 'Vous êtes maintenant amis.');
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
                  _toast(context, 'Code copié');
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
    if (!_ok(context, error)) return;
    _toast(context, 'Demande envoyée à ${widget.friend.name}.');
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
    if (_ok(context, error)) Navigator.pop(context);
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
