import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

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

/// Bouton dessiné tel quel, dont la zone à toucher monte à 44 px en débordant
/// sur ce qui est au-dessus : la page garde la même hauteur. À réserver aux
/// boutons placés sous un contenu qui ne se touche pas.
class RaisedTouchTarget extends StatelessWidget {
  final VoidCallback onTap;
  final BorderRadius? borderRadius;
  final Widget child;

  const RaisedTouchTarget({super.key, required this.onTap, required this.child, this.borderRadius});

  @override
  Widget build(BuildContext context) => _RaisedTouch(
        onTap: onTap,
        child: InkWell(onTap: onTap, borderRadius: borderRadius, excludeFromSemantics: true, child: child),
      );
}

class _RaisedTouch extends SingleChildRenderObjectWidget {
  final VoidCallback onTap;

  const _RaisedTouch({required this.onTap, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderRaisedTouch(onTap);

  @override
  void updateRenderObject(BuildContext context, _RenderRaisedTouch renderObject) => renderObject.onTap = onTap;
}

class _RenderRaisedTouch extends RenderProxyBox {
  _RenderRaisedTouch(this._onTap);

  VoidCallback _onTap;
  set onTap(VoidCallback value) {
    if (value == _onTap) return;
    _onTap = value;
    markNeedsSemanticsUpdate();
  }

  Rect get _zone => Rect.fromLTRB(
      0, math.min(0, size.height - TouchTarget.size), math.max(size.width, TouchTarget.size), size.height);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!_zone.contains(position)) return false;
    hitTestChildren(result, position: size.center(Offset.zero));
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  @override
  Rect get semanticBounds => _zone;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..isMergingSemanticsOfDescendants = true
      ..isButton = true
      ..onTap = _onTap;
  }
}
