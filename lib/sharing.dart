import 'models.dart';

/// Fusionne dans [local] les éléments lus sur le compte.
///
/// - absent du compte et pas en attente d'envoi : supprimé ailleurs, on
///   l'enlève ;
/// - présent sur le compte et inconnu ici : on l'ajoute (sauf si on vient de
///   le supprimer) ;
/// - présent des deux côtés : la version locale gagne si elle attend son
///   envoi, sinon celle du compte.
void mergeRemote<T>({
  required String prefix,
  required List<T> local,
  required Map<String, T> remote,
  required String Function(T) idOf,
  required Set<String> dirty,
  required Set<String> tombstones,
}) {
  String key(String id) => '$prefix:$id';
  local.removeWhere(
    (x) => !remote.containsKey(idOf(x)) && !dirty.contains(key(idOf(x))),
  );
  for (final e in remote.entries) {
    if (tombstones.contains(key(e.key))) continue;
    final i = local.indexWhere((x) => idOf(x) == e.key);
    if (i < 0) {
      local.add(e.value);
    } else if (!dirty.contains(key(e.key))) {
      local[i] = e.value;
    }
  }
}

/// Identifiant local d'un joueur qui n'existe que chez un ami.
String foreignId(String ownerId, String playerId) => '$ownerId:$playerId';

/// Traduit les joueurs d'un ami vers les miens.
///
/// [ownerPlayers] : joueurs de l'ami. [ownerMePlayerId] : celui qui le
/// représente lui-même. [myPlayers] : mes joueurs. Un joueur de l'ami devient :
/// moi s'il m'est rattaché ; mon joueur rattaché au même compte s'il y en a
/// un ; sinon un joueur « étranger » préfixé par l'identifiant de l'ami.
String Function(String) playerMapper({
  required String myUserId,
  required String myMeId,
  required String ownerId,
  required String? ownerMePlayerId,
  required List<Player> ownerPlayers,
  required List<Player> myPlayers,
}) {
  final mineByUser = {
    for (final p in myPlayers)
      if (p.linkStatus == 'accepted' && p.linkedUserId != null)
        p.linkedUserId!: p.id,
  };
  final map = <String, String>{};
  for (final p in ownerPlayers) {
    final user = p.id == ownerMePlayerId
        ? ownerId
        : (p.linkStatus == 'accepted' ? p.linkedUserId : null);
    if (user == myUserId) {
      map[p.id] = myMeId;
    } else if (mineByUser[user] != null) {
      map[p.id] = mineByUser[user]!;
    }
  }
  return (id) => map[id] ?? foreignId(ownerId, id);
}

/// Copie d'une session d'un ami, avec mes identifiants de joueurs.
Session mapSharedSession(
  Session s, {
  required String ownerId,
  required String ownerName,
  required String Function(String) mapId,
}) => Session(
  id: foreignId(ownerId, s.id),
  sharedBy: ownerName,
  date: s.date,
  placeName: s.placeName,
  placeAddress: s.placeAddress,
  gamesPerSet: s.gamesPerSet,
  playerIds: s.playerIds.map(mapId).toList(),
  matches: [
    for (final m in s.matches)
      PadelMatch(
        teamA: m.teamA.map(mapId).toList(),
        teamB: m.teamB.map(mapId).toList(),
        sets: [for (final x in m.sets) SetScore(x.a, x.b)],
      ),
  ],
);

/// Vrai si [s] tombe le même jour qu'une de mes sessions : doublon probable.
bool sameDayAsAny(Session s, Iterable<Session> mine) => mine.any(
  (o) =>
      o.date.year == s.date.year &&
      o.date.month == s.date.month &&
      o.date.day == s.date.day,
);

/// Situation des données du téléphone à la connexion d'un compte.
enum AccountChange {
  /// Jamais synchronisé : les données du téléphone montent sur le compte.
  guest,

  /// Même compte qu'avant : fusion normale.
  same,

  /// Données d'un autre compte : remplacées par celles du compte connecté.
  other,
}

AccountChange accountChange(String? syncedUserId, String userId) =>
    syncedUserId == null
    ? AccountChange.guest
    : (syncedUserId == userId ? AccountChange.same : AccountChange.other);

/// Vrai s'il faut l'accord de l'utilisateur avant de remplacer les données
/// d'un autre compte qui contiennent [pending] modifications non envoyées.
bool needsSwitchConfirmation(AccountChange change, int pending) =>
    change == AccountChange.other && pending > 0;

/// Remplace le joueur [oldId] par [newId] dans les sessions et les ligues.
/// Renvoie les clés de synchronisation ('s:id', 'l:id') modifiées.
Set<String> replacePlayer(
  String oldId,
  String newId, {
  required List<Session> sessions,
  required List<League> leagues,
}) {
  List<String> swap(List<String> ids) => [
    for (final id in ids) id == oldId ? newId : id,
  ];
  final changed = <String>{};
  for (final s in sessions) {
    if (!s.playerIds.contains(oldId)) continue;
    s.playerIds = swap(s.playerIds);
    for (final m in s.matches) {
      m.teamA = swap(m.teamA);
      m.teamB = swap(m.teamB);
    }
    changed.add('s:${s.id}');
  }
  for (final l in leagues) {
    if (!l.playerIds.contains(oldId)) continue;
    l.playerIds = swap(l.playerIds).toSet().toList();
    changed.add('l:${l.id}');
  }
  return changed;
}

/// Ce qu'une synchronisation envoie : retiré des listes d'attente dès le
/// départ, pour qu'une modification faite pendant l'envoi y revienne et
/// parte à la synchronisation suivante.
class Outbox {
  Outbox.take(this._dirty, this._tombstones)
    : pushed = Set.of(_dirty),
      dead = Set.of(_tombstones) {
    _dirty.removeAll(pushed);
    _tombstones.removeAll(dead);
  }

  final Set<String> _dirty;
  final Set<String> _tombstones;
  final Set<String> pushed;
  final Set<String> dead;

  /// Échec de l'envoi : tout repart en attente, sauf ce qui a été supprimé
  /// (ou recréé) entre-temps.
  void restore() {
    _dirty.addAll(pushed.where((k) => !_tombstones.contains(k)));
    _tombstones.addAll(dead.where((k) => !_dirty.contains(k)));
  }
}

/// Niveau déclaré d'un joueur : le mien pour « moi », celui de l'ami pour un
/// joueur rattaché (rattachement accepté) ; sinon aucun.
int? playerLevel(
  String playerId, {
  required String? meId,
  required int? myLevel,
  required List<Player> players,
  required Map<String, int?> friendLevels,
}) {
  if (playerId == meId) return myLevel;
  final p = players.where((p) => p.id == playerId).firstOrNull;
  if (p?.linkStatus != 'accepted' || p?.linkedUserId == null) return null;
  return friendLevels[p!.linkedUserId];
}
