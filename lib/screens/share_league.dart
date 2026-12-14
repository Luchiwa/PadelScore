import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'share_session.dart';

/// Aperçu de l'image du classement de [league] et son partage. [matches] :
/// les matchs de la ligue, [elo] leur classement.
void showLeagueShareSheet(
  BuildContext context, {
  required AppStore store,
  required League league,
  required List<DatedMatch> matches,
  required EloResult elo,
  required MapEntry<String, Tally>? bestPair,
}) {
  final cardKey = GlobalKey();
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: kCard,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: RepaintBoundary(
                  key: cardKey,
                  child: LeagueCard(
                    store: store,
                    league: league,
                    matches: matches,
                    elo: elo,
                    bestPair: bestPair,
                    date: DateTime.now(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => shareImage(cardKey, 'padelscore-ligue.png'),
              icon: const Icon(Icons.share),
              label: const Text('Partager l\'image'),
            ),
          ],
        ),
      ),
    ),
  );
}

/// L'image : podium (dès 3 joueurs), les autres, évolution à la dernière
/// session, meilleure paire. Tout le monde dans la même couleur.
class LeagueCard extends StatelessWidget {
  const LeagueCard({
    super.key,
    required this.store,
    required this.league,
    required this.matches,
    required this.elo,
    required this.bestPair,
    required this.date,
  });

  final AppStore store;
  final League league;
  final List<DatedMatch> matches;
  final EloResult elo;
  final MapEntry<String, Tally>? bestPair;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final ranking = elo.ranking;
    final moves = rankMoves(matches);
    final podium = ranking.length >= 3;
    final rest = podium ? ranking.skip(3).toList() : ranking;
    final n = matches.length;
    return Container(
      width: 360,
      padding: const EdgeInsets.all(20),
      color: kBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'PADELSCORE',
            style: TextStyle(
              fontSize: 12,
              letterSpacing: 2,
              fontWeight: FontWeight.w600,
              color: kAccent,
            ),
          ),
          const SizedBox(height: 2),
          Num('Ligue ${league.name}', size: 30),
          Text(
            'Classement au ${DateFormat('d MMMM y', 'fr_FR').format(date)} · '
            '$n match${n > 1 ? 's' : ''}',
            style: const TextStyle(fontSize: 13, color: kMuted),
          ),
          if (podium) ...[
            const SizedBox(height: 16),
            Row(
              key: const Key('podium'),
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (rank, height) in [(1, 66.0), (0, 92.0), (2, 50.0)])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _step(ranking[rank], rank + 1, height, moves),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          for (final (i, id) in rest.indexed)
            _row(id, (podium ? 4 : 1) + i, moves),
          if (bestPair case final pair?) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: kCard,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Label('Meilleure paire'),
                  const SizedBox(height: 2),
                  Text(
                    store.teamName(pair.key.split('|')),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${fmtPct(pair.value.matchPct)} de victoires · '
                    '${pair.value.matches} matchs ensemble',
                    style: const TextStyle(fontSize: 12, color: kMuted),
                  ),
                ],
              ),
            ),
          ],
          if (moves.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              '▲▼ : places gagnées ou perdues à la dernière session',
              style: TextStyle(fontSize: 12, color: kMuted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _move(String id, Map<String, int> moves) => switch (moves[id]) {
    null => const SizedBox.shrink(),
    0 => const Text('=', style: TextStyle(fontSize: 12, color: kMuted)),
    final m => Text(
      '${m > 0 ? '▲' : '▼'}${m.abs()}',
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: m > 0 ? kAccent : kLoss,
      ),
    ),
  };

  Widget _step(String id, int rank, double height, Map<String, int> moves) =>
      Column(
        children: [
          Text(
            store.nameOf(id),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Num('${elo.ratings[id]!.round()}', size: 22),
                const SizedBox(width: 4),
                _move(id, moves),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Container(
            height: height,
            alignment: Alignment.topCenter,
            padding: const EdgeInsets.only(top: 8),
            decoration: const BoxDecoration(
              color: kCard2,
              borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
            ),
            child: Num('$rank', size: 28),
          ),
        ],
      );

  Widget _row(String id, int rank, Map<String, int> moves) => Container(
    height: 38,
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: kLine)),
    ),
    child: Row(
      children: [
        SizedBox(width: 26, child: Num('$rank', size: 18)),
        Expanded(
          child: Text(
            store.nameOf(id),
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
          ),
        ),
        _move(id, moves),
        SizedBox(
          width: 54,
          child: Align(
            alignment: Alignment.centerRight,
            child: Num('${elo.ratings[id]!.round()}', size: 20),
          ),
        ),
      ],
    ),
  );
}
