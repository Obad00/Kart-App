import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/kart_type.dart';

/// Puce de filtre/onglet cliquable (Explorer, Mes demandes, Contacts...).
///
/// Remonté côté produit : chaque page réimplémentait sa propre version
/// (parfois un `ChoiceChip` Material, parfois un `Material`+`InkWell` fait
/// main), avec des divergences visuelles subtiles mais visibles — surtout
/// en mode clair — dues aux effets par défaut de `ChoiceChip` (tinte de
/// surface et légère élévation propres à Material 3) qu'un `Material` brut
/// avec `elevation: 0` n'a pas. Un seul widget partagé élimine ce risque de
/// divergence pour de bon, plutôt que de rattraper les mêmes couleurs/
/// contours à la main à chaque nouvelle page.
class FilterPillChip extends StatelessWidget {
  const FilterPillChip({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;

  static const _themeBlue = Color(0xFF3B82F6);
  /// Un cran plus foncé que le bleu des boutons : 4,5:1 avec le blanc.
  static const _activeBlue = Color(0xFF2563EB);
  static const _verticalPadding = 10.0;

  /// Marge transparente au-dessus et au-dessous : 44 à toucher, 36 à voir.
  static const _touchMargin = 4.0;
  static const _labelStyle =
      TextStyle(fontSize: KartType.secondary, fontWeight: FontWeight.w600);

  /// Hauteur réelle d'une puce à la taille de police du système, pour les
  /// rangées de hauteur fixe (en-tête épinglé d'Explorer, filtres de
  /// Contacts). Une hauteur figée à 36 coupait le texte sur Android dès
  /// que la police du téléphone était agrandie. Vaut 44 à l'échelle 1.0.
  static double heightOf(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
          text: 'Ag',
          style: DefaultTextStyle.of(context).style.merge(_labelStyle)),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final height = (painter.height + 2 * _verticalPadding).ceilToDouble();
    painter.dispose();
    return (height < 36 ? 36 : height) + 2 * _touchMargin;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    void select() {
      HapticFeedback.selectionClick();
      onTap();
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: select,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: _touchMargin),
        child: Material(
          color: active ? _activeBlue : colors.onSurface.withValues(alpha: 0.06),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: _themeBlue.withValues(alpha: 0.3)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: select,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: 14, vertical: _verticalPadding),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(
                      icon,
                      size: 16,
                      color: active
                          ? Colors.white
                          : colors.onSurface.withValues(alpha: 0.6),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    maxLines: 1,
                    style: _labelStyle.copyWith(
                      color: active
                          ? Colors.white
                          : colors.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
