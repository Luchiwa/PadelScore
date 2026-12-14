import 'dart:async';

import 'package:flutter/material.dart';

import '../places.dart';
import '../theme.dart';

/// Champ de lieu avec suggestions : lieux déjà utilisés puis OpenStreetMap.
class PlaceField extends StatefulWidget {
  const PlaceField({
    super.key,
    required this.initial,
    required this.known,
    required this.onChanged,
  });

  final String initial;
  final List<PlaceSuggestion> known;
  final void Function(String name, String address) onChanged;

  @override
  State<PlaceField> createState() => _PlaceFieldState();
}

class _PlaceFieldState extends State<PlaceField> {
  late final _controller = TextEditingController(text: widget.initial);
  Timer? _debounce;
  List<PlaceSuggestion> _remote = [];
  bool _open = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onText(String text) {
    widget.onChanged(text, '');
    _debounce?.cancel();
    setState(() {
      _open = true;
      _remote = [];
    });
    final query = text.trim();
    if (query.length < 3) return;
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      final results = await searchPlaces(query);
      if (mounted && _controller.text.trim() == query) {
        setState(() => _remote = results);
      }
    });
  }

  void _select(PlaceSuggestion p) {
    _controller.text = p.name;
    widget.onChanged(p.name, p.address);
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) {
    final q = _controller.text.trim().toLowerCase();
    final known = widget.known
        .where((p) => p.name.toLowerCase().contains(q))
        .take(3)
        .toList();
    final suggestions = !_open
        ? const <PlaceSuggestion>[]
        : [
            ...known,
            ..._remote.where((r) => known.every((k) => k.name != r.name)),
          ];
    return Column(
      children: [
        TextField(
          controller: _controller,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            hintText: 'Club, ville…',
            prefixIcon: Icon(Icons.place_outlined, color: kMuted),
          ),
          onTap: () => setState(() => _open = true),
          onChanged: _onText,
        ),
        if (suggestions.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: kCard2,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                for (final p in suggestions)
                  ListTile(
                    dense: true,
                    title: Text(
                      p.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: p.address.isEmpty
                        ? null
                        : Text(
                            p.address,
                            style: const TextStyle(fontSize: 12, color: kMuted),
                          ),
                    trailing: p.count == null
                        ? null
                        : Text(
                            '${p.count} session${p.count! > 1 ? 's' : ''}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: kAccent,
                            ),
                          ),
                    onTap: () => _select(p),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
