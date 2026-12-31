import 'package:flutter/material.dart';
import '../../core/theme/kart_tokens.dart';
import '../../core/theme/kart_type.dart';

/// Barre de recherche standard de l'app — utilisée telle quelle par
/// Contacts et Explorer pour garantir un rendu identique (même style, même
/// comportement) plutôt que deux implémentations qui finissent par diverger.
class AppSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final Color accentColor;

  /// Fond du champ sur une feuille blanche. Null : fond habituel.
  final Color? fillColor;

  const AppSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    this.hintText = 'Rechercher...',
    this.accentColor = const Color(0xFF3B82F6),
    this.fillColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // En sombre, un cran plus clair que la page : le champ reste visible.
    final fill = fillColor ?? (isDark ? KartTokens.of(context).softFill : colors.surface);

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        return Container(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TextField(
            controller: controller,
            style: TextStyle(color: colors.onSurface, fontSize: KartType.body),
            textInputAction: TextInputAction.search,
            // Toucher ailleurs ferme le clavier (la croix, elle, le garde).
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(
                color: colors.onSurface.withValues(alpha: 0.65),
                fontSize: KartType.body,
              ),
              prefixIcon: Icon(
                Icons.search_rounded,
                color: accentColor,
                size: 22,
              ),
              suffixIcon: value.text.isNotEmpty
                  ? IconButton(
                      tooltip: 'Effacer la recherche',
                      icon: Icon(
                        Icons.close_rounded,
                        color: colors.onSurface.withValues(alpha: 0.5),
                        size: 20,
                      ),
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                      },
                    )
                  : null,
              filled: true,
              fillColor: fill,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            ),
            onChanged: onChanged,
          ),
        );
      },
    );
  }
}
