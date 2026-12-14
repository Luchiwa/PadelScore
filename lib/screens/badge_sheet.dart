import 'package:flutter/material.dart' hide Badge;

import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'share_session.dart';

/// Les 28 badges de [playerId], toujours sur tous les matchs : un badge
/// obtenu ne dépend ni de la période ni de la ligue affichées.
List<Badge> badgesOf(AppStore store, String playerId) {
  final all = flattenMatches(store.sessions);
  return computeBadges(
    playerId,
    all,
    computeElo(all),
    leagueElos: [
      for (final l in store.leagues)
        if (l.playerIds.length >= 4)
          computeElo(leagueMatches(all, l.playerIds)),
    ],
  );
}

/// Chiffre affiché pour les badges qui en ont un.
const _short = {
  'first_win': '1',
  'm10': '10',
  'm50': '50',
  'm100': '100',
  'w25': '25V',
  'w50': '50V',
  'streak5': '×5',
  'streak10': '×10',
  'bagel': '6-0',
  'bulldozer': '2×6-0',
  'tiebreak3': '7-6',
  'summit': '1100',
  'on_fire': '+50',
  'number_one': '#1',
};

/// Icône des autres badges.
const _icons = {
  'dark_run': Icons.wb_sunny,
  'remontada': Icons.trending_up,
  'marathon': Icons.timer,
  'exploit': Icons.bolt,
  'revenge': Icons.replay,
  'league_king': Icons.emoji_events,
  'loyal': Icons.handshake,
  'duo': Icons.group,
  'social': Icons.diversity_3,
  'globetrotter': Icons.public,
  'regular': Icons.home,
  'weekly': Icons.calendar_month,
  'big_session': Icons.local_fire_department,
  'night_owl': Icons.nightlight,
};

class BadgeGlyph extends StatelessWidget {
  const BadgeGlyph(this.badge, {super.key, this.size = 26});

  final Badge badge;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = badge.unlocked ? kAccent : kMuted;
    final short = _short[badge.id];
    if (short == null) {
      return Icon(_icons[badge.id], size: size + 2, color: color);
    }
    return Num(
      short,
      size: short.length > 4 ? size * 0.75 : size,
      color: color,
    );
  }
}

/// Section « Badges » de l'écran Stats : compteur puis catégories.
class BadgeSection extends StatelessWidget {
  const BadgeSection({
    super.key,
    required this.store,
    required this.playerId,
    required this.badges,
  });

  final AppStore store;

  /// Joueur dont on montre les badges.
  final String playerId;
  final List<Badge> badges;

  @override
  Widget build(BuildContext context) {
    final got = badges.where((b) => b.unlocked).length;
    final categories = <String, List<Badge>>{};
    for (final b in badges) {
      categories.putIfAbsent(b.category, () => []).add(b);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: SectionTitle('Badges')),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '$got'),
                  TextSpan(
                    text: ' / ${badges.length}',
                    style: const TextStyle(color: kMuted),
                  ),
                ],
              ),
              style: const TextStyle(
                fontFamily: kCondensed,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: kAccent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _Bar(value: got / badges.length, color: kAccent, height: 6),
        const SizedBox(height: 8),
        const Text(
          'Touche un badge pour voir comment l\'obtenir.',
          style: TextStyle(fontSize: 13, color: kMuted),
        ),
        for (final MapEntry(key: name, value: list) in categories.entries) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: Label(name)),
              Text(
                '${list.where((b) => b.unlocked).length}/${list.length}',
                style: const TextStyle(fontSize: 12, color: kMuted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1,
            children: [
              for (final b in list)
                _BadgeTile(
                  badge: b,
                  onTap: () => showBadgeSheet(context, store, playerId, b),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.color, this.height = 4});

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height / 2),
    child: LinearProgressIndicator(
      value: value.clamp(0, 1),
      minHeight: height,
      color: color,
      backgroundColor: kLine,
    ),
  );
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge, required this.onTap});

  final Badge badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = badge;
    return Opacity(
      opacity: b.unlocked ? 1 : 0.55,
      child: Material(
        color: kCard,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                BadgeGlyph(b),
                const SizedBox(height: 6),
                Text(
                  b.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                  ),
                ),
                if (!b.unlocked) ...[
                  const SizedBox(height: 6),
                  FractionallySizedBox(
                    widthFactor: 0.7,
                    child: _Bar(value: b.progress, color: kMuted),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    b.target > 1 ? '${b.value}/${b.target}' : 'à faire',
                    style: const TextStyle(fontSize: 10, color: kMuted),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _medal(Badge b, double size) => Container(
  width: size,
  height: size,
  alignment: Alignment.center,
  decoration: BoxDecoration(
    color: kCard2,
    shape: BoxShape.circle,
    border: b.unlocked ? Border.all(color: kAccent, width: 2) : null,
  ),
  child: BadgeGlyph(b, size: size * 0.4),
);

/// Fiche d'un badge de [playerId] : le match qui l'a débloqué, ou ce qu'il
/// reste à faire.
void showBadgeSheet(
  BuildContext context,
  AppStore store,
  String playerId,
  Badge b,
) {
  Widget box(List<Widget> children) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: kBg,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );

  final Widget detail;
  if (b.unlockedBy case final dm?) {
    final m = dm.match;
    final onB = m.teamB.contains(playerId);
    // Numéro 1 peut venir d'un match des autres (le leader a perdu) : la
    // date suffit alors.
    final played = onB || m.teamA.contains(playerId);
    detail = box([
      Label('Débloqué le ${fmtDate(dm.date)}'),
      if (played) ...[
        const SizedBox(height: 6),
        Text(
          '${store.teamName(onB ? m.teamB : m.teamA)} contre '
          '${store.teamName(onB ? m.teamA : m.teamB)}',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Num(scoreLine(m, playerId), size: 22),
      ],
    ]);
  } else if (b.target > 1) {
    final who = b.hint == null
        ? null
        : (store.playerById(b.hint)?.name ?? b.hint!);
    detail = box([
      Row(
        children: [
          Expanded(
            child: Text(
              who == null
                  ? 'Progression'
                  : (store.playerById(b.hint) != null ? 'Avec $who' : 'À $who'),
              style: const TextStyle(fontSize: 14),
            ),
          ),
          Text(
            '${b.value} / ${b.target}',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      const SizedBox(height: 8),
      _Bar(value: b.progress, color: kAccent, height: 6),
    ]);
  } else {
    detail = box([
      const Text(
        'Pas encore obtenu.',
        style: TextStyle(fontSize: 14, color: kMuted),
      ),
    ]);
  }

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: kCard,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _medal(b, 84),
            const SizedBox(height: 10),
            Num(b.label, size: 28),
            const SizedBox(height: 4),
            Text(
              b.condition,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: kMuted),
            ),
            const SizedBox(height: 14),
            detail,
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => Navigator.pop(sheet),
              child: const Text('Compris'),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Ids des badges débloqués de « moi », pour repérer les nouveaux.
Set<String> unlockedIds(AppStore store) {
  final me = store.meId;
  if (me == null) return {};
  return {
    for (final b in badgesOf(store, me))
      if (b.unlocked) b.id,
  };
}

/// Annonce les badges de « moi » débloqués depuis [before].
Future<void> announceNewBadges(
  BuildContext context,
  AppStore store,
  Set<String> before,
) async {
  final me = store.meId;
  if (me == null) return;
  final fresh = [
    for (final b in badgesOf(store, me))
      if (b.unlocked && !before.contains(b.id)) b,
  ];
  if (fresh.isEmpty) return;
  final cardKey = GlobalKey();
  final shown = fresh.take(3).toList();
  await showDialog<void>(
    context: context,
    builder: (dialog) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            key: cardKey,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
              decoration: BoxDecoration(
                color: kCard,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: kAccent, width: 1.5),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    fresh.length == 1
                        ? 'NOUVEAU BADGE'
                        : '${fresh.length} NOUVEAUX BADGES',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2,
                      color: kAccent,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      for (final b in shown)
                        SizedBox(
                          width: 110,
                          child: Column(
                            children: [
                              _medal(b, 76),
                              const SizedBox(height: 8),
                              Num(b.label, size: 20),
                              const SizedBox(height: 4),
                              Text(
                                b.condition,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: kMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  if (fresh.length > shown.length) ...[
                    const SizedBox(height: 10),
                    Text(
                      'et ${fresh.length - shown.length} autre(s) dans tes stats',
                      style: const TextStyle(fontSize: 13, color: kMuted),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'PadelScore · ${store.nameOf(me)}',
                    style: const TextStyle(fontSize: 12, color: kMuted),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: kText,
                    side: const BorderSide(color: kMuted),
                  ),
                  onPressed: () => shareImage(cardKey, 'padelscore-badge.png'),
                  child: const Text('Partager'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => Navigator.pop(dialog),
                  child: const Text('Super'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
