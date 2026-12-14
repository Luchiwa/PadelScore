import 'dart:math';

import 'models.dart';

class DatedMatch {
  const DatedMatch(
    this.date,
    this.place,
    this.match, {
    this.sessionId = '',
    this.gamesPerSet = 6,
  });

  final DateTime date;
  final String place;
  final PadelMatch match;
  final String sessionId;

  /// Jeux pour gagner un set dans la session (6, 9…).
  final int gamesPerSet;
}

/// Tous les matchs des sessions, du plus ancien au plus récent.
List<DatedMatch> flattenMatches(Iterable<Session> sessions, {DateTime? from}) {
  final sorted =
      sessions.where((s) => from == null || !s.date.isBefore(from)).toList()
        ..sort((a, b) => a.date.compareTo(b.date));
  return [
    for (final s in sorted)
      for (final m in s.matches)
        DatedMatch(
          s.date,
          s.placeName,
          m,
          sessionId: s.id,
          gamesPerSet: s.gamesPerSet,
        ),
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

  /// Détail de chaque match joué, par joueur, dans l'ordre.
  final details = <String, List<EloDetail>>{};

  /// Premier match après lequel le joueur était 1er du classement, ses
  /// matchs de placement terminés.
  final firstAt = <String, DatedMatch>{};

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
      elo.details.putIfAbsent(id, () => []).add(d);
      played[id] = (played[id] ?? 0) + 1;
    }
    final best = elo.ratings.values.reduce(max);
    for (final MapEntry(key: id, value: r) in elo.ratings.entries) {
      if (r == best && (played[id] ?? 0) >= eloPlacementMatches) {
        elo.firstAt.putIfAbsent(id, () => dm);
      }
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
  const Badge({
    required this.id,
    required this.category,
    required this.label,
    required this.condition,
    required this.value,
    required this.target,
    this.start = 0,
    this.unlockedBy,
    this.hint,
  });

  final String id;
  final String category;
  final String label;

  /// Ce qu'il faut faire, en une phrase.
  final String condition;

  /// Progression : [value] sur [target].
  final int value;
  final int target;

  /// Point de départ de la progression (1000 pour un classement Elo).
  final int start;

  /// Part du chemin parcouru, de 0 à 1.
  double get progress => ((value - start) / (target - start)).clamp(0, 1);

  /// Match après lequel le badge a été obtenu, null s'il ne l'est pas.
  final DatedMatch? unlockedBy;

  /// Partenaire (id) ou lieu le plus avancé, pour les badges qui en dépendent.
  final String? hint;

  bool get unlocked => unlockedBy != null;
}

/// Définition d'un badge : sa progression d'après l'état courant.
typedef _BadgeDef = (
  String id,
  String category,
  String label,
  String condition,
  int target,
  int Function(_BadgeState s) value,
);

/// Ce qu'on sait d'un joueur après chacun de ses matchs.
class _BadgeState {
  int matches = 0;
  int wins = 0;
  int streak = 0;
  int bestStreak = 0;
  bool darkRun = false;
  bool bagel = false;
  bool bulldozer = false;
  bool remontada = false;
  int tiebreaks = 0;
  bool marathon = false;
  bool exploit = false;
  bool revenge = false;
  double bestRating = eloStart;
  double bestGain = 0;
  final beatenBy = <String>{};
  final partnerMatches = <String, int>{};
  final partnerWins = <String, int>{};
  final placeMatches = <String, int>{};
  final weeks = <DateTime>{};
  int bestWeekRun = 0;
  final sessionMatches = <String, int>{};
  bool night = false;

  static int _max(Map<String, int> m) => m.values.fold(0, max);
}

const _parcours = 'Parcours';
const _series = 'Victoires et séries';
const _scores = 'Scores';
const _ranking = 'Classement';
const _friends = 'Entre amis';
const _court = 'Terrain';

final List<_BadgeDef> _badgeDefs = [
  (
    'first_win',
    _parcours,
    '1re victoire',
    'Gagner un premier match',
    1,
    (s) => s.wins,
  ),
  ('m10', _parcours, '10 matchs', 'Jouer 10 matchs', 10, (s) => s.matches),
  ('m50', _parcours, '50 matchs', 'Jouer 50 matchs', 50, (s) => s.matches),
  ('m100', _parcours, 'Centurion', 'Jouer 100 matchs', 100, (s) => s.matches),
  ('w25', _series, '25 victoires', 'Gagner 25 matchs', 25, (s) => s.wins),
  ('w50', _series, '50 victoires', 'Gagner 50 matchs', 50, (s) => s.wins),
  (
    'streak5',
    _series,
    '5 d\'affilée',
    'Gagner 5 matchs de suite',
    5,
    (s) => s.bestStreak,
  ),
  (
    'streak10',
    _series,
    'Intouchable',
    'Gagner 10 matchs de suite',
    10,
    (s) => s.bestStreak,
  ),
  (
    'dark_run',
    _series,
    'Fin de série noire',
    'Gagner juste après 3 défaites de suite',
    1,
    (s) => s.darkRun ? 1 : 0,
  ),
  (
    'bagel',
    _scores,
    'Roue de vélo',
    'Gagner un set 6-0',
    1,
    (s) => s.bagel ? 1 : 0,
  ),
  (
    'bulldozer',
    _scores,
    'Bulldozer',
    'Gagner un match 6-0 6-0',
    1,
    (s) => s.bulldozer ? 1 : 0,
  ),
  (
    'remontada',
    _scores,
    'Remontada',
    'Gagner après avoir perdu le 1er set',
    1,
    (s) => s.remontada ? 1 : 0,
  ),
  (
    'tiebreak3',
    _scores,
    'Nerfs d\'acier',
    'Gagner 3 sets au tie-break',
    3,
    (s) => s.tiebreaks,
  ),
  (
    'marathon',
    _scores,
    'Marathon',
    'Jouer un match de 30 jeux ou plus',
    1,
    (s) => s.marathon ? 1 : 0,
  ),
  (
    'exploit',
    _ranking,
    'Exploit',
    'Gagner avec moins de 35 % de chances',
    1,
    (s) => s.exploit ? 1 : 0,
  ),
  (
    'revenge',
    _ranking,
    'Revanche',
    'Battre un duo qui t\'avait battu',
    1,
    (s) => s.revenge ? 1 : 0,
  ),
  (
    'summit',
    _ranking,
    'Sommet',
    'Atteindre 1100 Elo',
    1100,
    (s) => s.bestRating.floor(),
  ),
  (
    'on_fire',
    _ranking,
    'En forme',
    'Prendre 50 Elo en 30 jours',
    50,
    (s) => s.bestGain.floor(),
  ),
  (
    'number_one',
    _ranking,
    'Numéro 1',
    'Être 1er du classement global',
    1,
    (_) => 0,
  ),
  (
    'league_king',
    _ranking,
    'Roi de la ligue',
    'Être 1er d\'une ligue d\'au moins 4 joueurs',
    1,
    (_) => 0,
  ),
  (
    'loyal',
    _friends,
    'Fidèle',
    '10 matchs avec le même partenaire',
    10,
    (s) => _BadgeState._max(s.partnerMatches),
  ),
  (
    'duo',
    _friends,
    'Duo de choc',
    '5 victoires avec le même partenaire',
    5,
    (s) => _BadgeState._max(s.partnerWins),
  ),
  (
    'social',
    _friends,
    'Sociable',
    'Jouer avec 10 partenaires différents',
    10,
    (s) => s.partnerMatches.length,
  ),
  (
    'globetrotter',
    _court,
    'Globe-trotter',
    'Jouer dans 3 lieux différents',
    3,
    (s) => s.placeMatches.length,
  ),
  (
    'regular',
    _court,
    'Habitué',
    '10 matchs dans le même lieu',
    10,
    (s) => _BadgeState._max(s.placeMatches),
  ),
  (
    'weekly',
    _court,
    'Assidu',
    'Jouer 4 semaines de suite',
    4,
    (s) => s.bestWeekRun,
  ),
  (
    'big_session',
    _court,
    'Grosse session',
    '5 matchs dans une même session',
    5,
    (s) => _BadgeState._max(s.sessionMatches),
  ),
  (
    'night_owl',
    _court,
    'Oiseau de nuit',
    'Une session commencée à 21 h ou plus',
    1,
    (s) => s.night ? 1 : 0,
  ),
];

/// Clé d'une équipe, sans ordre.
String _teamKey(List<String> team) => ([...team]..sort()).join('+');

/// Lundi de la semaine de [d].
DateTime _monday(DateTime d) => DateTime.utc(
  d.year,
  d.month,
  d.day,
).subtract(Duration(days: d.weekday - 1));

/// Les 28 badges de [playerId] d'après tous ses [matches] (chronologiques),
/// [elo] calculé sur ces mêmes matchs et l'Elo de chaque ligue d'au moins
/// 4 joueurs ([leagueElos]).
List<Badge> computeBadges(
  String playerId,
  List<DatedMatch> matches,
  EloResult elo, {
  List<EloResult> leagueElos = const [],
}) {
  final s = _BadgeState();
  final unlocked = <String, DatedMatch>{};
  // Détail Elo et classement après le match, par match du joueur.
  final eloOf = Map<PadelMatch, (EloDetail, double)>.identity();
  final details = elo.details[playerId] ?? const <EloDetail>[];
  final history = elo.history[playerId] ?? const <double>[];
  for (var i = 0; i < details.length; i++) {
    eloOf[details[i].match.match] = (details[i], history[i + 1]);
  }
  // Classements datés, pour « En forme ».
  final ratings = <(DateTime, double)>[];

  for (final dm in matches) {
    final m = dm.match;
    final onA = m.teamA.contains(playerId);
    if (!onA && !m.teamB.contains(playerId)) continue;
    final mine = onA ? m.teamA : m.teamB;
    final theirs = onA ? m.teamB : m.teamA;
    final r = onA ? m.result : -m.result;
    final sets = [for (final x in m.sets) onA ? (x.a, x.b) : (x.b, x.a)];

    s.matches++;
    if (r > 0) {
      s.wins++;
      if (s.streak <= -3) s.darkRun = true;
      s.streak = s.streak > 0 ? s.streak + 1 : 1;
    } else {
      s.streak = r < 0 ? (s.streak < 0 ? s.streak - 1 : -1) : 0;
    }
    s.bestStreak = max(s.bestStreak, s.streak);

    if (sets.any((x) => x.$1 >= 4 && x.$2 == 0)) s.bagel = true;
    if (r > 0 &&
        sets.length >= 2 &&
        sets.every((x) => x.$1 >= 4 && x.$2 == 0)) {
      s.bulldozer = true;
    }
    if (r > 0 && sets.isNotEmpty && sets.first.$1 < sets.first.$2) {
      s.remontada = true;
    }
    s.tiebreaks += sets
        .where((x) => x.$1 == dm.gamesPerSet + 1 && x.$2 == dm.gamesPerSet)
        .length;
    if (m.gamesA + m.gamesB >= 30) s.marathon = true;

    final against = _teamKey(theirs);
    if (r < 0) s.beatenBy.add(against);
    if (r > 0 && s.beatenBy.contains(against)) s.revenge = true;

    if (eloOf[m] case (final d, final after)) {
      if (d.result > 0 && d.chance < 0.35) s.exploit = true;
      s.bestRating = max(s.bestRating, after);
      ratings.add((dm.date, after - d.delta));
      final low = ratings
          .where((x) => _daysBetween(x.$1, dm.date) <= 30)
          .map((x) => x.$2)
          .reduce(min);
      s.bestGain = max(s.bestGain, after - low);
    }

    for (final p in mine) {
      if (p == playerId) continue;
      s.partnerMatches[p] = (s.partnerMatches[p] ?? 0) + 1;
      if (r > 0) s.partnerWins[p] = (s.partnerWins[p] ?? 0) + 1;
    }
    if (dm.place.isNotEmpty) {
      s.placeMatches[dm.place] = (s.placeMatches[dm.place] ?? 0) + 1;
    }
    final week = _monday(dm.date);
    s.weeks.add(week);
    var run = 1;
    while (s.weeks.contains(week.subtract(Duration(days: 7 * run)))) {
      run++;
    }
    for (
      var w = week.add(const Duration(days: 7));
      s.weeks.contains(w);
      w = w.add(const Duration(days: 7))
    ) {
      run++;
    }
    s.bestWeekRun = max(s.bestWeekRun, run);
    final session = _sessionKey(dm);
    s.sessionMatches[session] = (s.sessionMatches[session] ?? 0) + 1;
    if (dm.date.hour >= 21) s.night = true;

    for (final (id, _, _, _, target, value) in _badgeDefs) {
      if (value(s) >= target) unlocked.putIfAbsent(id, () => dm);
    }
  }

  if (elo.firstAt[playerId] case final at?) unlocked['number_one'] = at;
  final kings = [for (final l in leagueElos) ?l.firstAt[playerId]]
    ..sort((a, b) => a.date.compareTo(b.date));
  if (kings.isNotEmpty) unlocked['league_king'] = kings.first;

  String? best(Map<String, int> m) => m.isEmpty
      ? null
      : m.entries.reduce((a, b) => b.value > a.value ? b : a).key;

  return [
    for (final (id, category, label, condition, target, value) in _badgeDefs)
      Badge(
        id: id,
        category: category,
        label: label,
        condition: condition,
        value: unlocked.containsKey(id) ? max(value(s), target) : value(s),
        target: target,
        start: id == 'summit' ? eloStart.toInt() : 0,
        unlockedBy: unlocked[id],
        hint: switch (id) {
          'loyal' => best(s.partnerMatches),
          'duo' => best(s.partnerWins),
          'regular' => best(s.placeMatches),
          _ => null,
        },
      ),
  ];
}

/// Une affiche : la paire du joueur contre une paire adverse, toujours les
/// mêmes. Avec un autre partenaire, c'est une autre rivalité.
class Rivalry {
  Rivalry(this.mine, this.theirs);

  /// Mon équipe (moi compris) et l'équipe adverse, identifiants triés.
  final List<String> mine;
  final List<String> theirs;

  final tally = Tally();

  /// Matchs de la rivalité, du plus récent au plus ancien.
  final matches = <DatedMatch>[];

  /// Points Elo gagnés (ou perdus, négatif) dans ces matchs.
  double elo = 0;

  /// Série en cours : positive = victoires, négative = défaites.
  int streak = 0;

  List<String> partners(String playerId) =>
      mine.where((p) => p != playerId).toList();

  /// Jeux gagnés moins jeux perdus dans [dm], de mon côté.
  int margin(DatedMatch dm) {
    final onA = mine.contains(dm.match.teamA.first);
    final m = dm.match;
    return onA ? m.gamesA - m.gamesB : m.gamesB - m.gamesA;
  }

  int _result(DatedMatch dm) {
    final onA = mine.contains(dm.match.teamA.first);
    return onA ? dm.match.result : -dm.match.result;
  }

  /// Défaite la plus serrée (en jeux), la plus récente à égalité.
  DatedMatch? get closestLoss => _extreme(-1, (a, b) => a > b);

  /// Victoire la plus large, la plus récente à égalité.
  DatedMatch? get biggestWin => _extreme(1, (a, b) => a > b);

  DatedMatch? _extreme(int result, bool Function(int, int) better) {
    DatedMatch? best;
    for (final dm in matches) {
      if (_result(dm) != result) continue;
      if (best == null || better(margin(dm), margin(best))) best = dm;
    }
    return best;
  }
}

/// Rivalités de [playerId], de la plus jouée à la moins jouée (la plus
/// récente d'abord à égalité). [elo] doit venir des mêmes sessions.
List<Rivalry> computeRivalries(
  String playerId,
  List<DatedMatch> matches,
  EloResult elo,
) {
  final deltaOf = Map<PadelMatch, double>.identity();
  for (final d in elo.details[playerId] ?? const <EloDetail>[]) {
    deltaOf[d.match.match] = d.delta;
  }
  final byKey = <String, Rivalry>{};
  for (final dm in matches) {
    final m = dm.match;
    final onA = m.teamA.contains(playerId);
    if (!onA && !m.teamB.contains(playerId)) continue;
    final theirs = onA ? m.teamB : m.teamA;
    if (theirs.isEmpty) continue;
    final mine = onA ? m.teamA : m.teamB;
    final key = '${_teamKey(mine)} / ${_teamKey(theirs)}';
    final r = byKey.putIfAbsent(
      key,
      () => Rivalry([...mine]..sort(), [...theirs]..sort()),
    );
    r.tally.add(m, onA);
    r.matches.insert(0, dm);
    r.elo += deltaOf[m] ?? 0;
    final res = onA ? m.result : -m.result;
    r.streak = res == 0
        ? 0
        : res > 0
        ? (r.streak > 0 ? r.streak + 1 : 1)
        : (r.streak < 0 ? r.streak - 1 : -1);
  }
  return byKey.values.toList()..sort((a, b) {
    final n = b.tally.matches.compareTo(a.tally.matches);
    return n != 0 ? n : b.matches.first.date.compareTo(a.matches.first.date);
  });
}

/// Rivalités jouées au moins ce nombre de fois pour les cartes de Stats.
const rivalryMinMatches = 3;

/// Les cartes de Stats : pire bilan (plus de défaites que de victoires),
/// meilleur bilan (l'inverse) et duel le plus serré parmi les autres. Les
/// nuls ne comptent ni pour ni contre.
({Rivalry? nemesis, Rivalry? favorite, Rivalry? closest}) rivalryHighlights(
  List<Rivalry> rivalries,
) {
  final ok = rivalries
      .where((r) => r.tally.matches >= rivalryMinMatches)
      .toList();
  int balance(Rivalry r) => r.tally.matchesWon - r.tally.matchesLost;
  // Bilan rapporté au nombre de matchs, puis part des jeux.
  int byPct(Rivalry a, Rivalry b) {
    final c = (balance(a) / a.tally.matches).compareTo(
      balance(b) / b.tally.matches,
    );
    return c != 0 ? c : a.tally.gamePct!.compareTo(b.tally.gamePct!);
  }

  final losing = ok.where((r) => balance(r) < 0).toList()..sort(byPct);
  final winning = ok.where((r) => balance(r) > 0).toList()..sort(byPct);
  final nemesis = losing.firstOrNull;
  final favorite = winning.lastOrNull;
  double gap(Rivalry r) => (r.tally.gamePct! - 0.5).abs();
  final rest = ok.where((r) => r != nemesis && r != favorite).toList()
    ..sort((a, b) {
      final c = (a.tally.matchesWon - a.tally.matchesLost).abs().compareTo(
        (b.tally.matchesWon - b.tally.matchesLost).abs(),
      );
      return c != 0 ? c : gap(a).compareTo(gap(b));
    });
  return (nemesis: nemesis, favorite: favorite, closest: rest.firstOrNull);
}

/// Session d'un match : son id, ou sa date et son lieu s'il n'en a pas.
String _sessionKey(DatedMatch dm) => dm.sessionId.isEmpty
    ? '${dm.date.toIso8601String()}|${dm.place}'
    : dm.sessionId;

/// Places gagnées (positif) ou perdues (négatif) par chaque joueur à la
/// dernière session de [matches], entre le classement Elo d'avant et celui
/// d'après. Un joueur classé seulement depuis n'y est pas ; vide s'il n'y a
/// pas de session avant.
Map<String, int> rankMoves(List<DatedMatch> matches) {
  if (matches.isEmpty) return {};
  final last = _sessionKey(matches.last);
  final before = [
    for (final dm in matches)
      if (_sessionKey(dm) != last) dm,
  ];
  if (before.isEmpty) return {};
  final was = computeElo(before).ranking;
  final now = computeElo(matches).ranking;
  return {
    for (final (i, id) in now.indexed)
      if (was.contains(id)) id: was.indexOf(id) - i,
  };
}

/// Premier mois qui a un récap : avant, trop peu de données.
final recapFirstMonth = DateTime(2026, 12);

/// Matchs à jouer dans un mois pour avoir son récap.
const recapMinMatches = 2;

bool _inMonth(DateTime d, DateTime month) =>
    d.year == month.year && d.month == month.month;

/// « 2026-12 » : le mois d'un récap, pour se souvenir de la carte fermée.
String recapKey(DateTime month) =>
    '${month.year}-${month.month.toString().padLeft(2, '0')}';

/// Le récap d'un mois pour un joueur.
class MonthRecap {
  MonthRecap(this.month);

  /// Le 1er du mois.
  final DateTime month;
  final tally = Tally();
  int sessions = 0;

  /// Classement Elo avant le premier match du mois et après le dernier.
  double eloFrom = eloStart;
  double eloTo = eloStart;

  /// Le mois précédent, null s'il n'a aucun match.
  Tally? previous;

  /// Partenaire le plus joué du mois (au moins 2 matchs).
  ({String id, Tally tally})? duo;

  /// Plus large victoire du mois, sinon défaite la plus serrée.
  DatedMatch? highlight;
  bool highlightWon = false;

  /// Badges débloqués dans le mois.
  List<Badge> badges = [];

  /// Paire adverse la plus jouée du mois (au moins 2 matchs), et le bilan
  /// contre elle depuis le début jusqu'à la fin du mois.
  Rivalry? rivalry;
  Tally? rivalryAll;
}

/// Récap de [month] pour [playerId]. [elo] : classement global calculé sur
/// [matches] ; [badges] : ceux du joueur, datés par `unlockedBy`.
MonthRecap computeMonthRecap(
  String playerId,
  List<DatedMatch> matches,
  EloResult elo,
  DateTime month, {
  List<Badge> badges = const [],
}) {
  final r = MonthRecap(DateTime(month.year, month.month));
  bool plays(DatedMatch dm) =>
      dm.match.teamA.contains(playerId) || dm.match.teamB.contains(playerId);
  final inMonth = [
    for (final dm in matches)
      if (plays(dm) && _inMonth(dm.date, month)) dm,
  ];
  final st = computeStats(playerId, inMonth);
  r.tally
    ..matchesWon = st.total.matchesWon
    ..matchesLost = st.total.matchesLost
    ..matchesDrawn = st.total.matchesDrawn
    ..setsWon = st.total.setsWon
    ..setsLost = st.total.setsLost
    ..gamesWon = st.total.gamesWon
    ..gamesLost = st.total.gamesLost;
  r.sessions = {for (final dm in inMonth) _sessionKey(dm)}.length;

  // Elo : history[i] est le classement avant le i-ème match du joueur.
  final details = elo.details[playerId] ?? const <EloDetail>[];
  final history = elo.history[playerId] ?? const <double>[];
  final idx = [
    for (var i = 0; i < details.length; i++)
      if (_inMonth(details[i].match.date, month)) i,
  ];
  if (idx.isNotEmpty) {
    r.eloFrom = history[idx.first];
    r.eloTo = history[idx.last + 1];
  }

  final prevMonth = DateTime(month.year, month.month - 1);
  final prev = [
    for (final dm in matches)
      if (plays(dm) && _inMonth(dm.date, prevMonth)) dm,
  ];
  if (prev.isNotEmpty) r.previous = computeStats(playerId, prev).total;

  final partners =
      st.partners.entries
          .where((e) => e.value.matches >= recapMinMatches)
          .toList()
        ..sort((a, b) => b.value.matches.compareTo(a.value.matches));
  if (partners.firstOrNull case final p?) {
    r.duo = (id: p.key, tally: p.value);
  }

  // Victoire la plus large en jeux (même gagnée avec moins de jeux),
  // sinon la défaite la plus serrée.
  int margin(DatedMatch dm) {
    final m = dm.match;
    return m.teamA.contains(playerId)
        ? m.gamesA - m.gamesB
        : m.gamesB - m.gamesA;
  }

  int result(DatedMatch dm) =>
      dm.match.teamA.contains(playerId) ? dm.match.result : -dm.match.result;
  for (final want in [1, -1]) {
    for (final dm in inMonth) {
      if (result(dm) != want) continue;
      if (r.highlight == null || margin(dm) > margin(r.highlight!)) {
        r.highlight = dm;
      }
    }
    if (r.highlight != null) {
      r.highlightWon = want > 0;
      break;
    }
  }

  r.badges = [
    for (final b in badges)
      if (b.unlockedBy case final by? when _inMonth(by.date, month)) b,
  ];

  final rivals = computeRivalries(playerId, inMonth, elo);
  if (rivals.firstOrNull case final top?
      when top.tally.matches >= recapMinMatches) {
    r.rivalry = top;
    final end = DateTime(month.year, month.month + 1);
    final upTo = [
      for (final dm in matches)
        if (dm.date.isBefore(end)) dm,
    ];
    final all = computeRivalries(playerId, upTo, elo);
    r.rivalryAll = all
        .firstWhere(
          (x) =>
              _teamKey(x.mine) == _teamKey(top.mine) &&
              _teamKey(x.theirs) == _teamKey(top.theirs),
        )
        .tally;
  }
  return r;
}

int _matchesIn(String playerId, List<DatedMatch> matches, DateTime month) =>
    matches
        .where(
          (dm) =>
              _inMonth(dm.date, month) &&
              (dm.match.teamA.contains(playerId) ||
                  dm.match.teamB.contains(playerId)),
        )
        .length;

/// Mois qui ont un récap, du plus récent au plus ancien : depuis
/// [recapFirstMonth] jusqu'au mois de [now], au moins [recapMinMatches]
/// matchs joués.
List<DateTime> recapMonths(
  String playerId,
  List<DatedMatch> matches,
  DateTime now,
) => [
  for (
    var m = DateTime(now.year, now.month);
    !m.isBefore(recapFirstMonth);
    m = DateTime(m.year, m.month - 1)
  )
    if (_matchesIn(playerId, matches, m) >= recapMinMatches) m,
];

/// Mois dont la carte s'affiche sur l'accueil à [now] : le mois précédent,
/// du 1er au 7, s'il a son récap et que sa carte n'a pas été fermée
/// ([dismissed] : `recapKey` du dernier mois fermé).
DateTime? homeRecapMonth(
  String playerId,
  List<DatedMatch> matches,
  DateTime now,
  String? dismissed,
) {
  if (now.day > 7) return null;
  final prev = DateTime(now.year, now.month - 1);
  if (prev.isBefore(recapFirstMonth)) return null;
  if (recapKey(prev) == dismissed) return null;
  if (_matchesIn(playerId, matches, prev) < recapMinMatches) return null;
  return prev;
}
