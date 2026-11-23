import 'package:flutter/material.dart';

import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home.dart';

class SessionsScreen extends StatelessWidget {
  const SessionsScreen({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      children: [
        Row(
          children: [
            const Expanded(child: Num('Sessions', size: 34)),
            IconButton(
              tooltip: 'Nouvelle session',
              style: IconButton.styleFrom(
                backgroundColor: kAccent,
                fixedSize: const Size(44, 44),
              ),
              onPressed: () => openSessionForm(context, store),
              icon: const Icon(Icons.add, color: kBg),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (store.sessions.isEmpty)
          const Text('Aucune session.', style: TextStyle(color: kMuted)),
        for (final s in store.sessions) ...[
          SessionCard(
            session: s,
            store: store,
            onTap: () => openSessionForm(context, store, s),
          ),
          const SizedBox(height: 12),
        ],
      ],
    ),
  );
}
