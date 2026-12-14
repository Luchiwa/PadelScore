import 'package:flutter/material.dart';

import '../cloud.dart';
import '../models.dart';
import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'account.dart';
import 'month_recap.dart';
import 'players.dart';
import 'session_form.dart';

void openSessionForm(BuildContext context, AppStore store, [Session? s]) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => SessionFormScreen(store: store, existing: s),
    ),
  );
}

/// Nouvelle session avec les mêmes joueurs, lieu et format que [s].
void openReplay(BuildContext context, AppStore store, Session s) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => SessionFormScreen(store: store, replayOf: s),
    ),
  );
}

/// Ouvre une session : le formulaire pour les miennes, une feuille en
/// lecture seule pour celles saisies par un ami. [cloud] null : pas de
/// retrait possible (tests).
void openSession(
  BuildContext context,
  AppStore store,
  Cloud? cloud,
  Session s,
) => s.sharedBy == null
    ? openSessionForm(context, store, s)
    : _openShared(context, cloud, s);

/// Une session saisie par un ami ne se modifie pas : on peut seulement la
/// sortir de ses stats.
void _openShared(BuildContext context, Cloud? cloud, Session s) {
  final messenger = ScaffoldMessenger.of(context);
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: kCard,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Num('Saisie par ${s.sharedBy}', size: 22),
            const SizedBox(height: 8),
            Text(
              'Un score est faux ? Seul ${s.sharedBy} peut le corriger. Tu '
              'peux en revanche sortir cette session de tes stats.',
              style: const TextStyle(fontSize: 14, color: kMuted),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                foregroundColor: kLoss,
                side: const BorderSide(color: kLoss),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: cloud?.user == null
                  ? null
                  : () async {
                      Navigator.pop(sheet);
                      final error = await cloud!.excludeShared(s);
                      if (error != null) {
                        messenger.showSnackBar(SnackBar(content: Text(error)));
                      }
                    },
              child: const Text('Retirer de mes stats'),
            ),
          ],
        ),
      ),
    ),
  );
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.store,
    this.cloud,
    required this.onSeeAll,
    this.now,
  });

  final AppStore store;

  /// Null hors connexion possible (tests) : pas d'accès au compte.
  final Cloud? cloud;
  final VoidCallback onSeeAll;

  /// Date du jour, pour les tests ; sinon l'heure du téléphone.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final me = store.me!;
    final matches = flattenMatches(store.sessions);
    final st = computeStats(me.id, matches);
    final elo = computeElo(matches);
    final rank = elo.ranking.indexOf(me.id) + 1;
    final delta = elo.lastDelta[me.id];
    final today = now ?? DateTime.now();
    final recapMonth = homeRecapMonth(
      me.id,
      matches,
      today,
      store.recapDismissed,
    );
    final form = st.results.length > 5
        ? st.results.sublist(st.results.length - 5)
        : st.results;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PADELSCORE',
                      style: TextStyle(
                        fontSize: 13,
                        letterSpacing: 2,
                        fontWeight: FontWeight.w600,
                        color: kAccent,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Num('Salut ${me.name}', size: 34),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Joueurs',
                style: IconButton.styleFrom(
                  backgroundColor: kCard2,
                  fixedSize: const Size(44, 44),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PlayersScreen(store: store),
                  ),
                ),
                icon: const Icon(Icons.group_outlined, color: kAccent),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: cloud?.user == null ? 'Compte' : 'Profil et amis',
                style: IconButton.styleFrom(
                  backgroundColor: kCard2,
                  fixedSize: const Size(44, 44),
                ),
                onPressed: cloud == null
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              AccountScreen(store: store, cloud: cloud!),
                        ),
                      ),
                // Pastille : une demande de rattachement attend ma réponse.
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      cloud?.user == null ? Icons.person_outline : Icons.person,
                      color: kAccent,
                    ),
                    if (cloud?.incoming.any((l) => !l.accepted) ?? false)
                      const Positioned(
                        right: -2,
                        top: -2,
                        child: CircleAvatar(radius: 5, backgroundColor: kLoss),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (recapMonth != null) ...[
            HomeRecapCard(store: store, month: recapMonth, now: today),
            const SizedBox(height: 18),
          ],
          AppCard(
            padding: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Classement Elo du groupe',
                  style: TextStyle(fontSize: 13, color: kMuted),
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Num(
                      '${(elo.ratings[me.id] ?? eloStart).round()}',
                      size: 64,
                    ),
                    const SizedBox(width: 10),
                    if (delta != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '${delta >= 0 ? '+' : ''}${delta.round()}',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: delta >= 0 ? kAccent : kLoss,
                          ),
                        ),
                      ),
                    const Spacer(),
                    if (rank > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: kAccent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${rank == 1 ? '1er' : '${rank}e'} sur ${elo.ratings.length}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: kBg,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                TallyTiles(st.total, background: kBg),
                if (form.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Forme · derniers matchs',
                          style: TextStyle(fontSize: 13, color: kMuted),
                        ),
                      ),
                      FormPills(form),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () => openSessionForm(context, store),
            icon: const Icon(Icons.add),
            label: const Text('Nouvelle session'),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Expanded(child: Num('Dernières sessions', size: 22)),
              if (store.sessions.isNotEmpty)
                TextButton(
                  onPressed: onSeeAll,
                  child: const Text(
                    'Tout voir',
                    style: TextStyle(color: kMuted),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (store.sessions.isEmpty)
            const Text(
              'Aucune session pour l\'instant. Saisis ta première session '
              'pour voir tes stats.',
              style: TextStyle(color: kMuted),
            ),
          for (final s in store.sessions.take(3)) ...[
            SessionCard(
              session: s,
              store: store,
              onTap: () => openSession(context, store, cloud, s),
              onReplay: () => openReplay(context, store, s),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
