import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../places.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class SessionFormScreen extends StatefulWidget {
  const SessionFormScreen({super.key, required this.store, this.existing});

  final AppStore store;
  final Session? existing;

  @override
  State<SessionFormScreen> createState() => _SessionFormScreenState();
}

class _SessionFormScreenState extends State<SessionFormScreen> {
  late final Session s;

  AppStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    s =
        widget.existing?.copy() ??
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

  void _addMatch() {
    final p = s.playerIds;
    if (p.length < 2) {
      _toast('Sélectionne au moins 2 joueurs');
      return;
    }
    final n = s.matches.length;
    List<String> a;
    List<String> b;
    if (p.length == 4) {
      // Les 3 façons de former deux paires, à tour de rôle.
      const pairings = [
        [0, 1, 2, 3],
        [0, 2, 1, 3],
        [0, 3, 1, 2],
      ];
      final q = pairings[n % 3];
      a = [p[q[0]], p[q[1]]];
      b = [p[q[2]], p[q[3]]];
    } else {
      a = [p[n % p.length]];
      b = [p[(n + 1) % p.length]];
    }
    setState(
      () => s.matches.add(PadelMatch(teamA: a, teamB: b, sets: [SetScore()])),
    );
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
    store.saveSession(s);
    Navigator.pop(context);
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
          Row(
            children: [
              Expanded(
                flex: 3,
                child: _TapField(
                  label: 'Date',
                  value: DateFormat('EEE d MMM y', 'fr_FR').format(s.date),
                  onTap: _pickDate,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: _TapField(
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
                _Pill(
                  label: p.name,
                  status: store.linkStatusOf(p.id),
                  fill: s.playerIds.contains(p.id) ? kAccent : null,
                  onTap: () => _togglePlayer(p.id),
                ),
              _Pill(label: '+ Nouveau', muted: true, onTap: _newPlayer),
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
                _Segment(
                  label: '6 jeux',
                  selected: s.gamesPerSet == 6,
                  onTap: () => setState(() => s.gamesPerSet = 6),
                ),
                _Segment(
                  label: '9 jeux',
                  selected: s.gamesPerSet == 9,
                  onTap: () => setState(() => s.gamesPerSet = 9),
                ),
                _Segment(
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
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: kText,
              side: const BorderSide(color: kMuted),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _addMatch,
            child: const Text('+ Ajouter un match'),
          ),
        ],
      ),
    );
  }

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
              Expanded(child: Num('Match ${index + 1}', size: 20)),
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
                _Pill(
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

class _TapField extends StatelessWidget {
  const _TapField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Label(label),
      const SizedBox(height: 6),
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 48,
          width: double.infinity,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: kCard,
            border: Border.all(color: kLine),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(value, style: const TextStyle(fontSize: 15)),
        ),
      ),
    ],
  );
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.onTap,
    this.fill,
    this.muted = false,
    this.status,
  });

  final String label;

  /// État du rattachement du joueur, pour son pictogramme.
  final String? status;
  final VoidCallback onTap;
  final Color? fill;
  final bool muted;

  @override
  Widget build(BuildContext context) => Material(
    color: fill ?? Colors.transparent,
    shape: StadiumBorder(
      side: fill != null
          ? BorderSide.none
          : BorderSide(color: muted ? kMuted : kLine),
    ),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (status != null) ...[
              PlayerMark(
                status!,
                size: 18,
                color: fill != null
                    ? kBg
                    : (status == 'accepted' ? null : kMuted),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: fill != null ? kBg : (muted ? kMuted : kText),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Material(
      color: selected ? kAccent : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? kBg : kText,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Case de saisie du nombre de jeux d'une équipe dans un set.
///
/// La case se vide à la prise de focus (l'ancien score reste affiché en
/// grisé) et passe à la suivante dès que le score saisi ne peut plus être
/// complété par un second chiffre.
class ScoreBox extends StatefulWidget {
  const ScoreBox({
    super.key,
    required this.value,
    required this.won,
    required this.maxScore,
    required this.last,
    required this.onChanged,
  });

  final int value;
  final bool won;

  /// Plus grand score possible dans un set, pour savoir si un second chiffre
  /// peut encore suivre.
  final int maxScore;

  /// Dernière case du match : la saisie ferme le clavier au lieu d'avancer.
  final bool last;
  final ValueChanged<int> onChanged;

  @override
  State<ScoreBox> createState() => _ScoreBoxState();
}

class _ScoreBoxState extends State<ScoreBox> {
  late final _controller = TextEditingController(text: '${widget.value}');
  late final _focus = FocusNode()..addListener(_onFocus);

  // Vider la case garantit que retaper le même score (0 sur 0) est bien vu
  // comme une saisie.
  void _onFocus() {
    if (_focus.hasFocus) {
      _controller.clear();
    } else if (_controller.text.isEmpty) {
      _controller.text = '${widget.value}';
    }
  }

  void _onChanged(String v) {
    if (v.isEmpty) return;
    final n = int.parse(v);
    widget.onChanged(n);
    if (v.length == 2 || n == 0 || n * 10 > widget.maxScore) {
      widget.last ? _focus.unfocus() : _focus.nextFocus();
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 44,
    height: 44,
    child: TextField(
      controller: _controller,
      focusNode: _focus,
      // Pas de poignée de curseur : elle recouvrirait la case du dessous.
      enableInteractiveSelection: false,
      keyboardType: TextInputType.number,
      textInputAction: widget.last
          ? TextInputAction.done
          : TextInputAction.next,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(2),
      ],
      textAlign: TextAlign.center,
      onChanged: _onChanged,
      style: TextStyle(
        fontFamily: kCondensed,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: widget.won ? kBg : kText,
      ),
      decoration: InputDecoration(
        contentPadding: EdgeInsets.zero,
        hintText: '${widget.value}',
        hintStyle: const TextStyle(color: kMuted),
        fillColor: widget.won ? kText : kBg,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: widget.won ? kText : kLine),
        ),
      ),
    ),
  );
}

/// Champ de lieu avec suggestions : lieux déjà utilisés puis OpenStreetMap.
class PlaceField extends StatefulWidget {
  const PlaceField({
    super.key,
    required this.initial,
    required this.known,
    required this.onChanged,
  });

  final String initial;
  final List<PlaceSuggestion> known;
  final void Function(String name, String address) onChanged;

  @override
  State<PlaceField> createState() => _PlaceFieldState();
}

class _PlaceFieldState extends State<PlaceField> {
  late final _controller = TextEditingController(text: widget.initial);
  Timer? _debounce;
  List<PlaceSuggestion> _remote = [];
  bool _open = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onText(String text) {
    widget.onChanged(text, '');
    _debounce?.cancel();
    setState(() {
      _open = true;
      _remote = [];
    });
    final query = text.trim();
    if (query.length < 3) return;
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      final results = await searchPlaces(query);
      if (mounted && _controller.text.trim() == query) {
        setState(() => _remote = results);
      }
    });
  }

  void _select(PlaceSuggestion p) {
    _controller.text = p.name;
    widget.onChanged(p.name, p.address);
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) {
    final q = _controller.text.trim().toLowerCase();
    final known = widget.known
        .where((p) => p.name.toLowerCase().contains(q))
        .take(3)
        .toList();
    final suggestions = !_open
        ? const <PlaceSuggestion>[]
        : [
            ...known,
            ..._remote.where((r) => known.every((k) => k.name != r.name)),
          ];
    return Column(
      children: [
        TextField(
          controller: _controller,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            hintText: 'Club, ville…',
            prefixIcon: Icon(Icons.place_outlined, color: kMuted),
          ),
          onTap: () => setState(() => _open = true),
          onChanged: _onText,
        ),
        if (suggestions.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: kCard2,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                for (final p in suggestions)
                  ListTile(
                    dense: true,
                    title: Text(
                      p.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: p.address.isEmpty
                        ? null
                        : Text(
                            p.address,
                            style: const TextStyle(fontSize: 12, color: kMuted),
                          ),
                    trailing: p.count == null
                        ? null
                        : Text(
                            '${p.count} session${p.count! > 1 ? 's' : ''}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: kAccent,
                            ),
                          ),
                    onTap: () => _select(p),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
