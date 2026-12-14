import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// Partage en image le widget sous le [RepaintBoundary] de [key].
Future<void> shareImage(GlobalKey key, String fileName) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 3);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsBytes(bytes!.buffer.asUint8List());
  await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
}

/// Affiche l'aperçu du récap d'une session et permet de le partager en image.
void showShareSheet(BuildContext context, AppStore store, Session session) {
  final cardKey = GlobalKey();

  Future<void> share() => shareImage(cardKey, 'padelscore-session.png');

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
                  child: _RecapCard(store: store, session: session),
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: share,
              icon: const Icon(Icons.share),
              label: const Text('Partager l\'image'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _RecapCard extends StatelessWidget {
  const _RecapCard({required this.store, required this.session});

  final AppStore store;
  final Session session;

  @override
  Widget build(BuildContext context) {
    // Victoires de chaque joueur sur la session.
    final wins = {for (final id in session.playerIds) id: 0};
    for (final m in session.matches) {
      final winners = m.result > 0
          ? m.teamA
          : (m.result < 0 ? m.teamB : const <String>[]);
      for (final id in winners) {
        wins[id] = (wins[id] ?? 0) + 1;
      }
    }
    final ranked = wins.keys.toList()
      ..sort((a, b) => wins[b]!.compareTo(wins[a]!));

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
          const SizedBox(height: 4),
          Num(
            DateFormat('EEEE d MMMM y', 'fr_FR').format(session.date),
            size: 26,
          ),
          if (session.placeName.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              session.placeName,
              style: const TextStyle(fontSize: 14, color: kMuted),
            ),
          ],
          for (var i = 0; i < session.matches.length; i++) ...[
            const SizedBox(height: 14),
            _matchBlock(i, session.matches[i]),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final id in ranked)
                Text(
                  '${store.nameOf(id)} ${wins[id]} V',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: wins[id] == wins[ranked.first] && wins[id]! > 0
                        ? kAccent
                        : kMuted,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _matchBlock(int index, PadelMatch m) {
    Widget row(List<String> team, bool isA) {
      final won = isA ? m.result > 0 : m.result < 0;
      return Row(
        children: [
          Expanded(
            child: Text(
              store.teamName(team),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: won ? FontWeight.w700 : FontWeight.w500,
                color: won ? kText : kMuted,
              ),
            ),
          ),
          for (final s in m.sets)
            SizedBox(
              width: 28,
              child: Align(
                alignment: Alignment.centerRight,
                child: Num(
                  '${isA ? s.a : s.b}',
                  size: 22,
                  color: (isA ? s.a > s.b : s.b > s.a) ? kAccent : kMuted,
                ),
              ),
            ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Label('Match ${index + 1}'),
          const SizedBox(height: 6),
          row(m.teamA, true),
          const SizedBox(height: 4),
          row(m.teamB, false),
        ],
      ),
    );
  }
}
