import 'package:flutter/material.dart';

/// Échelle de texte unique de l'app. Aucune taille ni police écrite à la main
/// ailleurs, sauf la carte KART, le logo et le badge, qui ont leur dessin.
///
/// Syne pour les titres et les noms, en semi-gras au maximum. Archivo pour
/// tout le reste : texte, dates, numéros, emails, champs, boutons, filtres.
class KartType {
  KartType._();

  static const String titles = 'Syne';
  static const String text = 'Archivo';

  /// Grand titre d'onglet ou d'écran.
  static const double tabTitle = 20;

  /// Titre de barre.
  static const double barTitle = 16;

  /// Titre de section ou de feuille.
  static const double sectionTitle = 16;

  /// Titre de section à l'intérieur d'un profil.
  static const double profileSection = 14;

  /// Titre de carte, nom d'une personne.
  static const double cardTitle = 14;
  static const double body = 13;
  static const double secondary = 12;
  static const double label = 11;

  /// Minimum absolu : compteurs, étiquettes en capitales.
  static const double smallest = 11;

  static const FontWeight bold = FontWeight.w600;

  /// Rôles Material : ce que les composants utilisent sans style explicite
  /// (barre, liste, champ, bouton, fenêtre).
  static TextTheme theme(TextTheme base, {required Color primary, required Color secondaryColor}) {
    TextStyle title(double size) =>
        TextStyle(fontFamily: titles, fontSize: size, fontWeight: bold, color: primary);
    TextStyle plain(double size, {Color? color, FontWeight weight = FontWeight.w400}) =>
        TextStyle(fontFamily: text, fontSize: size, fontWeight: weight, color: color ?? primary);
    return base.apply(fontFamily: text, bodyColor: primary, displayColor: primary).copyWith(
          displayLarge: title(tabTitle),
          displayMedium: title(tabTitle),
          displaySmall: title(tabTitle),
          headlineLarge: title(tabTitle),
          headlineMedium: title(tabTitle),
          headlineSmall: title(sectionTitle),
          titleLarge: title(barTitle),
          titleMedium: title(cardTitle),
          titleSmall: title(cardTitle),
          bodyLarge: plain(body),
          bodyMedium: plain(body, color: secondaryColor),
          bodySmall: plain(secondary, color: secondaryColor),
          labelLarge: plain(body, weight: bold),
          labelMedium: plain(label, color: secondaryColor, weight: FontWeight.w500),
          labelSmall: plain(smallest, color: secondaryColor, weight: FontWeight.w500),
        );
  }
}
