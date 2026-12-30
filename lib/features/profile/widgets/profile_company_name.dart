import 'package:flutter/material.dart';
import '../../../core/theme/kart_type.dart';

/// Nom de l'entreprise sous le poste, dans l'en-tête du profil. Sur 2
/// lignes : sur une seule, un nom long (« Entreprise Exemple Santé Conseil
/// (EEX) ») était coupé.
class ProfileCompanyName extends StatelessWidget {
  final String name;

  const ProfileCompanyName(this.name, {super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Text(
      name,
      style: TextStyle(
        fontSize: KartType.secondary,
        fontWeight: FontWeight.w500,
        color: colors.onSurface.withValues(alpha: 0.65),
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}
