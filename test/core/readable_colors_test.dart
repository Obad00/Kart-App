import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/core/theme/kart_tokens.dart';
import 'package:kart_app/shared/utils/color_contrast.dart';

/// Textes lisibles (4,5:1) dans les deux thèmes, sur la page comme sur une
/// carte ou une pastille teintée.
void main() {
  for (final (name, theme) in [('clair', AppTheme.light()), ('sombre', AppTheme.dark())]) {
    testWidgets('$name : gris, initiales et couleurs de texte', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Builder(builder: (c) {
          context = c;
          return const SizedBox();
        }),
      ));
      final tokens = KartTokens.of(context);
      final backgrounds = [tokens.pageBackground, tokens.sheetBackground, tokens.softFill];
      void readable(Color text, Color background, String what) => expect(
          ColorContrast.ratio(text, background), greaterThanOrEqualTo(4.5),
          reason: '$what sur $background');

      final faded = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65);
      for (final background in backgrounds) {
        readable(tokens.textSecondary, background, 'textSecondary');
        readable(ColorContrast.composite(faded, background), background, 'texte à 65 %');
      }
      readable(Colors.white, KartTokens.initialsBackground(context), 'initiales');
      for (final color in [Colors.green, Colors.redAccent, const Color(0xFF3B82F6), const Color(0xFF8B5CF6)]) {
        final text = KartTokens.textColor(context, color);
        for (final background in backgrounds) {
          readable(text, background, 'couleur $color');
        }
        readable(text, ColorContrast.composite(color.withValues(alpha: 0.12), tokens.pageBackground), 'pastille $color');
      }
    });
  }
}
