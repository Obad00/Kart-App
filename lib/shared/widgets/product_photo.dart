import 'package:flutter/material.dart';

/// Photo d'un produit du catalogue, sur fond gris. Absente ou qui ne se
/// charge pas : une icône bien visible dans les deux thèmes (mêmes gris que
/// la page catalogue du site), jamais un cadre vide.
class ProductPhoto extends StatelessWidget {
  const ProductPhoto({super.key, required this.url, this.iconSize = 28});

  final String? url;
  final double iconSize;

  static Color background(Brightness brightness) =>
      brightness == Brightness.dark ? const Color(0xFF232326) : const Color(0xFFE9E7E2);

  static Color iconColor(Brightness brightness) =>
      brightness == Brightness.dark ? const Color(0xFFA8A59E) : const Color(0xFF66625A);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final placeholder = Center(
      child: Icon(
        Icons.inventory_2_outlined,
        size: iconSize,
        color: iconColor(brightness),
      ),
    );

    return ColoredBox(
      color: background(brightness),
      child: SizedBox.expand(
        child: url == null || url!.isEmpty
            ? placeholder
            : Image.network(
                url!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => placeholder,
              ),
      ),
    );
  }
}
