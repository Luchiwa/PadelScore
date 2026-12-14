import 'package:flutter/material.dart';

import '../models.dart';
import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// Création ou modification d'une ligue : un nom et ses joueurs.
class LeagueFormScreen extends StatefulWidget {
  const LeagueFormScreen({super.key, required this.store, this.existing});

  final AppStore store;
  final League? existing;

  @override
  State<LeagueFormScreen> createState() => _LeagueFormScreenState();
}

class _LeagueFormScreenState extends State<LeagueFormScreen> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _playerIds = <String>{
    ...?widget.existing?.playerIds,
    if (widget.existing == null && widget.store.meId != null)
      widget.store.meId!,
  };

  AppStore get store => widget.store;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final String? error = name.isEmpty
        ? 'Donne un nom à la ligue'
        : (_playerIds.length < 2 ? 'Choisis au moins 2 joueurs' : null);
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    final league = League(
      id: widget.existing?.id ?? newId(),
      name: name,
      playerIds: _playerIds.toList(),
    );
    store.saveLeague(league);
    Navigator.pop(context, league);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Supprimer la ligue ?'),
        content: const Text(
          'Les sessions et le classement global ne changent pas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    store.deleteLeague(widget.existing!.id);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final count = leagueMatches(
      flattenMatches(store.sessions),
      _playerIds,
    ).length;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null ? 'Nouvelle ligue' : 'Modifier la ligue',
        ),
        actions: [
          if (widget.existing != null)
            IconButton(
              tooltip: 'Supprimer la ligue',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline, color: kMuted),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const Label('Nom'),
          const SizedBox(height: 6),
          TextField(
            controller: _name,
            autofocus: widget.existing == null,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Collègues, Amis…'),
          ),
          const SizedBox(height: 18),
          Label(
            'Joueurs de la ligue · ${_playerIds.length} sur '
            '${store.players.length}',
          ),
          const SizedBox(height: 8),
          // Material et non AppCard : les cases à cocher y dessinent leur encre.
          Material(
            color: kCard,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final p in store.players)
                  CheckboxListTile(
                    value: _playerIds.contains(p.id),
                    activeColor: kAccent,
                    checkColor: kBg,
                    controlAffinity: ListTileControlAffinity.leading,
                    secondary: store.linkStatusOf(p.id) == null
                        ? null
                        : PlayerMark(store.linkStatusOf(p.id)!, size: 18),
                    title: Text(
                      p.id == store.meId ? '${p.name} · moi' : p.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    onChanged: (v) => setState(
                      () => v == true
                          ? _playerIds.add(p.id)
                          : _playerIds.remove(p.id),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            padding: 12,
            child: Text(
              '$count match${count > 1 ? 's' : ''} déjà joué'
              '${count > 1 ? 's' : ''} entre ces joueurs '
              '${count > 1 ? 'entrent' : 'entre'} dans le classement de la '
              'ligue.\nUn match compte dans une ligue quand tous ses joueurs '
              'en font partie. Il compte toujours dans le classement global.',
              style: const TextStyle(fontSize: 13, color: kMuted),
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _save,
            child: Text(
              widget.existing == null ? 'Créer la ligue' : 'Enregistrer',
            ),
          ),
        ],
      ),
    );
  }
}
