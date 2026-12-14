import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';

/// Données de l'appli, stockées dans un fichier JSON local. Le téléphone
/// reste la référence ; le compte (facultatif) en garde une copie.
class AppStore extends ChangeNotifier {
  /// [file] : fichier de données, pour les tests. Par défaut
  /// `padelscore.json` dans le dossier de l'appli.
  AppStore({this._file});

  List<Player> players = [];
  List<Session> ownSessions = [];
  List<League> leagues = [];
  String? meId;
  File? _file;
  Future<void> _writing = Future.value();

  /// Sessions saisies par des amis qui m'ont rattaché à l'un de leurs
  /// joueurs, et joueurs de ces amis qui n'existent pas chez moi.
  List<Session> shared = [];
  Map<String, Player> foreignPlayers = {};

  /// Compte auquel appartiennent les données (null : jamais synchronisé).
  /// Reste renseigné après une déconnexion non voulue.
  String? syncUserId;

  /// Mon niveau déclaré sur ce compte (grille 1 à 10), gardé ici pour
  /// l'afficher avant la synchro et hors ligne. Null : pas indiqué.
  int? myLevel;

  /// Mois (« 2026-12 ») dont j'ai fermé la carte de récap sur l'accueil.
  /// Propre au téléphone, jamais synchronisé.
  String? recapDismissed;

  /// Un compte est connecté en ce moment (non enregistré).
  bool signedIn = false;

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
  String? linkStatusOf(String id) =>
      id == meId ? (signedIn ? 'accepted' : null) : playerById(id)?.linkStatus;

  bool isPlayerUsed(String id) => _all.any((s) => s.playerIds.contains(id));

  /// Charge les données. Si le fichier est illisible, on le met de côté
  /// (jamais écrasé) et on repart de la copie de l'enregistrement précédent.
  Future<void> load() async {
    _file ??= File(
      '${(await getApplicationDocumentsDirectory()).path}/padelscore.json',
    );
    final path = _file!.path;
    // Fichier principal ; sinon le temporaire complet d'une écriture coupée
    // entre ses deux renommages ; sinon la copie de l'état précédent.
    for (final candidate in [path, '$path.tmp', '$path.bak']) {
      final f = File(candidate);
      if (!await f.exists()) continue;
      try {
        _apply(await f.readAsString());
        return;
      } catch (e) {
        // Mis de côté, jamais écrasé : de quoi récupérer les données à la main.
        debugPrint('Données illisibles, fichier mis de côté : $e');
        await f.rename(
          '$candidate.illisible-${DateTime.now().millisecondsSinceEpoch}',
        );
      }
    }
  }

  void _apply(String source) {
    final j = jsonDecode(source) as Map<String, dynamic>;
    List<T> list<T>(String key, T Function(Map<String, dynamic>) fromJson) => [
      for (final x in j[key] as List? ?? const [])
        fromJson(x as Map<String, dynamic>),
    ];
    final players = list('players', Player.fromJson);
    final ownSessions = list('sessions', Session.fromJson);
    final leagues = list('leagues', League.fromJson);
    final shared = list('shared', Session.fromJson);
    final foreign = list('foreignPlayers', Player.fromJson);
    // Rien n'est modifié tant que tout le fichier n'a pas été lu.
    this.players = players;
    this.ownSessions = ownSessions;
    this.leagues = leagues;
    this.shared = shared;
    foreignPlayers = {for (final p in foreign) p.id: p};
    meId = j['meId'] as String?;
    syncUserId = j['syncUserId'] as String?;
    myLevel = j['myLevel'] as int?;
    recapDismissed = j['recapDismissed'] as String?;
    dirty = Set<String>.from(j['dirty'] as List? ?? const []);
    tombstones = Set<String>.from(j['tombstones'] as List? ?? const []);
    _sort();
  }

  void _sort() =>
      _all = [...ownSessions, ...shared]
        ..sort((a, b) => b.date.compareTo(a.date));

  /// Enregistre et prévient l'interface. Public pour la synchronisation,
  /// qui modifie les listes directement.
  ///
  /// Les écritures se font l'une après l'autre, dans un fichier temporaire
  /// renommé ensuite : une coupure en pleine écriture laisse toujours un
  /// fichier complet (le nouveau, ou l'ancien en `.bak`).
  Future<void> commit() {
    _sort();
    notifyListeners();
    final file = _file;
    if (file == null) return _writing;
    final data = jsonEncode({
      'meId': meId,
      'players': [for (final p in players) p.toJson()],
      'sessions': [for (final s in ownSessions) s.toJson()],
      'leagues': [for (final l in leagues) l.toJson()],
      'shared': [for (final s in shared) s.toJson()],
      'foreignPlayers': [for (final p in foreignPlayers.values) p.toJson()],
      'syncUserId': syncUserId,
      'myLevel': myLevel,
      'recapDismissed': recapDismissed,
      'dirty': dirty.toList(),
      'tombstones': tombstones.toList(),
    });
    // Un échec d'écriture précédent ne doit pas bloquer les suivantes.
    return _writing = _writing
        .catchError((_) {})
        .then((_) => _write(file, data));
  }

  static Future<void> _write(File file, String data) async {
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(data, flush: true);
    if (await file.exists()) await file.rename('${file.path}.bak');
    await tmp.rename(file.path);
  }

  /// Efface toutes les données du téléphone (déconnexion voulue).
  Future<void> clear() {
    players = [];
    ownSessions = [];
    leagues = [];
    shared = [];
    foreignPlayers = {};
    meId = null;
    syncUserId = null;
    myLevel = null;
    recapDismissed = null;
    signedIn = false;
    dirty = {};
    tombstones = {};
    // Copie de secours et fichiers mis de côté gardent des données du compte.
    return commit().then((_) async {
      final file = _file;
      if (file == null) return;
      final name = file.uri.pathSegments.last;
      await for (final f in file.parent.list()) {
        final other = f.uri.pathSegments.last;
        if (f is File && other.startsWith('$name.')) await f.delete();
      }
    });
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
