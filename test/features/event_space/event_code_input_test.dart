import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/features/event_space/widgets/event_code_input.dart';

void main() {
  Future<String?> pump(WidgetTester tester, {ThemeData? theme, String? error}) async {
    String? completed;
    await tester.pumpWidget(MaterialApp(
      theme: theme,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: EventCodeInput(onCompleted: (c) => completed = c, errorText: error),
        ),
      ),
    ));
    await tester.enterText(find.byType(TextField), '004 217');
    await tester.pump();
    return completed;
  }

  testWidgets('collage d’un code avec espace : 6 chiffres, zéros conservés', (tester) async {
    final completed = await pump(tester);
    expect(completed, '004217');
    expect(find.text('0'), findsNWidgets(2));
    expect(find.text('7'), findsOneWidget);
  });

  testWidgets('erreur affichée sous le champ, thèmes clair et sombre', (tester) async {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      await pump(tester, theme: theme, error: "Code de l'événement incorrect.");
      expect(find.text("Code de l'événement incorrect."), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
