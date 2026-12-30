import 'package:flutter/material.dart';

/// Zone à toucher d'au moins 44 px autour d'un petit dessin, sans l'agrandir.
class TouchTarget extends StatelessWidget {
  static const double size = 44;

  final VoidCallback? onTap;
  final String? label;

  /// Place du dessin dans la zone quand elle est plus grande que lui.
  final AlignmentGeometry alignment;
  final Widget child;

  const TouchTarget({super.key, required this.onTap, required this.child, this.label, this.alignment = Alignment.center});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: size, minHeight: size),
            child: Align(alignment: alignment, widthFactor: 1, heightFactor: 1, child: child),
          ),
        ),
      );
}
