import 'package:flutter/material.dart';

import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, required this.store});

  final AppStore store;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  static const _periods = ['Tout', 'Cette année', '3 mois', '30 jours'];
  int _period = 0;
  String? _playerId;
  String? _leagueId;

  DateTime? get _from {
    final now = DateTime.now();
    return switch (_period) {
      1 => DateTime(now.year),
      2 => now.subtract(const Duration(days: 90)),
      3 => now.subtract(const Duration(days: 30)),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final playerId = store.playerById(_playerId)?.id ?? store.meId!;
    final league = store.leagueById(_leagueId);
    List<DatedMatch> scoped(List<DatedMatch> matches) =>
        league == null ? matches : leagueMatches(matches, league.playerIds);
    final st = computeStats(
      playerId,
      scoped(flattenMatches(store.sessions, from: _from)),
    );
    // L'Elo se calcule toujours sur tout l'historique (de la ligue choisie).
    final eloHistory =
        computeElo(scoped(flattenMatches(store.sessions))).history[playerId] ??
        const <double>[];

    List<MapEntry<String, Tally>> sorted(Map<String, Tally> m) =>
        m.entries.toList()
          ..sort((a, b) => b.value.matchPct!.compareTo(a.value.matchPct!));
    final partners = sorted(st.partners);
    final opponents = sorted(st.opponents);
    final places = sorted(st.places);

    // Bête noire : adversaire rencontré au moins 3 fois, au pire bilan.
    final nemesis = opponents
        .where((e) => e.value.matches >= 3 && e.value.matchPct! < 0.5)
        .lastOrNull;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        children: [
          Row(
            children: [
              const Expanded(child: Num('Stats', size: 34)),
              DropdownButton<String>(
                value: playerId,
                dropdownColor: kCard2,
                underline: const SizedBox(),
                items: [
                  for (final p in store.players)
                    DropdownMenuItem(value: p.id, child: Text(p.name)),
                ],
                onChanged: (v) => setState(() => _playerId = v),
              ),
            ],
          ),
          if (store.leagues.isNotEmpty) ...[
            const SizedBox(height: 12),
            LeagueChips(
              store: store,
              selected: league?.id,
              onSelected: (id) => setState(() => _leagueId = id),
            ),
          ],
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _periods.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_periods[i]),
                      selected: _period == i,
                      showCheckmark: false,
                      selectedColor: kAccent,
                      backgroundColor: kBg,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _period == i ? kBg : kText,
                      ),
                      onSelected: (_) => setState(() => _period = i),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (st.total.matches == 0)
            Text(
              league == null
                  ? 'Aucun match sur cette période.'
                  : 'Aucun match dans cette ligue sur cette période.',
              style: const TextStyle(color: kMuted),
            )
          else ...[
            TallyTiles(st.total),
            const SizedBox(height: 16),
            if (eloHistory.length >= 2) ...[
              AppCard(
                child: Column(
                  children: [
                    SectionTitle(
                      league == null ? 'Évolution Elo' : 'Elo dans la ligue',
                      trailing:
                          '${eloHistory.first.round()} → ${eloHistory.last.round()}',
                    ),
                    const SizedBox(height: 10),
                    EloChart(eloHistory),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            Row(
              children: [
                Expanded(
                  child: _InfoCard(
                    label: 'Série en cours',
                    value: st.currentStreak == 0
                        ? '–'
                        : '${st.currentStreak.abs()} '
                              '${st.currentStreak > 0 ? 'victoire' : 'défaite'}'
                              '${st.currentStreak.abs() > 1 ? 's' : ''}',
                    sub: 'Record : ${st.bestWinStreak} d\'affilée',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _InfoCard(
                    label: 'Bête noire',
                    value: nemesis == null ? '–' : store.nameOf(nemesis.key),
                    sub: nemesis == null
                        ? 'Personne pour l\'instant'
                        : '${nemesis.value.matchesWon} V · '
                              '${nemesis.value.matchesLost} D contre',
                    subColor: nemesis == null ? kMuted : kLoss,
                  ),
                ),
              ],
            ),
            if (st.biggestWin != null) ...[
              const SizedBox(height: 10),
              _InfoCard(
                label: 'Plus large victoire',
                value: scoreLine(st.biggestWin!.match, playerId),
                sub: [
                  fmtDate(st.biggestWin!.date),
                  if (st.biggestWin!.place.isNotEmpty) st.biggestWin!.place,
                ].join(' · '),
              ),
            ],
            const SizedBox(height: 16),
            _TallyList(
              title: 'Avec mes partenaires',
              entries: partners,
              nameOf: store.nameOf,
              statusOf: store.linkStatusOf,
            ),
            _TallyList(
              title: 'Face-à-face',
              entries: opponents,
              nameOf: store.nameOf,
              statusOf: store.linkStatusOf,
            ),
            _TallyList(title: 'Par lieu', entries: places, nameOf: (n) => n),
            const SectionTitle('Badges'),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.15,
              children: [
                for (final b in computeBadges(st))
                  Opacity(
                    opacity: b.unlocked ? 1 : 0.35,
                    child: AppCard(
                      padding: 10,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Num(
                            b.short,
                            size: 26,
                            color: b.unlocked ? kAccent : kMuted,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            b.label,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.label,
    required this.value,
    required this.sub,
    this.subColor = kMuted,
  });

  final String label;
  final String value;
  final String sub;
  final Color subColor;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: 14,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Label(label),
        const SizedBox(height: 6),
        Num(value, size: 24),
        const SizedBox(height: 6),
        Text(
          sub,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: subColor,
          ),
        ),
      ],
    ),
  );
}

/// Liste de bilans (par partenaire, adversaire ou lieu) avec barre de % matchs.
class _TallyList extends StatelessWidget {
  const _TallyList({
    required this.title,
    required this.entries,
    required this.nameOf,
    this.statusOf,
  });

  final String title;
  final List<MapEntry<String, Tally>> entries;
  final String Function(String key) nameOf;

  /// État du rattachement du joueur, pour son pictogramme.
  final String? Function(String key)? statusOf;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionTitle(title, trailing: '% matchs · sets · jeux'),
            for (final e in entries) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                        children: [
                          ...markSpans(statusOf?.call(e.key)),
                          TextSpan(text: nameOf(e.key)),
                          TextSpan(
                            text:
                                ' · ${e.value.matches} match${e.value.matches > 1 ? 's' : ''}',
                            style: const TextStyle(
                              color: kMuted,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text.rich(
                    TextSpan(
                      text: fmtPct(e.value.matchPct),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: e.value.matchPct! >= 0.5 ? kAccent : kLoss,
                      ),
                      children: [
                        TextSpan(
                          text:
                              ' · ${fmtPct(e.value.setPct)} · ${fmtPct(e.value.gamePct)}',
                          style: const TextStyle(color: kText),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: e.value.matchPct,
                  minHeight: 8,
                  backgroundColor: kBg,
                  color: e.value.matchPct! >= 0.5 ? kAccent : kLoss,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
