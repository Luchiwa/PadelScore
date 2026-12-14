import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets.dart';

/// Petits éléments du formulaire de session : champ à toucher, pastille de
/// joueur, segment du format de set.
class TapField extends StatelessWidget {
  const TapField({
    super.key,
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

class PlayerPill extends StatelessWidget {
  const PlayerPill({
    super.key,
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

class FormatSegment extends StatelessWidget {
  const FormatSegment({
    super.key,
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
