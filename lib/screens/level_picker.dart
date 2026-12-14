import 'package:flutter/material.dart';

import '../levels.dart';
import '../theme.dart';
import '../widgets.dart';

/// Choix de son niveau dans la grille 1 à 10, avec la description de chaque
/// catégorie. Renvoie `(level: n)`, `(level: null)` pour « aucun niveau »,
/// ou null si l'on revient sans enregistrer.
class LevelPickerScreen extends StatefulWidget {
  const LevelPickerScreen({super.key, this.initial});

  final int? initial;

  @override
  State<LevelPickerScreen> createState() => _LevelPickerScreenState();
}

class _LevelPickerScreenState extends State<LevelPickerScreen> {
  late int? _level = widget.initial;

  Widget _numberButton(int n) {
    final selected = n == _level;
    final style = TextStyle(
      fontFamily: kCondensed,
      fontSize: 22,
      fontWeight: FontWeight.w700,
      color: selected ? kBg : kText,
    );
    return SizedBox(
      width: 52,
      height: 44,
      child: selected
          ? FilledButton(
              style: FilledButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () {},
              child: Text('$n', style: style),
            )
          : OutlinedButton(
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                side: const BorderSide(color: kLine),
              ),
              onPressed: () => setState(() => _level = n),
              child: Text('$n', style: style),
            ),
    );
  }

  Widget _category(LevelCategory c) {
    final current = _level != null && _level! >= c.min && _level! <= c.max;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: current ? kAccent : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Num(c.name, size: 22),
              Text(
                c.range,
                style: const TextStyle(
                  fontSize: 13,
                  color: kMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(c.description, style: const TextStyle(fontSize: 14)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [for (var n = c.min; n <= c.max; n++) _numberButton(n)],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mon niveau')),
    body: ListView(
      // Le bas de la liste reste au-dessus de la barre de navigation.
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        const Text(
          'La grille de 1 à 10 utilisée dans les clubs. Lis les descriptions '
          'et touche le chiffre qui te ressemble. Tes amis le verront.',
          style: TextStyle(fontSize: 14, color: kMuted),
        ),
        const SizedBox(height: 14),
        for (final c in kLevelGrid) _category(c),
        const Text(
          'Grille indicative, non officielle : la FFT ne publie qu\'un '
          'classement de tournoi. Plus tard, ton niveau pourra être calculé '
          'd\'après tes matchs.',
          style: TextStyle(fontSize: 12, color: kMuted),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _level == null
              ? null
              : () => Navigator.pop(context, (level: _level)),
          child: Text(
            _level == null
                ? 'Choisis un niveau'
                : 'Enregistrer · niveau $_level',
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, (level: null)),
          child: const Text(
            'Ne pas indiquer de niveau',
            style: TextStyle(color: kMuted),
          ),
        ),
      ],
    ),
  );
}
