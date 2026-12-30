import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/features/public_card_settings/public_card_styles.dart';
import 'package:kart_app/shared/widgets/product_photo.dart';

void main() {
  for (final theme in [AppTheme.light(), AppTheme.dark()]) {
    for (final url in [null, '', 'https://exemple.test/cassee.webp']) {
      testWidgets('icône visible, ${theme.brightness.name}, photo : $url', (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: Center(child: SizedBox(width: 56, height: 56, child: ProductPhoto(url: url))),
        ));
        await tester.pumpAndSettle();

        final icon = tester.widget<Icon>(find.byIcon(Icons.inventory_2_outlined));
        expect(
          PublicCardStyles.contrast(icon.color!, ProductPhoto.background(theme.brightness)),
          greaterThanOrEqualTo(4.5),
        );
      });
    }
  }
}
