import 'package:flutter/material.dart';
import 'package:rhythmo/core/design/design.dart';

/// The same pulse-play artwork used by the Android launcher.
class RhythmoMark extends StatelessWidget {
  const RhythmoMark({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'ریتمو',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: RhythmoColors.markTile,
          borderRadius: BorderRadius.circular(size * 0.28),
          border: Border.all(color: RhythmoColors.softBorder),
          boxShadow: [
            BoxShadow(
              color: RhythmoColors.primary.withValues(alpha: 0.18),
              offset: const Offset(0, 8),
              blurRadius: 22,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child:
            Image.asset('assets/icon/rhythmo.png', excludeFromSemantics: true),
      ),
    );
  }
}
