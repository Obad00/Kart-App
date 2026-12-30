import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/theme/kart_tokens.dart';
import 'package:kart_app/features/explore/models/community_palette.dart';
import 'package:kart_app/shared/utils/color_contrast.dart';

void main() {
  test('texte, bouton et barre d’état lisibles sur toutes les couleurs', () {
    final colors = [
      for (var hue = 0.0; hue < 360; hue += 10)
        for (final saturation in [0.3, 0.7, 1.0])
          for (final light in [0.1, 0.35, 0.5, 0.65, 0.9])
            HSLColor.fromAHSL(1, hue, saturation, light).toColor(),
      const Color(0xFF3B82F6),
      const Color(0xFFFACC15),
      const Color(0xFFEC4899),
      KartTokens.night,
      Colors.white,
      Colors.black,
    ];
    for (final color in colors) {
      for (final look in CommunityLook.values) {
        for (final tokens in [KartTokens.light, KartTokens.dark]) {
          final p = CommunityPalette.of(color, look, sheet: tokens.sheetBackground, tokens: tokens);
          final statusBar = p.lightStatusBar ? Colors.white : Colors.black;
          for (final (name, front, back) in [
            ('texte', p.text, p.background),
            ('description', p.muted, p.background),
            ('bouton', p.onButton, p.button),
            ('barre d’état', statusBar, p.background),
          ]) {
            expect(ColorContrast.ratio(front, back), greaterThanOrEqualTo(ColorContrast.textRatio), reason: '$name $color ${look.name}');
          }
        }
      }
    }
  });
}
