import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';

/// Données de l'appli, stockées dans un fichier JSON local. Le téléphone
/// reste la référence ; le compte (facultatif) en garde une copie.
class AppStore extends ChangeNotifier {
  List<Player> players = [];
  List<Session> ownSessions = [];
  List<League> leagues = [];
  String? meId;
  File? _file;

  /// Sessions saisies par des amis qui m'ont rattaché à l'un de leurs
  /// joueurs, et joueurs de ces amis qui n'existent pas chez moi.
  List<Session> shared = [];
  Map<String, Player> foreignPlayers = {};

  /// Compte avec lequel les données ont été synchronisées (null : aucun).
  String? syncUserId;

  /// Éléments à envoyer ('p:id', 's:id', 'l:id') et suppressions à propager.
  Set<String> dirty = {};
  Set<String> tombstones = {};

  List<Session> _all = [];

  /// Mes sessions et celles partagées, de la plus récente à la plus ancienne.
  List<Session> get sessions => _all;

  Player? get me => playerById(meId);

  Player? playerById(String? id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return foreignPlayers[id];
  }

  League? leagueById(String? id) {
    for (final l in leagues) {
      if (l.id == id) return l;
    }
    return null;
  }

  String nameOf(String id) => playerById(id)?.name ?? '?';

  String teamName(List<String> ids) => ids.map(nameOf).join(' + ');

  /// 'accepted' : le joueur a un compte rattaché (ou c'est moi, connecté) ;
  /// 'pending' : demande envoyée ; null : joueur simplement saisi.
  String? linkStatusOf(String id) => id == meId
      ? (syncUserId == null ? null : 'accepted')
      : playerById(id)?.linkStatus;

  bool isPlayerUsed(String id) => _all.any((s) => s.playerIds.contains(id));

  Future<void> load() async {
    final dir = await getApplicationDocumentsDirectory();
    _file = File('${dir.path}/padelscore.json');
    if (!await _file!.exists()) return;
    final j = jsonDecode(await _file!.readAsString()) as Map<String, dynamic>;
    List<T> list<T>(String key, T Function(Map<String, dynamic>) fromJson) => [
      for (final x in j[key] as List? ?? const [])
        fromJson(x as Map<String, dynamic>),
    ];
    players = list('players', Player.fromJson);
    ownSessions = list('sessions', Session.fromJson);
    leagues = list('leagues', League.fromJson);
    shared = list('shared', Session.fromJson);
    foreignPlayers = {
      for (final p in list('foreignPlayers', Player.fromJson)) p.id: p,
    };
    meId = j['meId'] as String?;
    syncUserId = j['syncUserId'] as String?;
    dirty = Set<String>.from(j['dirty'] as List? ?? const []);
    tombstones = Set<String>.from(j['tombstones'] as List? ?? const []);
    _sort();
  }

  void _sort() =>
      _all = [...ownSessions, ...shared]
        ..sort((a, b) => b.date.compareTo(a.date));

  /// Enregistre et prévient l'interface. Public pour la synchronisation,
  /// qui modifie les listes directement.
  Future<void> commit() async {
    _sort();
    notifyListeners();
    await _file?.writeAsString(
      jsonEncode({
        'meId': meId,
        'players': [for (final p in players) p.toJson()],
        'sessions': [for (final s in ownSessions) s.toJson()],
        'leagues': [for (final l in leagues) l.toJson()],
        'shared': [for (final s in shared) s.toJson()],
        'foreignPlayers': [for (final p in foreignPlayers.values) p.toJson()],
        'syncUserId': syncUserId,
        'dirty': dirty.toList(),
        'tombstones': tombstones.toList(),
      }),
    );
  }

  void _touch(String key) {
    tombstones.remove(key);
    dirty.add(key);
    commit();
  }

  void _drop(String key) {
    dirty.remove(key);
    tombstones.add(key);
    commit();
  }

  Player addPlayer(String name) {
    final p = Player(id: newId(), name: name.trim());
    players.add(p);
    meId ??= p.id;
    _touch('p:${p.id}');
    return p;
  }

  void renamePlayer(Player p, String name) {
    p.name = name.trim();
    _touch('p:${p.id}');
  }

  void setMe(Player p) {
    meId = p.id;
    commit();
  }

  void deletePlayer(Player p) {
    players.remove(p);
    for (final l in leagues) {
      if (l.playerIds.remove(p.id)) dirty.add('l:${l.id}');
    }
    _drop('p:${p.id}');
  }

  void saveLeague(League l) {
    leagues.removeWhere((x) => x.id == l.id);
    leagues.add(l);
    _touch('l:${l.id}');
  }

  void deleteLeague(String id) {
    leagues.removeWhere((x) => x.id == id);
    _drop('l:$id');
  }

  /// Une session saisie par un ami ([Session.sharedBy]) n'est jamais
  /// enregistrée comme l'une des miennes : elle serait comptée deux fois.
  void saveSession(Session s) {
    if (s.sharedBy != null) {
      throw ArgumentError('Session d\'un ami : lecture seule');
    }
    ownSessions.removeWhere((x) => x.id == s.id);
    ownSessions.add(s);
    _touch('s:${s.id}');
  }

  void deleteSession(String id) {
    ownSessions.removeWhere((x) => x.id == id);
    _drop('s:$id');
  }
}
