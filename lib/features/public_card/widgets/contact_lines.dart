import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../core/theme/kart_type.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../../../shared/widgets/social_row.dart';
import '../../company_community/utils/phone_display.dart';

/// Une coordonnée : [value] est la donnée enregistrée (ouverte et copiée telle
/// quelle), [shown] ce qui est affiché.
class ContactLine {
  final IconData icon;
  final String label;
  final String value;
  final String shown;

  /// Message après la copie ; null : pas de bouton copier.
  final String? copiedTitle;
  final VoidCallback? onTap;

  const ContactLine({required this.icon, required this.label, required this.value, String? shown, this.copiedTitle, this.onTap}) : shown = shown ?? value;

  ContactLine.email(String email, {required VoidCallback onTap})
      : this(icon: Icons.email_outlined, label: 'Email', value: email, copiedTitle: 'Email copié', onTap: onTap);

  ContactLine.phone(String phone, {required VoidCallback onTap})
      : this(
          icon: Icons.phone_outlined,
          label: 'Téléphone',
          value: phone,
          shown: formatPhoneForDisplay(phone, addCountryCode: false),
          copiedTitle: 'Numéro copié',
          onTap: onTap,
        );

  const ContactLine.place(String city) : this(icon: Icons.location_on_outlined, label: 'Localisation', value: city);
}

/// Coordonnées d'une personne, une par ligne, séparées par un trait fin.
class ContactLines extends StatelessWidget {
  final List<ContactLine> lines;

  const ContactLines({super.key, required this.lines});

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    return Column(
      children: [
        for (final (i, line) in lines.indexed) ...[
          if (i > 0) Divider(height: 1, thickness: 1, indent: SocialRow.size + 12, color: tokens.softBorder),
          _line(context, tokens, line),
        ],
      ],
    );
  }

  Widget _line(BuildContext context, KartTokens tokens, ContactLine line) => Row(
        children: [
          Expanded(
            child: MergeSemantics(
              child: Semantics(
                button: line.onTap != null,
                child: InkWell(
                  onTap: line.onTap,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Container(
                          width: SocialRow.size,
                          height: SocialRow.size,
                          decoration: SocialRow.circle(context),
                          child: Icon(line.icon, size: 20, color: tokens.textPrimary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(line.label, style: TextStyle(fontSize: KartType.label, color: tokens.textSecondary)),
                              const SizedBox(height: 2),
                              Text(
                                line.shown,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: KartType.body, fontWeight: FontWeight.w500, color: tokens.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (line.copiedTitle != null)
            IconButton(
              tooltip: 'Copier',
              constraints: const BoxConstraints.tightFor(width: 44, height: 44),
              icon: Icon(Icons.copy_rounded, size: 18, color: tokens.textSecondary),
              onPressed: () async {
                HapticFeedback.selectionClick();
                await Clipboard.setData(ClipboardData(text: line.value));
                if (context.mounted) FeedbackOverlay.showSuccess(context, title: line.copiedTitle!, subtitle: line.shown);
              },
            ),
        ],
      );
}
