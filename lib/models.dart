import 'dart:math';

final _rng = Random();

String newId() =>
    '${DateTime.now().microsecondsSinceEpoch}-${_rng.nextInt(1 << 32)}';

class Player {
  Player({required this.id, required this.name});

  final String id;
  String name;

  factory Player.fromJson(Map<String, dynamic> j) =>
      Player(id: j['id'] as String, name: j['name'] as String);

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

class SetScore {
  SetScore([this.a = 0, this.b = 0]);

  int a;
  int b;

  factory SetScore.fromJson(Map<String, dynamic> j) =>
      SetScore(j['a'] as int, j['b'] as int);

  Map<String, dynamic> toJson() => {'a': a, 'b': b};
}

class PadelMatch {
  PadelMatch({required this.teamA, required this.teamB, required this.sets});

  /// Identifiants des joueurs (1 en simple, 2 en double).
  List<String> teamA;
  List<String> teamB;
  List<SetScore> sets;

  int get setsA => sets.where((s) => s.a > s.b).length;
  int get setsB => sets.where((s) => s.b > s.a).length;
  int get gamesA => sets.fold(0, (sum, s) => sum + s.a);
  int get gamesB => sets.fold(0, (sum, s) => sum + s.b);

  /// 1 si l'équipe A gagne, -1 si l'équipe B gagne, 0 en cas d'égalité.
  /// Départage aux sets, puis aux jeux.
  int get result {
    if (setsA != setsB) return setsA > setsB ? 1 : -1;
    if (gamesA != gamesB) return gamesA > gamesB ? 1 : -1;
    return 0;
  }

  factory PadelMatch.fromJson(Map<String, dynamic> j) => PadelMatch(
    teamA: List<String>.from(j['teamA'] as List),
    teamB: List<String>.from(j['teamB'] as List),
    sets: [
      for (final s in j['sets'] as List)
        SetScore.fromJson(s as Map<String, dynamic>),
    ],
  );

  Map<String, dynamic> toJson() => {
    'teamA': teamA,
    'teamB': teamB,
    'sets': [for (final s in sets) s.toJson()],
  };
}

class Session {
  Session({
    required this.id,
    required this.date,
    this.placeName = '',
    this.placeAddress = '',
    required this.playerIds,
    this.gamesPerSet = 6,
    required this.matches,
  });

  final String id;
  DateTime date;
  String placeName;
  String placeAddress;
  List<String> playerIds;

  /// Nombre de jeux pour gagner un set (6, 9 ou personnalisé).
  int gamesPerSet;
  List<PadelMatch> matches;

  factory Session.fromJson(Map<String, dynamic> j) => Session(
    id: j['id'] as String,
    date: DateTime.parse(j['date'] as String),
    placeName: j['placeName'] as String? ?? '',
    placeAddress: j['placeAddress'] as String? ?? '',
    playerIds: List<String>.from(j['playerIds'] as List),
    gamesPerSet: j['gamesPerSet'] as int? ?? 6,
    matches: [
      for (final m in j['matches'] as List)
        PadelMatch.fromJson(m as Map<String, dynamic>),
    ],
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'placeName': placeName,
    'placeAddress': placeAddress,
    'playerIds': playerIds,
    'gamesPerSet': gamesPerSet,
    'matches': [for (final m in matches) m.toJson()],
  };

  Session copy() => Session.fromJson(toJson());
}
