import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;

import 'models.dart';
import 'sharing.dart';
import 'store.dart';

const _supabaseUrl = 'https://afoyydxrrulnkzchdvtc.supabase.co';

/// Clé publique : elle est faite pour être embarquée dans l'appli, les
/// données sont protégées par les règles d'accès de la base.
const _supabaseKey = 'sb_publishable_eDt5f9h_-O4pTFheebaSLA_jWn7KZO6';

/// Lien de retour vers l'appli après une connexion (e-mail, Google, Apple).
const _authRedirect = 'padelscore://login-callback';

class Friend {
  const Friend(this.id, this.name, [this.level]);

  final String id;
  final String name;

  /// Niveau déclaré (grille 1 à 10), null s'il n'en a pas indiqué.
  final int? level;
}

/// Un ami m'a rattaché à l'un de ses joueurs.
class IncomingLink {
  const IncomingLink({
    required this.ownerId,
    required this.ownerName,
    required this.playerId,
    required this.playerName,
    required this.accepted,
    required this.sessions,
  });

  final String ownerId;
  final String ownerName;
  final String playerId;
  final String playerName;
  final bool accepted;

  /// Sessions concernées, avec mes identifiants de joueurs.
  final List<Session> sessions;
}

/// Compte facultatif : sauvegarde des données du téléphone, amis et
/// rattachements. Sans connexion, rien ici n'est utilisé.
class Cloud extends ChangeNotifier {
  Cloud(this.store) {
    _authSub = _auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.signedOut) {
        _forget();
      } else if (state.session != null &&
          (state.event == AuthChangeEvent.signedIn ||
              state.event == AuthChangeEvent.initialSession)) {
        store.signedIn = true;
        sync();
      }
      notifyListeners();
    });
    store.addListener(_onStoreChanged);
  }

  static Future<void> init() =>
      Supabase.initialize(url: _supabaseUrl, publishableKey: _supabaseKey);

  final AppStore store;
  late final StreamSubscription<AuthState> _authSub;
  Timer? _debounce;
  bool _committing = false;

  /// Déconnexion ou suppression en cours : plus aucune synchro ne démarre.
  bool _closing = false;
  Future<void>? _running;

  List<Friend> friends = [];
  List<IncomingLink> incoming = [];

  bool syncing = false;
  DateTime? lastSync;
  String? error;

  /// Connexion avec un autre compte alors que le téléphone garde des
  /// modifications non envoyées de l'ancien : leur nombre, en attendant
  /// l'accord de l'utilisateur ([acceptSwitch] ou [cancelSwitch]).
  int? switchPending;
  bool _switchAccepted = false;

  SupabaseClient get _db => Supabase.instance.client;
  GoTrueClient get _auth => _db.auth;

  User? get user => _auth.currentUser;

  String friendName(String? id) =>
      friends.where((f) => f.id == id).firstOrNull?.name ?? '?';

  /// Niveau d'un de mes joueurs : le mien, ou celui de l'ami rattaché.
  int? levelOf(String playerId) => playerLevel(
    playerId,
    meId: store.meId,
    // Sans compte connecté, l'appli reste celle d'avant : pas de niveau.
    myLevel: store.signedIn ? store.myLevel : null,
    players: store.players,
    friendLevels: {for (final f in friends) f.id: f.level},
  );

  @override
  void dispose() {
    _authSub.cancel();
    _debounce?.cancel();
    store.removeListener(_onStoreChanged);
    super.dispose();
  }

  Future<void> signInWithEmail(String email) =>
      _auth.signInWithOtp(email: email.trim(), emailRedirectTo: _authRedirect);

  Future<void> signInWith(OAuthProvider provider) =>
      _auth.signInWithOAuth(provider, redirectTo: _authRedirect);

  /// Envoie ce qui reste à envoyer. Renvoie le nombre de modifications qui
  /// n'ont pas pu partir (hors ligne).
  Future<int> flush() async {
    _debounce?.cancel();
    await sync();
    return store.dirty.length + store.tombstones.length;
  }

  /// Déconnexion voulue : les données du compte sont retirées du téléphone
  /// (elles restent sur le compte), comme dans la plupart des applis.
  Future<void> signOut() async {
    await _close();
    try {
      await store.clear();
      await _auth.signOut();
    } catch (e) {
      // Hors ligne : la session locale est quand même effacée.
      debugPrint('Déconnexion : $e');
    } finally {
      _closing = false;
    }
  }

  /// L'utilisateur accepte de perdre les modifications de l'ancien compte.
  Future<void> acceptSwitch() {
    _switchAccepted = true;
    switchPending = null;
    notifyListeners();
    return sync();
  }

  /// L'utilisateur garde les données de l'ancien compte : on se déconnecte
  /// du nouveau sans rien effacer, pour qu'il puisse revenir à l'ancien.
  Future<void> cancelSwitch() async {
    switchPending = null;
    notifyListeners();
    try {
      await _auth.signOut();
    } catch (e) {
      debugPrint('Déconnexion : $e');
    }
  }

  /// Supprime définitivement le compte et ses données, puis vide le
  /// téléphone. Renvoie null si tout va bien, sinon un message à afficher.
  Future<String?> deleteAccount() async {
    // Aucune synchro ne doit relire le compte pendant sa suppression : elle
    // recopierait ses données sur le téléphone vidé.
    await _close();
    try {
      await _db.rpc('delete_account');
    } catch (e) {
      debugPrint('Suppression du compte impossible : $e');
      _closing = false;
      return 'Suppression impossible. Vérifie ta connexion et réessaie.';
    }
    try {
      await store.clear();
      await _auth.signOut();
    } catch (e) {
      // Le compte n'existe plus : seule la session locale reste à effacer.
      debugPrint('Après suppression : $e');
    } finally {
      _closing = false;
    }
    return null;
  }

  /// Fin de session (voulue ou non, par exemple session expirée) : on oublie
  /// ce qui vient des amis. Les données du compte et le compte associé
  /// restent, pour ne rien perdre de ce qui n'a pas encore été envoyé.
  void _forget() {
    _debounce?.cancel();
    switchPending = null;
    _switchAccepted = false;
    friends = [];
    incoming = [];
    lastSync = null;
    error = null;
    store.signedIn = false;
    store.shared = [];
    store.foreignPlayers = {};
    for (final p in store.players) {
      p.linkedUserId = null;
      p.linkStatus = null;
    }
    store.commit();
  }

  /// Envoie les modifications locales peu après qu'elles ont eu lieu.
  void _onStoreChanged() {
    if (user == null || syncing || _committing || _closing) return;
    if (switchPending != null) return; // en attente de l'utilisateur
    if (store.dirty.isEmpty && store.tombstones.isEmpty) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), sync);
  }

  /// Synchronise avec le compte. Un appel pendant une synchronisation en
  /// cours attend sa fin puis en relance une, pour ne rien laisser de côté.
  Future<void> sync() {
    // Une synchro précédente en échec (écriture impossible) ne doit pas
    // bloquer les suivantes.
    final previous = (_running ?? Future<void>.value()).catchError((_) {});
    return _running = previous.then((_) => _sync());
  }

  /// Attend la fin de toute synchro et empêche les suivantes.
  Future<void> _close() async {
    _closing = true;
    await _running?.catchError((_) {});
    _debounce?.cancel(); // après l'attente : la fin de synchro peut le réarmer
  }

  Future<void> _sync() async {
    final uid = user?.id;
    if (uid == null || _closing) return;
    syncing = true;
    error = null;
    notifyListeners();
    try {
      if (await _syncOwn(uid)) await _syncFriends(uid);
      lastSync = DateTime.now();
    } catch (e) {
      error = e is PostgrestException ? e.message : '$e';
    } finally {
      syncing = false;
      // Cet enregistrement ne doit pas relancer une synchronisation : après
      // un échec (hors ligne), on réessaiera à la prochaine modification.
      _committing = true;
      await store.commit();
      _committing = false;
      notifyListeners();
    }
    // Modifié pendant l'envoi : on renvoie.
    if (error == null) _onStoreChanged();
  }

  /// Mes joueurs, sessions et ligues : fusion avec le compte, puis envoi.
  /// Renvoie faux si la synchro attend l'accord de l'utilisateur.
  Future<bool> _syncOwn(String uid) async {
    final results = await Future.wait<dynamic>([
      _db.from('profiles').select().eq('id', uid).single(),
      _db.from('players').select().eq('owner_id', uid),
      _db.from('sessions').select('id, data').eq('owner_id', uid),
      _db.from('leagues').select().eq('owner_id', uid),
    ]);
    // Déconnexion, suppression ou changement de compte pendant la lecture :
    // ces données ne concernent plus le téléphone.
    if (_closing || user?.id != uid) throw StateError('compte changé');
    final profile = results[0] as Map<String, dynamic>;

    // Compte lu : on peut appliquer le changement de compte. Avant, un échec
    // (hors ligne) laisserait le téléphone à moitié converti.
    final change = accountChange(store.syncUserId, uid);
    final pending = store.dirty.length + store.tombstones.length;
    if (needsSwitchConfirmation(change, pending) && !_switchAccepted) {
      switchPending = pending;
      return false;
    }
    _switchAccepted = false;
    switchPending = null;
    switch (change) {
      case AccountChange.guest:
        // Tout ce qui est sur le téléphone part sur le compte.
        store.dirty = {
          for (final p in store.players) 'p:${p.id}',
          for (final s in store.ownSessions) 's:${s.id}',
          for (final l in store.leagues) 'l:${l.id}',
        };
        store.tombstones = {};
      case AccountChange.other:
        // Données d'un autre compte (déconnexion non voulue) : elles sont
        // sur leur compte, on ne les mélange pas avec celui-ci.
        store.players = [];
        store.ownSessions = [];
        store.leagues = [];
        store.meId = null;
        store.dirty = {};
        store.tombstones = {};
      case AccountChange.same:
        break;
    }
    store.syncUserId = uid;
    // Lu seulement une fois le changement de compte accepté : le niveau suit
    // les données du compte auquel elles appartiennent.
    store.myLevel = profile['level'] as int?;
    final remotePlayers = {
      for (final r in results[1] as List) r['id'] as String: _player(r),
    };

    mergeRemote<Player>(
      prefix: 'p',
      local: store.players,
      remote: remotePlayers,
      idOf: (p) => p.id,
      dirty: store.dirty,
      tombstones: store.tombstones,
    );
    for (final p in store.players) {
      p.linkedUserId = remotePlayers[p.id]?.linkedUserId;
      p.linkStatus = remotePlayers[p.id]?.linkStatus;
    }
    mergeRemote<Session>(
      prefix: 's',
      local: store.ownSessions,
      remote: {
        for (final r in results[2] as List)
          r['id'] as String: Session.fromJson(
            r['data'] as Map<String, dynamic>,
          ),
      },
      idOf: (s) => s.id,
      dirty: store.dirty,
      tombstones: store.tombstones,
    );
    mergeRemote<League>(
      prefix: 'l',
      local: store.leagues,
      remote: {
        for (final r in results[3] as List)
          r['id'] as String: League(
            id: r['id'] as String,
            name: r['name'] as String,
            playerIds: List<String>.from(r['player_ids'] as List),
          ),
      },
      idOf: (l) => l.id,
      dirty: store.dirty,
      tombstones: store.tombstones,
    );

    // Première connexion de ce téléphone : le « moi » du compte remplace
    // celui créé à l'accueil, partout où il apparaît.
    final cloudMe = profile['me_player_id'] as String?;
    if (change != AccountChange.same && remotePlayers.containsKey(cloudMe)) {
      final oldMe = store.meId;
      store.meId = cloudMe;
      if (oldMe != null && oldMe != cloudMe) {
        store.dirty.addAll(
          replacePlayer(
            oldMe,
            cloudMe!,
            sessions: store.ownSessions,
            leagues: store.leagues,
          ),
        );
        store.players.removeWhere((p) => p.id == oldMe);
        store.dirty.remove('p:$oldMe');
      }
    }

    final outbox = Outbox.take(store.dirty, store.tombstones);
    try {
      await _push(uid, outbox.pushed, outbox.dead);
    } catch (_) {
      outbox.restore();
      rethrow;
    }

    final name = store.me?.name ?? '';
    // Sans « moi » (nouveau compte vide), on n'écrase pas le profil.
    if (store.meId != null &&
        (profile['display_name'] != name ||
            profile['me_player_id'] != store.meId)) {
      await _db
          .from('profiles')
          .update({'display_name': name, 'me_player_id': store.meId})
          .eq('id', uid);
    }
    return true;
  }

  /// Envoie les éléments [pushed] et supprime ceux de [dead] sur le compte.
  Future<void> _push(String uid, Set<String> pushed, Set<String> dead) async {
    Future<void> upsert(String table, List<Map<String, dynamic>> rows) async {
      if (rows.isNotEmpty) await _db.from(table).upsert(rows);
    }

    // Lignes préparées avant tout envoi : une modification faite pendant
    // l'envoi repart à la synchronisation suivante.
    final players = [
      for (final p in store.players)
        if (pushed.contains('p:${p.id}'))
          {'owner_id': uid, 'id': p.id, 'name': p.name},
    ];
    final sessions = [
      for (final s in store.ownSessions)
        if (pushed.contains('s:${s.id}'))
          {
            'owner_id': uid,
            'id': s.id,
            'date': s.date.toUtc().toIso8601String(),
            'player_ids': s.playerIds,
            'data': s.toJson(),
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
    ];
    final leagues = [
      for (final l in store.leagues)
        if (pushed.contains('l:${l.id}'))
          {
            'owner_id': uid,
            'id': l.id,
            'name': l.name,
            'player_ids': l.playerIds,
          },
    ];
    await upsert('players', players);
    await upsert('sessions', sessions);
    await upsert('leagues', leagues);
    for (final (prefix, table) in [
      ('s', 'sessions'),
      ('l', 'leagues'),
      ('p', 'players'),
    ]) {
      final ids = [
        for (final k in dead)
          if (k.startsWith('$prefix:')) k.substring(2),
      ];
      if (ids.isNotEmpty) {
        await _db.from(table).delete().eq('owner_id', uid).inFilter('id', ids);
      }
    }
  }

  Player _player(dynamic r) => Player(
    id: r['id'] as String,
    name: r['name'] as String,
    linkedUserId: r['linked_user_id'] as String?,
    linkStatus: r['link_status'] as String?,
  );

  /// Amis, demandes de rattachement reçues et sessions partagées avec moi.
  Future<void> _syncFriends(String uid) async {
    final friendIds = [
      for (final r in await _db.from('friendships').select())
        r['user_a'] == uid ? r['user_b'] as String : r['user_a'] as String,
    ];
    final profiles = <String, Map<String, dynamic>>{
      if (friendIds.isNotEmpty)
        for (final r
            in await _db.from('profiles').select().inFilter('id', friendIds))
          r['id'] as String: r,
    };
    friends = [
      for (final id in friendIds)
        Friend(
          id,
          profiles[id]?['display_name'] as String? ?? '?',
          profiles[id]?['level'] as int?,
        ),
    ]..sort((a, b) => a.name.compareTo(b.name));

    final links = await _db.from('players').select().eq('linked_user_id', uid);
    final owners = {for (final r in links) r['owner_id'] as String}.toList();
    final newIncoming = <IncomingLink>[];
    final shared = <Session>[];
    final foreign = <String, Player>{};
    if (owners.isNotEmpty && store.meId != null) {
      final results = await Future.wait<dynamic>([
        _db.from('players').select().inFilter('owner_id', owners),
        _db
            .from('sessions')
            .select('owner_id, data')
            .inFilter('owner_id', owners),
        _db.from('link_exclusions').select(),
      ]);
      final excluded = {
        for (final r in results[2] as List)
          foreignId(r['owner_id'] as String, r['session_id'] as String),
      };
      for (final link in links) {
        final owner = link['owner_id'] as String;
        final ownerName = profiles[owner]?['display_name'] as String? ?? '?';
        final ownerPlayers = [
          for (final r in results[0] as List)
            if (r['owner_id'] == owner) _player(r),
        ];
        final ownerMe = profiles[owner]?['me_player_id'] as String?;
        final mapId = playerMapper(
          myUserId: uid,
          myMeId: store.meId!,
          ownerId: owner,
          ownerMePlayerId: ownerMe,
          ownerPlayers: ownerPlayers,
          myPlayers: store.players,
        );
        for (final p in ownerPlayers) {
          final id = mapId(p.id);
          if (id == foreignId(owner, p.id)) {
            // L'ami lui-même a forcément un compte ; ses autres joueurs
            // gardent l'état qu'ils ont chez lui.
            foreign[id] = Player(
              id: id,
              name: p.name,
              linkStatus: p.id == ownerMe ? 'accepted' : p.linkStatus,
            );
          }
        }
        final sessions = [
          for (final r in results[1] as List)
            if (r['owner_id'] == owner)
              mapSharedSession(
                Session.fromJson(r['data'] as Map<String, dynamic>),
                ownerId: owner,
                ownerName: ownerName,
                mapId: mapId,
              ),
        ]..sort((a, b) => b.date.compareTo(a.date));
        final accepted = link['link_status'] == 'accepted';
        newIncoming.add(
          IncomingLink(
            ownerId: owner,
            ownerName: ownerName,
            playerId: link['id'] as String,
            playerName: link['name'] as String,
            accepted: accepted,
            sessions: sessions,
          ),
        );
        if (accepted) {
          shared.addAll(sessions.where((s) => !excluded.contains(s.id)));
        }
      }
    }
    incoming = newIncoming;
    store.shared = shared;
    store.foreignPlayers = foreign;
  }

  Future<String> createInvite() async =>
      await _db.rpc('create_invite') as String;

  /// Renvoie null si tout va bien, sinon un message à afficher.
  Future<String?> redeemInvite(String code) => _call(
    () => _db.rpc('redeem_invite', params: {'p_code': code}),
    errors: const {
      'invalid_code': 'Code inconnu ou expiré.',
      'own_code': 'C\'est ton propre code.',
    },
  );

  Future<String?> requestLink(String playerId, String friendId) async {
    // Le joueur doit exister sur le compte avant d'être rattaché.
    await sync();
    return _call(
      () => _db.rpc(
        'request_link',
        params: {'p_player_id': playerId, 'p_friend': friendId},
      ),
      errors: const {
        'player_unavailable': 'Ce joueur est déjà rattaché à quelqu\'un.',
      },
    );
  }

  /// [excluded] : sessions (telles que listées dans [link]) à écarter.
  Future<String?> respondLink(
    IncomingLink link, {
    required bool accept,
    Iterable<Session> excluded = const [],
  }) => _call(
    () => _db.rpc(
      'respond_link',
      params: {
        'p_owner': link.ownerId,
        'p_player_id': link.playerId,
        'p_accept': accept,
        'p_excluded': [
          for (final s in excluded) s.id.substring(link.ownerId.length + 1),
        ],
      },
    ),
  );

  /// Détache l'un de mes joueurs de son compte ami.
  Future<String?> unlink(String playerId) => _call(
    () => _db.rpc(
      'unlink',
      params: {'p_owner': user!.id, 'p_player_id': playerId},
    ),
  );

  /// Retire de mes stats une session saisie par un ami.
  Future<String?> excludeShared(Session s) {
    final cut = s.id.indexOf(':');
    return _call(
      () => _db.from('link_exclusions').insert({
        'user_id': user!.id,
        'owner_id': s.id.substring(0, cut),
        'session_id': s.id.substring(cut + 1),
      }),
    );
  }

  /// Enregistre mon niveau sur le compte (null : aucun). Demande d'être en
  /// ligne : en cas d'échec, rien ne change.
  Future<String?> setLevel(int? level) async {
    final uid = user!.id;
    final err = await _call(
      () => _db.from('profiles').update({'level': level}).eq('id', uid),
    );
    // Déconnecté ou changé de compte entre-temps : ce niveau n'est plus le mien.
    if (err == null && user?.id == uid) {
      store.myLevel = level;
      store.commit();
    }
    return err;
  }

  Future<String?> removeFriend(String friendId) {
    final uid = user!.id;
    return _call(
      () => _db
          .from('friendships')
          .delete()
          .or(
            'and(user_a.eq.$uid,user_b.eq.$friendId),'
            'and(user_a.eq.$friendId,user_b.eq.$uid)',
          ),
    );
  }

  Future<String?> _call(
    Future<dynamic> Function() action, {
    Map<String, String> errors = const {},
  }) async {
    try {
      await action();
    } on PostgrestException catch (e) {
      debugPrint('Erreur du compte : ${e.message}');
      return errors[e.message] ??
          'Une erreur est survenue. Réessaie plus tard.';
    } catch (e) {
      return 'Connexion impossible. Réessaie plus tard.';
    }
    await sync();
    return null;
  }
}
