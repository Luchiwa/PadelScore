import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'models.dart';
import 'screens/share_session.dart';
import 'stats.dart';
import 'store.dart';
import 'theme.dart';

String fmtPct(double? v) => v == null ? '–' : '${(v * 100).round()} %';

String fmtDate(DateTime d) => DateFormat('EEE d MMM', 'fr_FR').format(d);

/// Score d'un match, vu du côté de [meId] s'il y a joué.
String scoreLine(PadelMatch m, String? meId) {
  final flip = meId != null && m.teamB.contains(meId);
  return m.sets.map((s) => flip ? '${s.b}-${s.a}' : '${s.a}-${s.b}').join(' ');
}

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = 16});

  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(padding),
    decoration: BoxDecoration(
      color: kCard,
      borderRadius: BorderRadius.circular(16),
    ),
    child: child,
  );
}

class Num extends StatelessWidget {
  const Num(this.text, {super.key, this.size = 24, this.color = kText});

  final String text;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontFamily: kCondensed,
      fontSize: size,
      fontWeight: FontWeight.w700,
      height: 1,
      color: color,
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(child: Num(text, size: 20)),
      if (trailing != null)
        Text(trailing!, style: const TextStyle(fontSize: 12, color: kMuted)),
    ],
  );
}

class Label extends StatelessWidget {
  const Label(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: const TextStyle(
      fontSize: 12,
      color: kMuted,
      fontWeight: FontWeight.w600,
      letterSpacing: 1,
    ),
  );
}

class PctTile extends StatelessWidget {
  const PctTile({
    super.key,
    required this.label,
    required this.pct,
    this.sub,
    this.background = kCard,
  });

  final String label;
  final double? pct;
  final String? sub;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Num(fmtPct(pct), size: 32),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        if (sub != null)
          Text(sub!, style: const TextStyle(fontSize: 12, color: kMuted)),
      ],
    ),
  );
}

/// Les trois pourcentages matchs / sets / jeux d'un bilan.
class TallyTiles extends StatelessWidget {
  const TallyTiles(this.t, {super.key, this.background = kCard});

  final Tally t;
  final Color background;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: PctTile(
          label: 'Matchs',
          pct: t.matchPct,
          sub: '${t.matchesWon} V · ${t.matchesLost} D',
          background: background,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: PctTile(
          label: 'Sets',
          pct: t.setPct,
          sub: '${t.setsWon} sur ${t.sets}',
          background: background,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: PctTile(
          label: 'Jeux',
          pct: t.gamePct,
          sub: '${t.gamesWon} sur ${t.games}',
          background: background,
        ),
      ),
    ],
  );
}

/// Pastilles V / D / N des derniers matchs.
class FormPills extends StatelessWidget {
  const FormPills(this.results, {super.key});

  final List<int> results;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final r in results)
        Container(
          width: 26,
          height: 26,
          margin: const EdgeInsets.only(left: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: r > 0 ? kAccent : null,
            border: r > 0
                ? null
                : Border.all(color: r < 0 ? kLoss : kMuted, width: 1.5),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            r > 0 ? 'V' : (r < 0 ? 'D' : 'N'),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: r > 0 ? kBg : (r < 0 ? kLoss : kMuted),
            ),
          ),
        ),
    ],
  );
}

class EloChart extends StatelessWidget {
  const EloChart(this.values, {super.key});

  final List<double> values;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 96,
    width: double.infinity,
    child: CustomPaint(painter: _EloPainter(values)),
  );
}

class _EloPainter extends CustomPainter {
  _EloPainter(this.values);

  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = kLine
      ..strokeWidth = 1;
    for (final f in [0.25, 0.75]) {
      canvas.drawLine(
        Offset(0, size.height * f),
        Offset(size.width, size.height * f),
        grid,
      );
    }
    if (values.length < 2) return;
    final lo = values.reduce((a, b) => a < b ? a : b);
    final hi = values.reduce((a, b) => a > b ? a : b);
    final span = hi - lo == 0 ? 1.0 : hi - lo;
    Offset point(int i) => Offset(
      6 + (size.width - 12) * i / (values.length - 1),
      6 + (size.height - 12) * (1 - (values[i] - lo) / span),
    );
    final path = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(point(i).dx, point(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = kAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(point(values.length - 1), 5, Paint()..color = kAccent);
  }

  @override
  bool shouldRepaint(_EloPainter old) => old.values != values;
}

class SessionCard extends StatelessWidget {
  const SessionCard({
    super.key,
    required this.session,
    required this.store,
    required this.onTap,
    this.onReplay,
  });

  final Session session;
  final AppStore store;
  final VoidCallback onTap;

  /// Rejouer avec les mêmes : jamais pour une session saisie par un ami.
  final VoidCallback? onReplay;

  @override
  Widget build(BuildContext context) {
    final meId = store.meId;
    var won = 0;
    var lost = 0;
    for (final m in session.matches) {
      final onA = m.teamA.contains(meId);
      if (!onA && !m.teamB.contains(meId)) continue;
      final r = onA ? m.result : -m.result;
      if (r > 0) won++;
      if (r < 0) lost++;
    }
    final n = session.matches.length;
    final title = [
      fmtDate(session.date),
      if (session.placeName.isNotEmpty) session.placeName,
    ].join(' · ');
    return Material(
      color: kCard,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (won + lost > 0)
                    Text(
                      '$won V · $lost D',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: won >= lost ? kAccent : kLoss,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(
                  children: [
                    ...playerSpans(store, session.playerIds),
                    TextSpan(text: ' · $n match${n > 1 ? 's' : ''}'),
                  ],
                ),
                style: const TextStyle(fontSize: 13, color: kMuted),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      session.matches
                          .map((m) => scoreLine(m, meId))
                          .join('  ·  '),
                      style: const TextStyle(
                        fontFamily: kCondensed,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  if (onReplay != null && session.sharedBy == null)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: kAccent,
                        side: const BorderSide(color: kAccent, width: 1.5),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: onReplay,
                      child: const Text('↻ Rejouer'),
                    ),
                  IconButton(
                    tooltip: 'Partager',
                    onPressed: () => showShareSheet(context, store, session),
                    icon: const Icon(Icons.share, color: kMuted),
                  ),
                ],
              ),
              if (session.sharedBy != null)
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: kAccent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Saisie par ${session.sharedBy}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: kBg,
                        ),
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.lock_outline, size: 14, color: kMuted),
                    const SizedBox(width: 4),
                    const Text(
                      'Lecture seule',
                      style: TextStyle(fontSize: 12, color: kMuted),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Demande un texte court (nom de joueur, etc.). Renvoie null si annulé.
Future<String?> askText(
  BuildContext context, {
  required String title,
  String initial = '',
  bool numeric = false,
}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: kCard,
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        keyboardType: numeric ? TextInputType.number : TextInputType.name,
        textCapitalization: TextCapitalization.words,
        onSubmitted: (v) => Navigator.pop(context, v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

/// Choix du classement : global ou l'une des ligues. [onAdd] ajoute une
/// pastille « + Ligue ».
class LeagueChips extends StatelessWidget {
  const LeagueChips({
    super.key,
    required this.store,
    required this.selected,
    required this.onSelected,
    this.onAdd,
  });

  final AppStore store;
  final String? selected;
  final ValueChanged<String?> onSelected;
  final VoidCallback? onAdd;

  Widget _chip(String label, String? id) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: selected == id,
      showCheckmark: false,
      selectedColor: kAccent,
      backgroundColor: kBg,
      labelStyle: TextStyle(
        fontWeight: FontWeight.w700,
        color: selected == id ? kBg : kText,
      ),
      onSelected: (_) => onSelected(id),
    ),
  );

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        _chip('Global', null),
        for (final l in store.leagues) _chip(l.name, l.id),
        if (onAdd != null)
          ActionChip(
            label: const Text('+ Ligue'),
            backgroundColor: kBg,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.w700,
              color: kMuted,
            ),
            onPressed: onAdd,
          ),
      ],
    ),
  );
}

/// Pictogramme devant un joueur : compte rattaché ('accepted') ou demande en
/// attente ('pending'). Un joueur simplement saisi n'en a pas.
class PlayerMark extends StatelessWidget {
  const PlayerMark(this.status, {super.key, this.size = 16, this.color});

  final String status;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => status == 'accepted'
      ? Icon(
          Icons.check_circle_outline,
          size: size,
          color: color ?? kAccent,
          semanticLabel: 'Compte PadelScore',
        )
      : Semantics(
          label: 'Demande en attente',
          child: CustomPaint(
            size: Size.square(size),
            painter: _DashedCircle(color ?? kMuted),
          ),
        );
}

class _DashedCircle extends CustomPainter {
  const _DashedCircle(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width / 9
      ..strokeCap = StrokeCap.round;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.width * 0.4,
    );
    for (var i = 0; i < 8; i++) {
      canvas.drawArc(rect, i * pi / 4, pi / 8, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedCircle old) => old.color != color;
}

List<InlineSpan> markSpans(String? status, {Color? color, double size = 14}) =>
    [
      if (status != null)
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.only(right: 4),
            child: PlayerMark(status, size: size, color: color),
          ),
        ),
    ];

/// Noms de joueurs précédés de leur pictogramme, pour un `Text.rich`.
List<InlineSpan> playerSpans(
  AppStore store,
  List<String> ids, {
  String separator = ', ',
  Color? markColor,
}) => [
  for (var i = 0; i < ids.length; i++) ...[
    if (i > 0) TextSpan(text: separator),
    ...markSpans(store.linkStatusOf(ids[i]), color: markColor),
    TextSpan(text: store.nameOf(ids[i])),
  ],
];

void showToast(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

/// Affiche l'erreur éventuelle d'une action sur le compte. Vrai si tout va bien.
bool toastError(BuildContext context, String? error) {
  if (error != null && context.mounted) showToast(context, error);
  return error == null;
}

/// Pastille « Niv. 4 » : niveau déclaré d'un joueur ayant un compte.
class LevelBadge extends StatelessWidget {
  const LevelBadge(this.level, {super.key});

  final int level;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      border: Border.all(color: kLine),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      'Niv. $level',
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: kText,
      ),
    ),
  );
}
