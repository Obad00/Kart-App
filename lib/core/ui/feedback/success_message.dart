import 'package:flutter/material.dart';

import '../../../shared/widgets/glass_sheet.dart';
import '../../theme/kart_type.dart';

/// Carte de contenu des toasts (FeedbackOverlay) — verre dépoli comme
/// partout ailleurs dans l'app (GlassAppBar, pilule de nav, GlassSheet),
/// plutôt qu'une carte blanche pleine qui détonnait sur fond sombre et ne
/// s'harmonisait avec aucun autre popup/notification de l'app (remonté
/// côté produit : "je veux que toutes les notifs de succès soient
/// homogènes... utilise l'effet de glassmorphisme comme le HomeShell").
class SuccessMessage extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;

  const SuccessMessage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    // Le toast est inséré directement dans l'Overlay, hors de tout Scaffold :
    // sans ce Material, ses textes héritaient du style de secours de Flutter
    // (double soulignement jaune, police par défaut au lieu d'Archivo).
    return Material(
      type: MaterialType.transparency,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: GlassSheet(
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  color: iconColor,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontFamily: KartType.titles,
                          color: colors.onSurface,
                          fontSize: KartType.cardTitle,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: colors.onSurface.withValues(alpha: 0.6),
                          fontSize: KartType.secondary,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
