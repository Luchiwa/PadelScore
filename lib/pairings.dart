import 'models.dart';

/// Deux équipes : [a] est l'équipe 1, [b] l'équipe 2.
typedef Pairing = ({List<String> a, List<String> b});

/// Les 3 façons de former deux paires avec 4 joueurs, le 1er joueur
/// toujours avec le 2e, puis le 3e, puis le 4e.
const _pairings = [
  [0, 1, 2, 3],
  [0, 2, 1, 3],
  [0, 3, 1, 2],
];

/// Nouvelle session avec les joueurs, le lieu et le format de [old], datée
/// du jour de [now] à l'heure de [old]. Les joueurs supprimés depuis (absents
/// de [knownPlayers]) sont retirés. Le match 1 reprend les paires du dernier
/// match, scores vides, s'il est encore complet.
Session replaySession(
  Session old, {
  required String id,
  required DateTime now,
  required Set<String> knownPlayers,
}) {
  final players = old.playerIds.where(knownPlayers.contains).toList();
  final last = old.matches.isEmpty ? null : old.matches.last;
  final complete =
      last != null && [...last.teamA, ...last.teamB].every(players.contains);
  return Session(
    id: id,
    date: DateTime(
      now.year,
      now.month,
      now.day,
      old.date.hour,
      old.date.minute,
    ),
    placeName: old.placeName,
    placeAddress: old.placeAddress,
    playerIds: players,
    gamesPerSet: old.gamesPerSet,
    matches: [if (complete) rematch(last)],
  );
}

/// Un nouveau match avec les mêmes équipes que [m], un set vide.
PadelMatch rematch(PadelMatch m) =>
    PadelMatch(teamA: [...m.teamA], teamB: [...m.teamB], sets: [SetScore()]);

/// Rang de la combinaison jouée par [m] parmi [_pairings], -1 si [m] n'est
/// pas un double avec ces 4 joueurs.
int _pairingIndex(List<String> players, PadelMatch m) {
  if (m.teamA.length != 2 || m.teamB.length != 2) return -1;
  final team = m.teamA.contains(players[0]) ? m.teamA : m.teamB;
  if (!team.contains(players[0])) return -1;
  final partner = team.firstWhere((id) => id != players[0], orElse: () => '');
  final others = m.teamA.contains(players[0]) ? m.teamB : m.teamA;
  final i = players.indexOf(partner) - 1;
  if (i < 0) return -1;
  final rest = [for (final k in _pairings[i].skip(2)) players[k]];
  return rest.every(others.contains) ? i : -1;
}

Pairing _pairing(List<String> players, int i) {
  final q = _pairings[i];
  return (a: [players[q[0]], players[q[1]]], b: [players[q[2]], players[q[3]]]);
}

/// La combinaison suivante pour le match [m], le 1er joueur restant du même
/// côté. Null hors double à 4 joueurs.
Pairing? swapPairs(List<String> players, PadelMatch m) {
  if (players.length != 4) return null;
  final next = _pairing(players, (_pairingIndex(players, m) + 1) % 3);
  return m.teamB.contains(players[0]) ? (a: next.b, b: next.a) : next;
}

/// Les équipes d'un nouveau match : à 4 joueurs, une combinaison pas encore
/// jouée dans [matches], sinon la suivante après le dernier match ; en
/// simple, chacun son tour.
Pairing otherPairs(List<String> players, List<PadelMatch> matches) {
  if (players.length == 4) {
    final played = {for (final m in matches) _pairingIndex(players, m)};
    for (var i = 0; i < 3; i++) {
      if (!played.contains(i)) return _pairing(players, i);
    }
    return _pairing(players, (_pairingIndex(players, matches.last) + 1) % 3);
  }
  final n = matches.length;
  return (
    a: [players[n % players.length]],
    b: [players[(n + 1) % players.length]],
  );
}
