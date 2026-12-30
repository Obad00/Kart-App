import 'package:flutter/material.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../shared/utils/color_contrast.dart';
import 'community.dart';

/// Haut de la page d'une communauté : deux variantes à l'essai.
enum CommunityLook {
  /// Couleur pleine.
  full,

  /// Teinte douce, comme la pastille de sa carte dans Explorer.
  soft,
}

/// Couleurs du haut de page. Chaque texte atteint 4,5:1 sur son fond, quelle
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

  factory CommunityPalette.of(Color color, CommunityLook look, {required Color sheet, required KartTokens tokens}) {
    final (fill, onFill) = _solid(color);
    if (look == CommunityLook.full) {
      final light = onFill == Colors.white;
      return CommunityPalette._(fill, onFill, _soften(onFill, fill), onFill, light ? fill : Colors.white);
    }
    final background = ColorContrast.composite(color.withValues(alpha: Community.badgeAlpha), sheet);
    return CommunityPalette._(
      background,
      ColorContrast.readableOn(tokens.textPrimary, background),
      ColorContrast.readableOn(tokens.textSecondary, background),
      fill,
      onFill,
    );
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
