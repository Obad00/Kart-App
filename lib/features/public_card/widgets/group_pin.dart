import 'package:flutter/material.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../core/theme/kart_type.dart';

/// Étiquette épinglée du groupe d'un contact. Un appui ouvre le choix du
/// groupe. [group] null : pas encore rangé, étiquette neutre.
class GroupPin extends StatelessWidget {
  /// SEULE exception à la règle « pas de jaune ni de doré » de l'app, validée
  /// le 30 décembre 2026 : le jaune veut dire « déjà rangé dans un groupe ».
  /// Même couleur en clair et en sombre, texte toujours [KartTokens.night]
  /// (7:1). Ne pas la réutiliser ailleurs.
  static const Color yellow = Color(0xFFF59E0B);

  static const emptyLabel = 'Ajouter à un groupe';

  /// Zone à toucher. L'étiquette dessinée est plus basse, centrée dedans.
  static const double touchHeight = 44;
  static const double maxWidth = 220;

  final String? group;
  final VoidCallback onTap;

  const GroupPin({super.key, required this.group, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    final name = group;
    final foreground = name == null ? tokens.textSecondary : KartTokens.night;
    return Semantics(
      button: true,
      label: name == null ? emptyLabel : 'Groupe : $name. Changer de groupe',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: touchHeight, minWidth: touchHeight, maxWidth: maxWidth),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Container(
              padding: const EdgeInsets.fromLTRB(9, 6, 12, 6),
              decoration: BoxDecoration(
                color: name == null ? tokens.sheetBackground : yellow,
                borderRadius: BorderRadius.circular(10),
                border: name == null ? Border.all(color: tokens.softBorder) : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(name == null ? Icons.push_pin_outlined : Icons.push_pin_rounded, size: 16, color: foreground),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      name ?? emptyLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: KartType.text, fontSize: KartType.secondary, height: 1.3, fontWeight: KartType.bold, color: foreground),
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
