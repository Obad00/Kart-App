import 'package:flutter/material.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../shared/widgets/glass_sheet.dart';
import '../../../shared/widgets/text_scale_clamp.dart';

/// Profil d'une autre personne qui n'a ni bio, ni parcours, ni compétences,
/// ni réseaux : une seule carte centrée, sans partie vide.
///
/// La zone du bouton et la phrase dessous gardent la même hauteur quel que
/// soit l'état de la relation : répondre à une demande ne déplace rien.
class CompactProfileCard extends StatelessWidget {
  static const avatarSize = 112.0;

  final Widget avatar;
  final String name;
  final String jobTitle;
  final String company;

  /// Ville et nombre de connexions, déjà filtrés (vide : ligne absente).
  final List<String> facts;
  final Widget? action;

  /// Phrase sous le bouton ; null garde sa place vide.
  final String? hint;

  /// Déjà un contact : coordonnées et actions, à la place de la phrase.
  final List<Widget>? details;

  const CompactProfileCard({
    super.key,
    required this.avatar,
    required this.name,
    this.jobTitle = '',
    this.company = '',
    this.facts = const [],
    this.action,
    this.hint,
    this.details,
  });

  static double actionHeight(BuildContext context) => TextScaleClamp.grow(context, 50);

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    Widget line(String text, double size, FontWeight weight, Color color) => Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: size, height: 1.3, fontWeight: weight, color: color, fontFeatures: const [FontFeature.liningFigures()]),
        );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: GlassSheet(
        borderRadius: BorderRadius.circular(28),
        borderColor: tokens.activeBlue.withValues(alpha: 0.18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: avatar),
                const SizedBox(height: 18),
                line(name, 20, FontWeight.w700, tokens.textPrimary),
                if (jobTitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  line(jobTitle, 15, FontWeight.w600, tokens.textPrimary),
                ],
                if (company.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  line(company, 14, FontWeight.w500, tokens.textSecondary),
                ],
                if (facts.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  line(facts.join('  ·  '), 13, FontWeight.w500, tokens.textSecondary),
                ],
                if (action != null) ...[
                  const SizedBox(height: 24),
                  SizedBox(height: actionHeight(context), child: action),
                  const SizedBox(height: 12),
                  if (details != null)
                    ...details!
                  else
                    Visibility(
                      visible: hint != null,
                      maintainSize: true,
                      maintainAnimation: true,
                      maintainState: true,
                      child: line(hint ?? connectHint, 13, FontWeight.w500, tokens.textSecondary),
                    ),
                ] else
                  ...?details,
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const connectHint = 'Connectez-vous pour échanger vos coordonnées.';
}

/// Fond de la page : deux halos bleus très légers derrière le verre.
class CompactProfileBackground extends StatelessWidget {
  const CompactProfileBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final blue = KartTokens.of(context).activeBlue;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    BoxDecoration halo(Alignment center, double alpha) => BoxDecoration(
          gradient: RadialGradient(
            center: center,
            radius: 0.95,
            colors: [blue.withValues(alpha: alpha), blue.withValues(alpha: 0)],
          ),
        );
    return DecoratedBox(
      decoration: halo(const Alignment(-0.9, -0.55), isDark ? 0.26 : 0.20),
      child: DecoratedBox(
        decoration: halo(const Alignment(0.95, 0.6), isDark ? 0.18 : 0.14),
        child: const SizedBox.expand(),
      ),
    );
  }
}
