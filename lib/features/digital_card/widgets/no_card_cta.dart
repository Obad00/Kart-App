import 'package:flutter/material.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../core/theme/kart_type.dart';

class NoCardCta extends StatelessWidget {
  final VoidCallback onCreate;

  const NoCardCta({super.key, required this.onCreate});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: KartTokens.fillBlue,
          ),
          child: const Icon(Icons.qr_code_2, size: 40, color: Colors.white),
        ),
        const SizedBox(height: 24),
        Text(
          'Aucune carte créée',
          style: TextStyle(
            fontFamily: KartType.titles,
            fontSize: KartType.sectionTitle,
            fontWeight: FontWeight.w600,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Créez votre carte de visite digitale pour commencer à la partager.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: KartType.secondary,
            color: colors.onSurface.withValues(alpha: 0.65),
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: onCreate,
          icon: const Icon(Icons.add_rounded, color: Colors.white),
          label: const Text('Créer ma carte'),
          style: ElevatedButton.styleFrom(
            backgroundColor: KartTokens.fillBlue,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            // fontFamily explicite : sans lui, ce textStyle remplace le
            // DefaultTextStyle ambiant du thème (Syne) par la police système
            // par défaut — cf. même correctif sur ProfilePage.
            textStyle: const TextStyle(
              fontFamily: KartType.text,
              fontSize: KartType.body,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
