import 'dart:math';

import 'models.dart';

class DatedMatch {
  const DatedMatch(this.date, this.place, this.match);

  final DateTime date;
  final String place;
  final PadelMatch match;
}

/// Tous les matchs des sessions, du plus ancien au plus récent.
List<DatedMatch> flattenMatches(Iterable<Session> sessions, {DateTime? from}) {
  final sorted =
      sessions.where((s) => from == null || !s.date.isBefore(from)).toList()
        ..sort((a, b) => a.date.compareTo(b.date));
  return [
    for (final s in sorted)
      for (final m in s.matches) DatedMatch(s.date, s.placeName, m),
  ];
}

/// Matchs d'une ligue : ceux dont tous les joueurs en sont membres.
List<DatedMatch> leagueMatches(
  List<DatedMatch> matches,
  Iterable<String> memberIds,
) {
  final members = memberIds.toSet();
  return [
    for (final dm in matches)
      if (dm.match.teamA.isNotEmpty &&
          dm.match.teamB.isNotEmpty &&
          dm.match.teamA.every(members.contains) &&
          dm.match.teamB.every(members.contains))
        dm,
  ];
}

class Tally {
  int matchesWon = 0;
  int matchesLost = 0;
  int matchesDrawn = 0;
  int setsWon = 0;
  int setsLost = 0;
  int gamesWon = 0;
  int gamesLost = 0;

  int get matches => matchesWon + matchesLost + matchesDrawn;
  int get sets => setsWon + setsLost;
  int get games => gamesWon + gamesLost;

  double? get matchPct => matches == 0 ? null : matchesWon / matches;
  double? get setPct => sets == 0 ? null : setsWon / sets;
  double? get gamePct => games == 0 ? null : gamesWon / games;

  void add(PadelMatch m, bool onTeamA) {
    final r = onTeamA ? m.result : -m.result;
    if (r > 0) {
      matchesWon++;
    } else if (r < 0) {
      matchesLost++;
    } else {
      matchesDrawn++;
    }
    setsWon += onTeamA ? m.setsA : m.setsB;
    setsLost += onTeamA ? m.setsB : m.setsA;
    gamesWon += onTeamA ? m.gamesA : m.gamesB;
    gamesLost += onTeamA ? m.gamesB : m.gamesA;
  }
}

class PlayerStats {
  final total = Tally();
  final partners = <String, Tally>{};
  final opponents = <String, Tally>{};
  final places = <String, Tally>{};

  /// Résultats du joueur dans l'ordre chronologique : 1, -1 ou 0.
  final results = <int>[];

  /// Série en cours : positive = victoires, négative = défaites.
  int currentStreak = 0;
  int bestWinStreak = 0;

  DatedMatch? biggestWin;
  int biggestWinDiff = 0;

  /// A gagné au moins un set sans perdre un jeu.
  bool hasBagel = false;
}

PlayerStats computeStats(String playerId, List<DatedMatch> matches) {
  final st = PlayerStats();
  for (final dm in matches) {
    final m = dm.match;
    final onA = m.teamA.contains(playerId);
    if (!onA && !m.teamB.contains(playerId)) continue;

    st.total.add(m, onA);
    for (final p in onA ? m.teamA : m.teamB) {
      if (p != playerId) st.partners.putIfAbsent(p, Tally.new).add(m, onA);
    }
    for (final o in onA ? m.teamB : m.teamA) {
      st.opponents.putIfAbsent(o, Tally.new).add(m, onA);
    }
    if (dm.place.isNotEmpty) {
      st.places.putIfAbsent(dm.place, Tally.new).add(m, onA);
    }

    final r = onA ? m.result : -m.result;
    st.results.add(r);
    if (r == 0) {
      st.currentStreak = 0;
    } else if (r > 0) {
      st.currentStreak = st.currentStreak > 0 ? st.currentStreak + 1 : 1;
    } else {
      st.currentStreak = st.currentStreak < 0 ? st.currentStreak - 1 : -1;
    }
    st.bestWinStreak = max(st.bestWinStreak, st.currentStreak);

    final diff = onA ? m.gamesA - m.gamesB : m.gamesB - m.gamesA;
    if (r > 0 && diff > st.biggestWinDiff) {
      st.biggestWinDiff = diff;
      st.biggestWin = dm;
    }
    for (final s in m.sets) {
      final mine = onA ? s.a : s.b;
      final theirs = onA ? s.b : s.a;
      if (mine >= 4 && theirs == 0) st.hasBagel = true;
    }
  }
  return st;
}

const eloStart = 1000.0;

/// Points en jeu pendant les [eloPlacementMatches] premiers matchs d'un
/// joueur (placement), puis ensuite.
const eloPlacementStake = 40.0;
const eloStake = 20.0;
const eloPlacementMatches = 5;

/// Revanches : même duo contre même duo à moins de tant de jours.
const eloRematchDays = 30;

/// Détail du calcul d'un match pour un joueur, pour l'expliquer.
class EloDetail {
  const EloDetail({
    required this.match,
    required this.onA,
    required this.chance,
    required this.stake,
    required this.score,
    required this.rematch,
  });

  final DatedMatch match;
  final bool onA;

  /// Chances de gagner de son équipe avant le match (0 à 1).
  final double chance;

  /// Points en jeu : placement ou non.
  final double stake;

  /// Coefficient du score (0,5 au coude-à-coude, 1,5 écrasant).
  final double score;

  /// Coefficient de revanche (1, 0,75 ou 0,5).
  final double rematch;

  /// 1 gagné, 0 égalité, -1 perdu, du point de vue du joueur.
  int get result => onA ? match.match.result : -match.match.result;

  /// Variation avant les coefficients : points en jeu × (résultat − chances).
  double get base => stake * ((result + 1) / 2 - chance);

  double get delta => base * score * rematch;
}

class EloResult {
  final ratings = <String, double>{};

  /// Classement après chaque match joué, par joueur.
  final history = <String, List<double>>{};

  /// Variation du dernier match joué, par joueur.
  final lastDelta = <String, double>{};

  /// Détail du dernier match joué, par joueur.
  final lastDetail = <String, EloDetail>{};

  /// Identifiants classés du meilleur au moins bon.
  List<String> get ranking =>
      ratings.keys.toList()..sort((a, b) => ratings[b]!.compareTo(ratings[a]!));
}

/// Coefficient du score d'après la part de jeux du vainqueur : de 0,5
/// (moitié des jeux ou moins, égalité) à 1,5 (tous les jeux).
double eloScoreFactor(PadelMatch m) {
  final total = m.gamesA + m.gamesB;
  if (m.result == 0 || total == 0) return 0.5;
  final share = (m.result > 0 ? m.gamesA : m.gamesB) / total;
  return (2 * share - 0.5).clamp(0.5, 1.5);
}

/// Jours de calendrier entre deux dates (insensible aux heures et au
/// changement d'heure).
int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// Elo par équipe, inspiré des classements de jeux et de Playtomic :
/// - chances d'une équipe d'après la moyenne de ses joueurs ;
/// - points en jeu plus forts pendant le placement de chaque joueur ;
/// - variation modulée par l'écart au score ;
/// - revanches contre le même duo dans les 30 jours moins payées.
EloResult computeElo(List<DatedMatch> matches) {
  final elo = EloResult();
  final played = <String, int>{};
  // Matchs récents par affiche (les deux duos, sans ordre ni côté).
  final meetings = <String, List<DateTime>>{};
  double rating(String id) => elo.ratings[id] ?? eloStart;
  double avg(List<String> team) =>
      team.map(rating).reduce((a, b) => a + b) / team.length;
  String duo(List<String> team) => ([...team]..sort()).join('+');

  for (final dm in matches) {
    final m = dm.match;
    if (m.teamA.isEmpty || m.teamB.isEmpty) continue;
    final chanceA = 1 / (1 + pow(10, (avg(m.teamB) - avg(m.teamA)) / 400));
    final score = eloScoreFactor(m);
    final key = ([duo(m.teamA), duo(m.teamB)]..sort()).join(' vs ');
    final recent = (meetings[key] ?? [])
        .where((d) => _daysBetween(d, dm.date) < eloRematchDays)
        .toList();
    final rematch = switch (recent.length) {
      0 => 1.0,
      1 => 0.75,
      _ => 0.5,
    };
    meetings[key] = [...recent, dm.date];

    final details = <String, EloDetail>{
      for (final (team, onA) in [(m.teamA, true), (m.teamB, false)])
        for (final id in team)
          id: EloDetail(
            match: dm,
            onA: onA,
            chance: onA ? chanceA : 1 - chanceA,
            stake: (played[id] ?? 0) < eloPlacementMatches
                ? eloPlacementStake
                : eloStake,
            score: score,
            rematch: rematch,
          ),
    };
    for (final MapEntry(key: id, value: d) in details.entries) {
      final r = rating(id) + d.delta;
      elo.ratings[id] = r;
      elo.history.putIfAbsent(id, () => [eloStart]).add(r);
      elo.lastDelta[id] = d.delta;
      elo.lastDetail[id] = d;
      played[id] = (played[id] ?? 0) + 1;
    }
  }
  return elo;
}

/// Bilan de chaque paire de joueurs ayant joué ensemble (clé : ids triés).
Map<String, Tally> computePairs(List<DatedMatch> matches) {
  final pairs = <String, Tally>{};
  for (final dm in matches) {
    void add(List<String> team, bool onA) {
      if (team.length != 2) return;
      final key = (List<String>.from(team)..sort()).join('|');
      pairs.putIfAbsent(key, Tally.new).add(dm.match, onA);
    }

    add(dm.match.teamA, true);
    add(dm.match.teamB, false);
  }
  return pairs;
}

class Badge {
  const Badge(this.short, this.label, this.unlocked);

  final String short;
  final String label;
  final bool unlocked;
}

List<Badge> computeBadges(PlayerStats st) => [
  Badge('1', '1re victoire', st.total.matchesWon >= 1),
  Badge('10', '10 matchs', st.total.matches >= 10),
  Badge('50', '50 matchs', st.total.matches >= 50),
  Badge('×5', '5 d\'affilée', st.bestWinStreak >= 5),
  Badge('6-0', 'Roue de vélo', st.hasBagel),
  Badge('25V', '25 victoires', st.total.matchesWon >= 25),
];
