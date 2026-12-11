import 'package:flutter/material.dart';

import '../../widgets/glass_surface.dart';
import '../tokens.dart';

/// Shared viewport for secondary app pages and scrollable tools.
class RhythmoPageBody extends StatelessWidget {
  const RhythmoPageBody({
    super.key,
    required this.child,
    this.maxWidth = RhythmoSpace.listWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => RhythmoBackdrop(
        child: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: child,
            ),
          ),
        ),
      );
}
