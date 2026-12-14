import 'package:flutter/material.dart';

import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// Ouvre la fiche « Comment sont calculés les points », avec le détail du
/// dernier match de « moi » s'il y en a un.
void showEloHelp(BuildContext context, AppStore store, EloDetail? last) =>
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kCard,
      isScrollControlled: true,
      builder: (_) => EloHelp(store: store, last: last),
    );

/// « −6,3 », « +2,0 » : une décimale, virgule française, vrai signe moins.
String fmtDelta(double v) {
  final s = v.abs().toStringAsFixed(1).replaceAll('.', ',');
  return '${v < 0 ? '−' : '+'}$s';
}

String _factor(double v) {
  final s = v.toStringAsFixed(2).replaceAll('.', ',');
  return '×${s.endsWith('0') ? s.substring(0, s.length - 1) : s}';
}

class EloHelp extends StatelessWidget {
  const EloHelp({super.key, required this.store, this.last});

  final AppStore store;
  final EloDetail? last;

  static const _rules = [
    (
      'Battre plus fort rapporte plus',
      'Chaque duo a ses chances de gagner, d\'après la moyenne de ses deux '
          'joueurs. Un exploit rapporte beaucoup, une victoire attendue peu.',
    ),
    (
      'Le score compte',
      'Selon les jeux gagnés : ×0,5 pour un match au coude-à-coude, jusqu\'à '
          '×1,5 pour une victoire écrasante.',
    ),
    (
      'Tes $eloPlacementMatches premiers matchs comptent double',
      'Le temps de te placer : 40 points en jeu, puis 20. Un nouveau joueur '
          'trouve vite sa place. Chaque ligue a aussi son placement.',
    ),
    (
      'Les revanches comptent moins',
      'Contre le même duo dans les 30 jours : ×0,75 au 2e match, ×0,5 '
          'ensuite. Personne ne s\'envole en rejouant toujours les mêmes.',
    ),
  ];

  Widget _line(String label, double value) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
        const SizedBox(width: 12),
        Text(
          fmtDelta(value),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );

  Widget _lastMatch(EloDetail d) {
    final m = d.match.match;
    final mine = d.onA ? m.teamA : m.teamB;
    final theirs = d.onA ? m.teamB : m.teamA;
    final meId = mine.contains(store.meId) ? store.meId : mine.first;
    final verb = switch (d.result) {
      1 => 'Gagné',
      -1 => 'Perdu',
      _ => 'Égalité',
    };
    final myGames = d.onA ? m.gamesA : m.gamesB;
    final theirGames = d.onA ? m.gamesB : m.gamesA;
    final scoreLabel = switch (d.score) {
      _ when d.result == 0 => 'Égalité',
      < 0.8 => 'Match serré',
      < 1.2 => d.result > 0 ? 'Victoire nette' : 'Défaite nette',
      _ => d.result > 0 ? 'Victoire large' : 'Défaite large',
    };
    final placement = d.stake == eloPlacementStake ? ', placement' : '';
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: kCard2,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Label('Ton dernier match · ${fmtDate(d.match.date)}'),
                    const SizedBox(height: 2),
                    Text(
                      '$verb ${scoreLine(m, meId)} contre '
                      '${store.teamName(theirs)}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Num(
                '${d.delta < 0 ? '−' : '+'}${d.delta.abs().round()}',
                size: 34,
                color: d.delta < 0 ? kLoss : kAccent,
              ),
            ],
          ),
          const Divider(color: kLine, height: 20),
          _line(
            'Ton duo avait ${(d.chance * 100).round()} % de chances de '
            'gagner · ${d.stake.round()} points en jeu$placement',
            d.base,
          ),
          _line(
            '$scoreLabel, $myGames jeux à $theirGames · ${_factor(d.score)}',
            d.base * d.score,
          ),
          if (d.rematch < 1)
            _line(
              '${d.rematch == 0.75 ? '2e' : '3e (ou plus)'} match contre eux '
              'en 30 jours · ${_factor(d.rematch)}',
              d.delta,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Num('Comment sont calculés les points', size: 26),
          const SizedBox(height: 16),
          if (last != null) ...[_lastMatch(last!), const SizedBox(height: 16)],
          for (final (i, (title, text)) in _rules.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: kCard2,
                    foregroundColor: kAccent,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(text, style: const TextStyle(fontSize: 14)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const Text(
            'Tout le monde démarre à 1000. Le classement est recalculé à '
            'partir de tous les matchs, ou de ceux de la ligue choisie.',
            style: TextStyle(fontSize: 13, color: kMuted),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Compris'),
          ),
        ],
      ),
    ),
  );
}
