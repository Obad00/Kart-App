import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../core/theme/kart_type.dart';
import '../../../shared/widgets/fit_words_text.dart';

/// Étiquette épinglée du groupe d'un contact. Un appui ouvre le choix du
/// groupe. [group] null : pas encore rangé, étiquette neutre.
class GroupPin extends StatelessWidget {
  /// SEULE exception à la règle « pas de jaune ni de doré » de l'app, validée
  /// le 30 décembre 2026 : le jaune veut dire « déjà rangé dans un groupe ».
  /// Même couleur en clair et en sombre, texte toujours [KartTokens.night]
  /// (7:1). Ne pas la réutiliser ailleurs.
  static const Color yellow = Color(0xFFF59E0B);

  static const emptyLabel = 'Groupe';

  /// Texte complet, pour les lecteurs d'écran.
  static const emptyHint = 'Ajouter à un groupe';

  /// Zone à toucher. L'étiquette dessinée est plus basse, centrée dedans.
  static const double touchHeight = 44;

  static const double _verticalPadding = 5;
  static const double _horizontalPadding = 7;
  static const double _iconSize = 14;
  static const double _gap = 4;
  static const double _fontSize = KartType.secondary;
  static const double _lineHeight = 1.3;

  /// Marge invisible au-dessus de l'étiquette : elle est centrée dans 44 px sur
  /// une ligne, et sa première ligne garde sa place sur plusieurs.
  static double insetOf(BuildContext context) => _insetFor(MediaQuery.textScalerOf(context).scale(_fontSize));

  static double _insetFor(double renderedSize) =>
      math.max(0, (touchHeight - 2 * _verticalPadding - math.max(_iconSize, renderedSize * _lineHeight)) / 2);

  final String? group;
  final VoidCallback onTap;

  const GroupPin({super.key, required this.group, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final name = group;
    return Semantics(
      button: true,
      label: name == null ? emptyHint : 'Groupe : $name. Changer de groupe',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final style = _style(context, constraints.maxWidth);
            final inset = _insetFor(MediaQuery.textScalerOf(context).scale(style.fontSize!));
            return Padding(
              padding: EdgeInsets.only(top: inset),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: touchHeight - inset, minWidth: touchHeight),
                child: Align(
                  alignment: Alignment.topRight,
                  widthFactor: 1,
                  heightFactor: 1,
                  child: _label(context, style),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Avec un texte agrandi, la taille redescend juste assez pour ne pas casser
  /// un mot, jamais sous 11 px à l'écran.
  TextStyle _style(BuildContext context, double maxWidth) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = TextStyle(
      fontFamily: KartType.text,
      fontSize: _fontSize,
      height: _lineHeight,
      fontWeight: KartType.bold,
      color: group == null ? KartTokens.of(context).textSecondary : KartTokens.night,
    );
    return style.copyWith(
      fontSize: FitWordsText.fittingSize(
        group ?? emptyLabel,
        DefaultTextStyle.of(context).style.merge(style),
        maxWidth - 2 * _horizontalPadding - _iconSize - _gap,
        minFontSize: _fontSize * KartType.smallest / scaler.scale(_fontSize),
        textScaler: scaler,
      ),
    );
  }

  Widget _label(BuildContext context, TextStyle style) {
    final tokens = KartTokens.of(context);
    final name = group;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: _horizontalPadding, vertical: _verticalPadding),
      decoration: BoxDecoration(
        color: name == null ? tokens.sheetBackground : yellow,
        borderRadius: BorderRadius.circular(10),
      ),
      foregroundDecoration: name == null
          ? BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: tokens.softBorder))
          : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: math.max(_iconSize, MediaQuery.textScalerOf(context).scale(style.fontSize!) * _lineHeight),
            child: Icon(name == null ? Icons.push_pin_outlined : Icons.push_pin_rounded, size: _iconSize, color: style.color),
          ),
          const SizedBox(width: _gap),
          // En entier : un nom long passe à la ligne.
          Flexible(child: Text(name ?? emptyLabel, textWidthBasis: TextWidthBasis.longestLine, style: style)),
        ],
      ),
    );
  }
}
