import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../core/theme/kart_tokens.dart';

/// Affiche d'événement, quel que soit son format (A4 portrait, carré,
/// paysage) : l'image entière au premier plan, jamais recadrée, sur un fond
/// bleu nuit uni qui remplit le cadre.
class PosterImage extends StatelessWidget {
  final String imageUrl;
  final double aspectRatio;

  /// Tap : ouvrir l'affiche en plein écran (zoom). Null : affiche fixe.
  final VoidCallback? onTap;

  const PosterImage({super.key, required this.imageUrl, this.aspectRatio = 4 / 3, this.onTap});

  @override
  Widget build(BuildContext context) {
    final poster = _poster();
    if (onTap == null) return poster;
    return Semantics(
      button: true,
      label: "Voir l'affiche en plein écran",
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          children: [
            poster,
            Positioned(
              right: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), shape: BoxShape.circle),
                child: const Icon(Icons.zoom_out_map_rounded, color: Colors.white, size: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _poster() {
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: KartTokens.night),
            // CachedNetworkImage : l'affiche n'est pas retéléchargée à
            // chaque ouverture ; un loader comble le premier chargement.
            CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.contain,
              placeholder: (_, __) => Container(
                color: Colors.white.withValues(alpha: 0.08),
                alignment: Alignment.center,
                child: const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white54),
                  ),
                ),
              ),
              // Une affiche qui ne charge pas ne doit pas casser la fiche.
              errorWidget: (_, __, ___) => const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
