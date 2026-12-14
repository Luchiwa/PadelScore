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
