import 'package:flutter/material.dart';

import '../../shared/widgets/text_scale_clamp.dart';
import 'kart_tokens.dart';
import 'kart_type.dart';

/// Forme unique des boutons d'action, pleins ou avec contour. Référence :
/// « Se connecter » et « Voir la carte ».
///
/// Les boutons Material la reçoivent du thème : ne rien écrire sur le bouton.
/// Un bouton dessiné à la main reprend [radius], [shape] et [heightOf].
/// Restent ronds : boutons d'icône, réseaux sociaux, interrupteurs, pastilles.
class KartButtons {
  KartButtons._();

  static const double radius = 14;
  static const BorderRadius borderRadius = BorderRadius.all(Radius.circular(radius));
  static const RoundedRectangleBorder shape = RoundedRectangleBorder(borderRadius: borderRadius);

  /// Bouton principal ou secondaire.
  static const double height = 48;

  /// Bouton dans une carte ou une ligne de liste.
  static const double compactHeight = 40;

  static const TextStyle label = TextStyle(
    fontFamily: KartType.text,
    fontSize: KartType.body,
    fontWeight: KartType.bold,
  );

  /// [height], qui grandit avec la taille de texte du système.
  static double heightOf(BuildContext context) => TextScaleClamp.grow(context, height);

  /// Contour d'un bouton secondaire.
  static BorderSide outline(KartTokens tokens) =>
      BorderSide(color: tokens.textPrimary.withValues(alpha: 0.2));

  static const EdgeInsets _padding = EdgeInsets.symmetric(horizontal: 16, vertical: 8);

  static ButtonStyle filled() => ElevatedButton.styleFrom(
        backgroundColor: KartTokens.fillBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(64, height),
        padding: _padding,
        shape: shape,
        textStyle: label,
      );

  static ButtonStyle outlined(KartTokens tokens) => OutlinedButton.styleFrom(
        foregroundColor: tokens.textPrimary,
        minimumSize: const Size(64, height),
        padding: _padding,
        shape: shape,
        side: outline(tokens),
        textStyle: label,
      );

  /// [foreground] : null garde la couleur principale du thème.
  static ButtonStyle text({Color? foreground}) =>
      TextButton.styleFrom(foregroundColor: foreground, shape: shape);
}
