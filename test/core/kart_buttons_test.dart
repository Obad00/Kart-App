// Une seule forme de bouton d'action (14 px, 48 px de haut, semi-gras) et un
// seul trait de carte, dans les deux thèmes.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/core/theme/kart_buttons.dart';
import 'package:kart_app/core/theme/kart_tokens.dart';
import 'package:kart_app/shared/utils/color_contrast.dart';
import 'package:kart_app/shared/widgets/auth_outline_button.dart';
import 'package:kart_app/shared/widgets/auth_primary_button.dart';

void main() {
  for (final (name, theme, tokens) in [
    ('clair', AppTheme.light(), KartTokens.light),
    ('sombre', AppTheme.dark(), KartTokens.dark),
  ]) {
    testWidgets('$name : même forme, même hauteur, même graisse', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Builder(builder: (c) {
            context = c;
            return Column(children: [
              ElevatedButton(onPressed: () {}, child: const Text('a')),
              FilledButton(onPressed: () {}, child: const Text('b')),
              FilledButton.icon(onPressed: () {}, icon: const Icon(Icons.add), label: const Text('c')),
              OutlinedButton(onPressed: () {}, child: const Text('d')),
              AuthPrimaryButton(label: 'e', onTap: () {}),
              AuthOutlineButton(label: 'f', onTap: () {}),
            ]);
          }),
        ),
      ));

      for (final label in ['a', 'b', 'c', 'd']) {
        final material = tester.widget<Material>(
            find.ancestor(of: find.text(label), matching: find.byType(Material)).first);
        expect((material.shape! as RoundedRectangleBorder).borderRadius, KartButtons.borderRadius, reason: label);
        expect(material.textStyle!.fontWeight, FontWeight.w600, reason: label);
        expect(tester.getSize(find.byWidget(material)).height, KartButtons.height, reason: label);
      }
      for (final type in [AuthPrimaryButton, AuthOutlineButton]) {
        final box = find.descendant(of: find.byType(type), matching: find.byType(AnimatedContainer));
        expect(tester.getSize(box).height, KartButtons.height);
        expect((tester.widget<AnimatedContainer>(box).decoration! as BoxDecoration).borderRadius,
            KartButtons.borderRadius);
      }

      // Trait des cartes : jamais la couleur du texte.
      final colors = Theme.of(context).colorScheme;
      expect(colors.outline, tokens.softBorder);
      expect(colors.outlineVariant, tokens.softBorder);
      for (final background in [tokens.pageBackground, tokens.sheetBackground]) {
        expect(ColorContrast.ratio(KartTokens.readableBlue(context), background), greaterThanOrEqualTo(4.5));
      }
    });
  }

  test('aucun bouton Material n\'écrit sa propre forme', () {
    final style = RegExp(r'\b(?:FilledButton|ElevatedButton|OutlinedButton)\.styleFrom\(');
    final own = RegExp(r'StadiumBorder|BorderRadius\.circular\(');
    final faults = <String>[];
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      for (final match in style.allMatches(source)) {
        var depth = 0, end = match.end - 1;
        do {
          if (source[end] == '(') depth++;
          if (source[end] == ')') depth--;
          end++;
        } while (depth > 0);
        final block = source.substring(match.start, end).replaceAll('BorderRadius.circular(KartButtons.radius)', '');
        if (own.hasMatch(block)) faults.add('${file.path} : $block');
      }
    }
    expect(faults, isEmpty);
  });
}
