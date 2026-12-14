import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../pairings.dart';
import '../places.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'badge_sheet.dart';
import 'place_field.dart';
import 'score_box.dart';
import 'session_form_fields.dart';

class SessionFormScreen extends StatefulWidget {
  const SessionFormScreen({
    super.key,
    required this.store,
    this.existing,
    this.replayOf,
  });

  final AppStore store;
  final Session? existing;

  /// Session à rejouer : la nouvelle en reprend les joueurs, le lieu, le
  /// format et les paires du dernier match.
  final Session? replayOf;

  @override
  State<SessionFormScreen> createState() => _SessionFormScreenState();
}

class _SessionFormScreenState extends State<SessionFormScreen> {
  late final Session s;

  AppStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    final replayOf = widget.replayOf;
    s =
        widget.existing?.copy() ??
        (replayOf != null
            ? replaySession(
                replayOf,
                id: newId(),
                now: DateTime.now(),
                knownPlayers: {for (final p in store.players) p.id},
              )
            : null) ??
        Session(
          id: newId(),
          date: DateTime.now(),
          playerIds: [if (store.meId != null) store.meId!],
          matches: [],
        );
  }

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: s.date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d == null) return;
    setState(
      () =>
          s.date = DateTime(d.year, d.month, d.day, s.date.hour, s.date.minute),
    );
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(s.date),
    );
    if (t == null) return;
    setState(
      () => s.date = DateTime(
        s.date.year,
        s.date.month,
        s.date.day,
        t.hour,
        t.minute,
      ),
    );
  }

  void _togglePlayer(String id) {
    setState(() {
      if (s.playerIds.remove(id)) {
        for (final m in s.matches) {
          m.teamA.remove(id);
          m.teamB.remove(id);
        }
      } else if (s.playerIds.length < 4) {
        s.playerIds.add(id);
      } else {
        _toast('4 joueurs maximum par session');
      }
    });
  }

  Future<void> _newPlayer() async {
    final name = await askText(context, title: 'Nouveau joueur');
    if (name == null || name.isEmpty) return;
    final p = store.addPlayer(name);
    setState(() {
      if (s.playerIds.length < 4) s.playerIds.add(p.id);
    });
  }

  Future<void> _customFormat() async {
    final v = await askText(
      context,
      title: 'Jeux pour gagner un set',
      initial: '${s.gamesPerSet}',
      numeric: true,
    );
    final n = int.tryParse(v ?? '');
    if (n == null || n < 1 || n > 99) return;
    setState(() => s.gamesPerSet = n);
  }

  /// Ajoute un match avec une combinaison pas encore jouée.
  void _addMatch() {
    if (s.playerIds.length < 2) {
      _toast('Sélectionne au moins 2 joueurs');
      return;
    }
    final p = otherPairs(s.playerIds, s.matches);
    setState(
      () =>
          s.matches.add(PadelMatch(teamA: p.a, teamB: p.b, sets: [SetScore()])),
    );
  }

  void _rematch() {
    final last = s.matches.last;
    if (last.teamA.isEmpty || last.teamA.length != last.teamB.length) {
      return _toast('Le match précédent n\'a pas deux équipes complètes');
    }
    setState(() => s.matches.add(rematch(last)));
  }

  void _swapPairs(PadelMatch m) {
    final p = swapPairs(s.playerIds, m);
    if (p == null) return;
    setState(() {
      m.teamA = p.a;
      m.teamB = p.b;
    });
  }

  /// Équipe 1 → équipe 2 → au repos → équipe 1.
  void _cycleTeam(PadelMatch m, String id) {
    setState(() {
      if (m.teamA.remove(id)) {
        m.teamB.add(id);
      } else if (!m.teamB.remove(id)) {
        m.teamA.add(id);
      }
    });
  }

  void _save() {
    if (s.playerIds.length < 2) return _toast('Sélectionne au moins 2 joueurs');
    if (s.matches.isEmpty) return _toast('Ajoute au moins un match');
    for (var i = 0; i < s.matches.length; i++) {
      final m = s.matches[i];
      if (m.teamA.isEmpty ||
          m.teamA.length > 2 ||
          m.teamA.length != m.teamB.length) {
        return _toast(
          'Match ${i + 1} : chaque équipe doit avoir 1 ou 2 joueurs',
        );
      }
      if (m.gamesA + m.gamesB == 0) {
        return _toast('Match ${i + 1} : saisis le score');
      }
    }
    s.placeName = s.placeName.trim();
    final before = unlockedIds(store);
    store.saveSession(s);
    final nav = Navigator.of(context)..pop();
    announceNewBadges(nav.context, store, before);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Supprimer cette session ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer', style: TextStyle(color: kLoss)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    store.deleteSession(s.id);
    Navigator.pop(context);
  }

  List<PlaceSuggestion> _knownPlaces() {
    final counts = <String, int>{};
    final addresses = <String, String>{};
    for (final x in store.sessions) {
      if (x.placeName.isEmpty) continue;
      counts[x.placeName] = (counts[x.placeName] ?? 0) + 1;
      addresses.putIfAbsent(x.placeName, () => x.placeAddress);
    }
    return [
      for (final e in counts.entries)
        PlaceSuggestion(e.key, addresses[e.key]!, count: e.value),
    ]..sort((a, b) => b.count!.compareTo(a.count!));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null ? 'Nouvelle session' : 'Modifier la session',
        ),
        actions: [
          if (widget.existing != null)
            IconButton(
              tooltip: 'Supprimer',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            onPressed: _save,
            child: const Text('Enregistrer la session'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          if (widget.replayOf case final old?) ...[
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: const BoxDecoration(
                color: kCard2,
                border: Border(left: BorderSide(color: kAccent, width: 3)),
                borderRadius: BorderRadius.all(Radius.circular(10)),
              ),
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: '↻ Comme le '),
                    TextSpan(
                      text: fmtDate(old.date),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(
                      text: s.playerIds.length < old.playerIds.length
                          ? ' : même lieu, même format, sans les joueurs '
                                'supprimés depuis.'
                          : ' : mêmes joueurs, même lieu, même format.',
                    ),
                  ],
                ),
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
            ),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TapField(
                  label: 'Date',
                  value: DateFormat('EEE d MMM y', 'fr_FR').format(s.date),
                  onTap: _pickDate,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: TapField(
                  label: 'Heure',
                  value: DateFormat('HH:mm').format(s.date),
                  onTap: _pickTime,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Label('Lieu'),
          const SizedBox(height: 6),
          PlaceField(
            initial: s.placeName,
            known: _knownPlaces(),
            onChanged: (name, address) {
              s.placeName = name;
              s.placeAddress = address;
            },
          ),
          const SizedBox(height: 18),
          Label('Joueurs · ${s.playerIds.length} sélectionné(s)'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in store.players)
                PlayerPill(
                  label: p.name,
                  status: store.linkStatusOf(p.id),
                  fill: s.playerIds.contains(p.id) ? kAccent : null,
                  onTap: () => _togglePlayer(p.id),
                ),
              PlayerPill(label: '+ Nouveau', muted: true, onTap: _newPlayer),
            ],
          ),
          if (store.leagues.isNotEmpty && s.playerIds.length >= 2) ...[
            const SizedBox(height: 12),
            _leagueInfo(),
          ],
          const SizedBox(height: 18),
          const Label('Format des sets'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: kCard,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                FormatSegment(
                  label: '6 jeux',
                  selected: s.gamesPerSet == 6,
                  onTap: () => setState(() => s.gamesPerSet = 6),
                ),
                FormatSegment(
                  label: '9 jeux',
                  selected: s.gamesPerSet == 9,
                  onTap: () => setState(() => s.gamesPerSet = 9),
                ),
                FormatSegment(
                  label: s.gamesPerSet == 6 || s.gamesPerSet == 9
                      ? 'Perso…'
                      : '${s.gamesPerSet} jeux',
                  selected: s.gamesPerSet != 6 && s.gamesPerSet != 9,
                  onTap: _customFormat,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < s.matches.length; i++) ...[
            _matchCard(i, s.matches[i]),
            const SizedBox(height: 12),
          ],
          if (s.matches.isEmpty)
            _addButton('+ Ajouter un match', _addMatch)
          else
            Row(
              children: [
                Expanded(child: _addButton('↻ Revanche', _rematch)),
                const SizedBox(width: 8),
                Expanded(child: _addButton('⇄ Autres paires', _addMatch)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _addButton(String label, VoidCallback onPressed) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
      foregroundColor: kText,
      side: const BorderSide(color: kMuted),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    onPressed: onPressed,
    child: Text(label),
  );

  /// Indique dans quels classements la session comptera, d'après ses joueurs.
  Widget _leagueInfo() {
    Widget tag(String label, bool counts) => Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        border: Border.all(color: counts ? kAccent : kMuted),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            counts ? Icons.check : Icons.close,
            size: 16,
            color: counts ? kAccent : kMuted,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: counts ? kAccent : kMuted,
            ),
          ),
        ],
      ),
    );

    List<String> outsiders(League l) =>
        s.playerIds.where((id) => !l.playerIds.contains(id)).toList();
    final inLeagues = store.leagues.where((l) => outsiders(l).isEmpty);
    // Ligues où il ne manque qu'un joueur : sans doute un invité.
    final nearLeagues = store.leagues
        .where((l) => outsiders(l).length == 1)
        .toList();

    return AppCard(
      padding: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Label('Cette session compte pour'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              tag('Classement global', true),
              for (final l in inLeagues) tag('Ligue ${l.name}', true),
              for (final l in nearLeagues) tag('Ligue ${l.name}', false),
            ],
          ),
          for (final l in nearLeagues) ...[
            const SizedBox(height: 10),
            Text(
              '${store.nameOf(outsiders(l).single)} n\'est pas dans la ligue '
              '${l.name} : les matchs avec ce joueur ne comptent que dans '
              'le classement global.',
              style: const TextStyle(fontSize: 13, color: kMuted),
            ),
            TextButton(
              onPressed: () {
                l.playerIds.add(outsiders(l).single);
                store.saveLeague(l);
                setState(() {});
              },
              child: Text(
                'Ajouter ${store.nameOf(outsiders(l).single)} à ${l.name}',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _matchCard(int index, PadelMatch m) {
    Widget scoreRow(bool isA) {
      final team = isA ? m.teamA : m.teamB;
      return Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                children: team.isEmpty
                    ? const [TextSpan(text: '—')]
                    : playerSpans(
                        store,
                        team,
                        separator: ' + ',
                        markColor: isA ? kAccent : kLoss,
                      ),
              ),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: isA ? kAccent : kLoss,
              ),
            ),
          ),
          for (var i = 0; i < m.sets.length; i++)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              // Ordre de saisie set par set : A1, B1, A2, B2…
              child: FocusTraversalOrder(
                order: NumericFocusOrder(i * 2 + (isA ? 0 : 1)),
                child: ScoreBox(
                  key: ValueKey('${identityHashCode(m)}-$i-$isA'),
                  value: isA ? m.sets[i].a : m.sets[i].b,
                  won: isA
                      ? m.sets[i].a > m.sets[i].b
                      : m.sets[i].b > m.sets[i].a,
                  maxScore: s.gamesPerSet + 1,
                  last: !isA && i == m.sets.length - 1,
                  onChanged: (v) =>
                      setState(() => isA ? m.sets[i].a = v : m.sets[i].b = v),
                ),
              ),
            ),
        ],
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Num('Match ${index + 1}', size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: s.playerIds.length == 4 && m.teamA.length == 2
                    ? Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: kText,
                            side: const BorderSide(color: kLine),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => _swapPairs(m),
                          child: const Text(
                            '⇄ Inverser les paires',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                    : const SizedBox(),
              ),
              IconButton(
                tooltip: 'Supprimer le match',
                onPressed: () => setState(() => s.matches.removeAt(index)),
                icon: const Icon(Icons.close, color: kMuted),
              ),
            ],
          ),
          const Text(
            'Touche un joueur pour changer son équipe',
            style: TextStyle(fontSize: 12, color: kMuted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in s.playerIds)
                PlayerPill(
                  label: store.nameOf(id),
                  fill: m.teamA.contains(id)
                      ? kAccent
                      : (m.teamB.contains(id) ? kLoss : null),
                  muted: !m.teamA.contains(id) && !m.teamB.contains(id),
                  onTap: () => _cycleTeam(m, id),
                ),
            ],
          ),
          const SizedBox(height: 14),
          FocusTraversalGroup(
            policy: OrderedTraversalPolicy(),
            child: Column(
              children: [
                scoreRow(true),
                const SizedBox(height: 8),
                scoreRow(false),
              ],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (m.sets.length > 1)
                TextButton(
                  onPressed: () => setState(() => m.sets.removeLast()),
                  child: const Text('− Set', style: TextStyle(color: kMuted)),
                ),
              if (m.sets.length < 5)
                TextButton(
                  onPressed: () => setState(() => m.sets.add(SetScore())),
                  child: const Text('+ Set'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
