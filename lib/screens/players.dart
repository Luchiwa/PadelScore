import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class PlayersScreen extends StatelessWidget {
  const PlayersScreen({super.key, required this.store});

  final AppStore store;

  Future<void> _add(BuildContext context) async {
    final name = await askText(context, title: 'Nouveau joueur');
    if (name != null && name.isNotEmpty) store.addPlayer(name);
  }

  Future<void> _rename(BuildContext context, Player p) async {
    final name = await askText(context, title: 'Renommer', initial: p.name);
    if (name != null && name.isNotEmpty) store.renamePlayer(p, name);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Joueurs')),
    floatingActionButton: FloatingActionButton(
      backgroundColor: kAccent,
      foregroundColor: kBg,
      tooltip: 'Nouveau joueur',
      onPressed: () => _add(context),
      child: const Icon(Icons.person_add_alt_1),
    ),
    body: ListenableBuilder(
      listenable: store,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        children: [
          for (final p in store.players)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                padding: 6,
                child: ListTile(
                  title: Text(
                    p.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: p.id == store.meId
                      ? const Text('Moi', style: TextStyle(color: kAccent))
                      : null,
                  trailing: PopupMenuButton<String>(
                    color: kCard2,
                    onSelected: (action) {
                      switch (action) {
                        case 'rename':
                          _rename(context, p);
                        case 'me':
                          store.setMe(p);
                        case 'delete':
                          store.deletePlayer(p);
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'rename',
                        child: Text('Renommer'),
                      ),
                      if (p.id != store.meId)
                        const PopupMenuItem(
                          value: 'me',
                          child: Text('C\'est moi'),
                        ),
                      // Un joueur présent dans une session ne peut pas être
                      // supprimé : ses matchs perdraient leur sens.
                      if (p.id != store.meId && !store.isPlayerUsed(p.id))
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Supprimer'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
