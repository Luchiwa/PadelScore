import 'package:flutter/material.dart';

import '../cloud.dart';
import '../models.dart';
import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'elo_help.dart';
import 'league_form.dart';
import 'share_league.dart';

class RankingScreen extends StatefulWidget {
  const RankingScreen({super.key, required this.store, this.cloud});

  final AppStore store;

  /// Absent dans les tests : pas de niveau affiché.
  final Cloud? cloud;

  @override
  State<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends State<RankingScreen> {
  String? _leagueId;

  AppStore get store => widget.store;

  Future<void> _editLeague([League? existing]) async {
    final saved = await Navigator.push<League>(
      context,
      MaterialPageRoute(
        builder: (_) => LeagueFormScreen(store: store, existing: existing),
      ),
    );
    if (saved != null) setState(() => _leagueId = saved.id);
  }

  @override
  Widget build(BuildContext context) {
    final league = store.leagueById(_leagueId);
    final allMatches = flattenMatches(store.sessions);
    final matches = league == null
        ? allMatches
        : leagueMatches(allMatches, league.playerIds);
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
          Row(
            children: [
              const Expanded(child: Num('Classement', size: 34)),
              IconButton.outlined(
                tooltip: 'Comment sont calculés les points ?',
                color: kAccent,
                style: IconButton.styleFrom(
                  side: const BorderSide(color: kAccent, width: 1.5),
                ),
                onPressed: () =>
                    showEloHelp(context, store, elo.lastDetail[store.meId]),
                icon: const Icon(Icons.question_mark, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LeagueChips(
            store: store,
            selected: league?.id,
            onSelected: (id) => setState(() => _leagueId = id),
            onAdd: _editLeague,
          ),
          const SizedBox(height: 16),
          if (league != null) ...[
            _leagueHeader(league, matches, elo, allMatches, bestPair),
            const SizedBox(height: 16),
          ],
          if (ranking.isEmpty)
            Text(
              league == null
                  ? 'Le classement apparaîtra après le premier match.'
                  : 'Aucun match entre les joueurs de cette ligue pour '
                        'l\'instant.',
              style: const TextStyle(color: kMuted),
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
          if (ranking.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'Le score, tes premiers matchs et les revanches comptent. '
              'Touche ? pour le détail de ton dernier match.',
              style: TextStyle(fontSize: 13, color: kMuted),
            ),
          ],
          if (bestPair != null) ...[
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Label(
                    league == null
                        ? 'Meilleure paire'
                        : 'Meilleure paire de la ligue',
                  ),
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

  Widget _leagueHeader(
    League league,
    List<DatedMatch> matches,
    EloResult elo,
    List<DatedMatch> allMatches,
    MapEntry<String, Tally>? bestPair,
  ) {
    final matchCount = matches.length;
    final mine = elo.ratings[store.meId];
    final global = computeElo(allMatches).ratings[store.meId];
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Num('Ligue ${league.name}', size: 22),
                const SizedBox(height: 4),
                Text(
                  '${league.playerIds.length} joueurs · $matchCount '
                  'match${matchCount > 1 ? 's' : ''}',
                  style: const TextStyle(fontSize: 13, color: kMuted),
                ),
                if (mine != null && global != null)
                  Text(
                    'Ton Elo ici : ${mine.round()} · global : '
                    '${global.round()}',
                    style: const TextStyle(fontSize: 13, color: kMuted),
                  ),
              ],
            ),
          ),
          if (matchCount > 0)
            IconButton(
              tooltip: 'Partager le classement',
              onPressed: () => showLeagueShareSheet(
                context,
                store: store,
                league: league,
                matches: matches,
                elo: elo,
                bestPair: bestPair,
              ),
              icon: const Icon(Icons.ios_share, color: kAccent),
            ),
          IconButton(
            tooltip: 'Modifier la ligue',
            onPressed: () => _editLeague(league),
            icon: const Icon(Icons.edit_outlined, color: kText),
          ),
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
            // Le nom se coupe avant la pastille de niveau, qui reste visible.
            child: Row(
              children: [
                Flexible(
                  child: Text.rich(
                    TextSpan(children: playerSpans(store, [id])),
                    style: style,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (widget.cloud?.levelOf(id) case final level?) ...[
                  const SizedBox(width: 6),
                  LevelBadge(level),
                ],
              ],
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
