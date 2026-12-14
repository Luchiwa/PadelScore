import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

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
