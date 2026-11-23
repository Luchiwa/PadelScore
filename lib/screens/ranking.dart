import 'package:flutter/material.dart';

import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class RankingScreen extends StatelessWidget {
  const RankingScreen({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final matches = flattenMatches(store.sessions);
    final elo = computeElo(matches);
    final ranking = elo.ranking;

    // Meilleure paire : au moins 3 matchs ensemble, meilleur % de victoires.
    final pairs =
        computePairs(matches).entries
            .where((e) => e.value.matches >= 3)
            .toList()
          ..sort((a, b) => b.value.matchPct!.compareTo(a.value.matchPct!));
    final bestPair = pairs.firstOrNull;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        children: [
          const Num('Classement', size: 34),
          const SizedBox(height: 16),
          if (ranking.isEmpty)
            const Text(
              'Le classement apparaîtra après le premier match.',
              style: TextStyle(color: kMuted),
            )
          else
            AppCard(
              child: Column(
                children: [
                  const Row(
                    children: [
                      SizedBox(width: 28, child: Label('#')),
                      Expanded(child: Label('Joueur')),
                      SizedBox(width: 44, child: Label('MJ')),
                      SizedBox(width: 56, child: Label('% V')),
                      SizedBox(
                        width: 52,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Label('Elo'),
                        ),
                      ),
                    ],
                  ),
                  for (var i = 0; i < ranking.length; i++)
                    _row(i + 1, ranking[i], elo, matches),
                ],
              ),
            ),
          if (bestPair != null) ...[
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Label('Meilleure paire'),
                  const SizedBox(height: 6),
                  Num(store.teamName(bestPair.key.split('|')), size: 24),
                  const SizedBox(height: 6),
                  Text(
                    '${fmtPct(bestPair.value.matchPct)} de victoires · '
                    '${bestPair.value.matches} matchs ensemble',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: kAccent,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(int rank, String id, EloResult elo, List<DatedMatch> matches) {
    final t = computeStats(id, matches).total;
    final isMe = id == store.meId;
    final style = TextStyle(
      fontSize: 15,
      fontWeight: isMe ? FontWeight.w700 : FontWeight.w500,
      color: isMe ? kAccent : kText,
    );
    return Container(
      height: 48,
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: kLine)),
      ),
      margin: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          SizedBox(width: 28, child: Text('$rank', style: style)),
          Expanded(
            child: Text(
              store.nameOf(id),
              style: style,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(width: 44, child: Text('${t.matches}', style: style)),
          SizedBox(width: 56, child: Text(fmtPct(t.matchPct), style: style)),
          SizedBox(
            width: 52,
            child: Align(
              alignment: Alignment.centerRight,
              child: Num(
                '${elo.ratings[id]!.round()}',
                size: 22,
                color: isMe ? kAccent : kText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
