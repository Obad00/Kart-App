// Texte d'un bouton plein : blanc ou bleu nuit, le plus lisible des deux.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/theme/kart_tokens.dart';
import 'package:kart_app/shared/utils/color_contrast.dart';
import 'package:kart_app/shared/utils/company_color_helper.dart';

void main() {
  const night = KartTokens.night, white = Colors.white;
  // Gris moyen : aucune des deux n'atteint 4,5:1, la meilleure est gardée.
  for (final (name, background, text, minimum) in [
    ('doré', const Color(0xFFD4AF37), night, 4.5),
    ('jaune', const Color(0xFFF59E0B), night, 4.5),
    ('vert foncé', const Color(0xFF15803D), white, 4.5),
    ('vert clair', const Color(0xFF22C55E), night, 4.5),
    ('bleu KART', KartTokens.fillBlue, white, 4.5),
    ('bleu clair', const Color(0xFF60A5FA), night, 4.5),
    ('bleu nuit', night, white, 4.5),
    ('rouge', const Color(0xFFDC2626), white, 4.5),
    ('blanc', white, night, 4.5),
    ('noir', Colors.black, white, 4.5),
    ('gris clair', const Color(0xFFD1D5DB), night, 4.5),
    ('gris foncé', const Color(0xFF4B5563), white, 4.5),
    ('gris moyen', const Color(0xFF808080), white, 3.8),
  ]) {
    test(name, () {
      expect(readableForegroundOn(background), text);
      expect(ColorContrast.ratio(text, background), greaterThanOrEqualTo(minimum));
    });
  }

  test('sur toutes les couleurs, le meilleur des deux', () {
    var worst = 21.0;
    for (var r = 0; r < 256; r += 15) {
      for (var g = 0; g < 256; g += 15) {
        for (var b = 0; b < 256; b += 15) {
          final color = Color.fromARGB(255, r, g, b);
          final chosen = ColorContrast.ratio(readableForegroundOn(color), color);
          expect(chosen, greaterThanOrEqualTo(ColorContrast.ratio(white, color)));
          expect(chosen, greaterThanOrEqualTo(ColorContrast.ratio(night, color)));
          if (chosen < worst) worst = chosen;
        }
      }
    }
    expect(worst, greaterThan(3.8));
  });
}
