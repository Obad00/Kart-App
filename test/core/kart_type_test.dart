// Une seule échelle de texte : tailles, polices et graisses viennent du thème.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/core/theme/kart_type.dart';

/// Dessins à part : carte KART, logo, aperçus de la carte publique, grandes
/// initiales posées à la place d'une photo. Le reste passe par KartType.
final _drawings = RegExp(
    r'kart_card_faces|company_qr_card|basic_qr_card|public_card_next_view|public_card_thumbnail|public_card_styles|profile_setup_page|splash_screen|core/theme|sparse_profile_view');

void main() {
  test('clair et sombre partagent la même échelle', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      final text = theme.textTheme;
      expect(text.headlineLarge!.fontSize, 20);
      expect(text.titleLarge!.fontSize, 16);
      expect(text.titleMedium!.fontSize, 14);
      expect(text.bodyLarge!.fontSize, 13);
      for (final style in [text.headlineLarge!, text.titleLarge!, text.titleMedium!]) {
        expect(style.fontFamily, KartType.titles);
        expect(style.fontWeight, FontWeight.w600);
      }
      for (final style in [text.bodyLarge!, text.bodyMedium!, text.bodySmall!, text.labelLarge!, text.labelMedium!, text.labelSmall!]) {
        expect(style.fontFamily, KartType.text);
        expect(style.fontSize, greaterThanOrEqualTo(11));
      }
    }
  });

  test('aucune taille ni police écrite à la main', () {
    final found = <String>[];
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart') || _drawings.hasMatch(file.path)) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final size = RegExp(r'fontSize:[^,)]*\b\d').firstMatch(lines[i]);
        final logo = lines.sublist(i < 4 ? 0 : i - 4, i).any((l) => l.contains("'KART'"));
        if (size != null && !logo) found.add('${file.path}:${i + 1}');
        if (lines[i].contains("fontFamily: 'Archivo'")) found.add('${file.path}:${i + 1}');
      }
    }
    expect(found, isEmpty);
  });
}
