import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';

/// Données de l'appli, stockées dans un fichier JSON local.
class AppStore extends ChangeNotifier {
  List<Player> players = [];
  List<Session> _sessions = [];
  String? meId;
  File? _file;

  /// Sessions, de la plus récente à la plus ancienne.
  List<Session> get sessions => _sessions;

  Player? get me => playerById(meId);

  Player? playerById(String? id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  String nameOf(String id) => playerById(id)?.name ?? '?';

  String teamName(List<String> ids) => ids.map(nameOf).join(' + ');

  bool isPlayerUsed(String id) =>
      _sessions.any((s) => s.playerIds.contains(id));

  Future<void> load() async {
    final dir = await getApplicationDocumentsDirectory();
    _file = File('${dir.path}/padelscore.json');
    if (!await _file!.exists()) return;
    final j = jsonDecode(await _file!.readAsString()) as Map<String, dynamic>;
    players = [
      for (final p in j['players'] as List)
        Player.fromJson(p as Map<String, dynamic>),
    ];
    _sessions = [
      for (final s in j['sessions'] as List)
        Session.fromJson(s as Map<String, dynamic>),
    ];
    meId = j['meId'] as String?;
    _sort();
  }

  void _sort() => _sessions.sort((a, b) => b.date.compareTo(a.date));

  Future<void> _changed() async {
    notifyListeners();
    await _file?.writeAsString(
      jsonEncode({
        'meId': meId,
        'players': [for (final p in players) p.toJson()],
        'sessions': [for (final s in _sessions) s.toJson()],
      }),
    );
  }

  Player addPlayer(String name) {
    final p = Player(id: newId(), name: name.trim());
    players.add(p);
    meId ??= p.id;
    _changed();
    return p;
  }

  void renamePlayer(Player p, String name) {
    p.name = name.trim();
    _changed();
  }

  void setMe(Player p) {
    meId = p.id;
    _changed();
  }

  void deletePlayer(Player p) {
    players.remove(p);
    _changed();
  }

  void saveSession(Session s) {
    _sessions.removeWhere((x) => x.id == s.id);
    _sessions.add(s);
    _sort();
    _changed();
  }

  void deleteSession(String id) {
    _sessions.removeWhere((x) => x.id == id);
    _changed();
  }
}
