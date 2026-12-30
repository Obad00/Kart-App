import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/core/theme/kart_tokens.dart';
import 'package:kart_app/core/theme/theme_provider.dart';
import 'package:kart_app/shared/utils/color_contrast.dart';
import 'package:kart_app/shared/widgets/auth_text_field.dart';
import 'package:kart_app/shared/widgets/expandable_text.dart';
import 'package:kart_app/shared/widgets/theme_toggle_widget.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Boutons pleins, interrupteurs et choix du thème : le même bleu foncé dans
/// les deux thèmes ; icônes et liens gardent leur bleu clair.
void main() {
  const themes = {'clair': ThemeMode.light, 'sombre': ThemeMode.dark};

  Widget app(ThemeMode mode, Widget child) => MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: mode,
        home: Scaffold(body: Center(child: child)),
      );

  test('le blanc se lit sur le bleu plein, les icônes gardent leur bleu', () {
    expect(ColorContrast.ratio(Colors.white, KartTokens.fillBlue), greaterThanOrEqualTo(4.5));
    for (final tokens in [KartTokens.light, KartTokens.dark]) {
      expect(tokens.activeBlue, const Color(0xFF3B82F6));
    }
    expect(KartTokens.fillFor(const Color(0xFF3B82F6)), KartTokens.fillBlue);
    expect(KartTokens.fillFor(const Color(0xFF8B5CF6)), const Color(0xFF8B5CF6));
  });

  for (final MapEntry(key: name, value: mode) in themes.entries) {
    testWidgets('$name : boutons pleins en bleu, texte blanc', (tester) async {
      await tester.pumpWidget(app(
          mode,
          Column(children: [
            FilledButton(onPressed: () {}, child: const Text('un')),
            FilledButton.tonalIcon(onPressed: () {}, icon: const Icon(Icons.add), label: const Text('deux')),
            ElevatedButton(onPressed: () {}, child: const Text('trois')),
          ])));
      for (final label in ['un', 'deux', 'trois']) {
        final material = tester.widget<Material>(find.ancestor(of: find.text(label), matching: find.byType(Material)).first);
        expect(material.color, KartTokens.fillBlue, reason: label);
        expect(material.textStyle?.color, Colors.white, reason: label);
      }
    });

    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      testWidgets('$name, ${platform.name} : interrupteur allumé en bleu', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        await tester.pumpWidget(app(mode, Switch.adaptive(value: true, onChanged: (_) {})));
        final painted = Material.of(tester.element(find.byType(Switch)));
        debugDefaultTargetPlatformOverride = null;
        expect(painted, paints..rrect(color: KartTokens.fillBlue));
      });
    }

    testWidgets('$name : le choix du thème dit le thème affiché', (tester) async {
      SharedPreferences.setMockInitialValues({'app_theme_mode': mode.name});
      final provider = ThemeProvider();
      await tester.pumpWidget(ChangeNotifierProvider.value(value: provider, child: app(mode, const ThemeToggleWidget())));
      await tester.pumpAndSettle();
      expect(find.text('Mode $name activé'), findsOneWidget);
      final icon = tester.widget<Icon>(find.byType(Icon).first);
      expect(icon.color, const Color(0xFF3B82F6));
      final chosen = tester.widget<AnimatedContainer>(
          find.ancestor(of: find.text(name == 'clair' ? 'Clair' : 'Sombre'), matching: find.byType(AnimatedContainer)).first);
      expect((chosen.decoration! as BoxDecoration).color, KartTokens.fillBlue);

      await provider.setThemeMode(ThemeMode.system);
      await tester.pumpAndSettle();
      expect(find.text('Mode $name activé, comme le téléphone'), findsOneWidget);
    });

    testWidgets('$name : libellé du champ actif lisible', (tester) async {
      await tester.pumpWidget(app(mode, AuthTextField(label: 'Mot de passe', controller: TextEditingController(), hint: '')));
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      final color = DefaultTextStyle.of(tester.element(find.text('Mot de passe'))).style.color!;
      expect(color, mode == ThemeMode.light ? KartTokens.fillBlue : const Color(0xFFF6F6F8));
      final page = (mode == ThemeMode.light ? KartTokens.light : KartTokens.dark).pageBackground;
      expect(ColorContrast.ratio(color, page), greaterThanOrEqualTo(4.5));
    });
  }

  testWidgets('« Voir plus » : 44 px à toucher, même hauteur de page', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(app(ThemeMode.light, SizedBox(width: 300, child: SingleChildScrollView(child: ExpandableText('mot ' * 200)))));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

    final text = tester.getRect(find.textContaining('mot mot'));
    final label = tester.getRect(find.text('Voir plus'));
    final whole = tester.getRect(find.byType(ExpandableText));
    expect(label.top - text.bottom, lessThan(8));
    expect(whole.bottom - text.bottom, lessThan(28));

    // 40 px au-dessus du bas du bouton : encore dans la zone.
    await tester.tapAt(Offset(label.center.dx, whole.bottom - 40));
    await tester.pumpAndSettle();
    expect(find.text('Voir moins'), findsOneWidget);
    // Le reste du texte ne réagit pas.
    await tester.tapAt(tester.getRect(find.textContaining('mot mot')).topLeft + const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Voir moins'), findsOneWidget);
    semantics.dispose();
  });
}
