import 'package:flutter/material.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../shared/utils/color_contrast.dart';

/// Haut de la page d'une communauté, à sa couleur. Chaque texte atteint 4,5:1 sur son fond, quelle
/// que soit la couleur choisie pour la communauté.
class CommunityPalette {
  final Color background;
  final Color text;
  final Color muted;
  final Color button;
  final Color onButton;

  const CommunityPalette._(this.background, this.text, this.muted, this.button, this.onButton);

  /// Le blanc est gardé si foncer un peu la couleur suffit à le rendre
  /// lisible (bleu, rose) ; sinon le texte est foncé (jaune).
  static const _whiteAllowed = 3.0;

  factory CommunityPalette.of(Color color) {
    final (fill, onFill) = _solid(color);
    return CommunityPalette._(fill, onFill, _soften(onFill, fill), onFill, onFill == Colors.white ? fill : Colors.white);
  }

  static (Color, Color) _solid(Color color) {
    if (ColorContrast.ratio(Colors.white, color) >= _whiteAllowed) {
      return (ColorContrast.readableOn(color, Colors.white), Colors.white);
    }
    final night = ColorContrast.ratio(KartTokens.night, color) >= ColorContrast.textRatio;
    return (color, night ? KartTokens.night : Colors.black);
  }

  static Color _soften(Color text, Color background) {
    final soft = ColorContrast.composite(text.withValues(alpha: 0.82), background);
    return ColorContrast.ratio(soft, background) >= ColorContrast.textRatio ? soft : text;
  }

  /// Heure et batterie : blanches dès que le blanc est lisible, comme le titre.
  bool get lightStatusBar => ColorContrast.ratio(Colors.white, background) >= ColorContrast.textRatio;
}
