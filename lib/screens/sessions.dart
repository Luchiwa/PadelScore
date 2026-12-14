import 'package:flutter/material.dart';

import '../cloud.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home.dart';

class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key, required this.store, this.cloud});

  final AppStore store;

  /// Null hors connexion possible (tests) : pas de retrait des sessions
  /// partagées.
  final Cloud? cloud;

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  static const _filters = ['Toutes', 'Saisies par moi', 'Par mes amis'];
  int _filter = 0;

  AppStore get store => widget.store;

  @override
  Widget build(BuildContext context) {
    final sessions = store.sessions
        .where(
          (s) => switch (_filter) {
            1 => s.sharedBy == null,
            2 => s.sharedBy != null,
            _ => true,
          },
        )
        .toList();
    return SafeArea(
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
          if (store.shared.isNotEmpty) ...[
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < _filters.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(_filters[i]),
                        selected: _filter == i,
                        showCheckmark: false,
                        selectedColor: kAccent,
                        backgroundColor: kBg,
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _filter == i ? kBg : kText,
                        ),
                        onSelected: (_) => setState(() => _filter = i),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (sessions.isEmpty)
            const Text('Aucune session.', style: TextStyle(color: kMuted)),
          for (final s in sessions) ...[
            SessionCard(
              session: s,
              store: store,
              onTap: () => openSession(context, store, widget.cloud, s),
              onReplay: () => openReplay(context, store, s),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
