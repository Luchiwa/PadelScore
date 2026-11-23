import 'dart:convert';

import 'package:http/http.dart' as http;

class PlaceSuggestion {
  const PlaceSuggestion(this.name, this.address, {this.count});

  final String name;
  final String address;

  /// Nombre de sessions déjà jouées à cet endroit (lieux connus).
  final int? count;
}

/// Recherche de lieux via Photon (OpenStreetMap). Hors ligne ou en cas
/// d'erreur du service, renvoie une liste vide : le lieu reste saisissable
/// librement.
Future<List<PlaceSuggestion>> searchPlaces(String query) async {
  final uri = Uri.https('photon.komoot.io', '/api/', {
    'q': query,
    'limit': '5',
    'lang': 'fr',
  });
  try {
    // Photon refuse (403) le user-agent par défaut de Dart.
    final res = await http
        .get(uri, headers: {'User-Agent': 'PadelScore/1.0'})
        .timeout(const Duration(seconds: 5));
    if (res.statusCode != 200) return [];
    final features = (jsonDecode(res.body) as Map)['features'] as List;
    final out = <PlaceSuggestion>[];
    for (final f in features) {
      final p = (f as Map)['properties'] as Map;
      final name = p['name'] as String?;
      if (name == null) continue;
      final street = [
        p['housenumber'],
        p['street'],
      ].whereType<String>().join(' ');
      final address = [
        street,
        p['city'],
        p['country'],
      ].whereType<String>().where((s) => s.isNotEmpty).join(', ');
      out.add(PlaceSuggestion(name, address));
    }
    return out;
  } on Exception {
    return [];
  }
}
