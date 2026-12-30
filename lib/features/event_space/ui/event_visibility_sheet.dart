import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../../../shared/widgets/glass_sheet.dart';
import '../services/event_space_service.dart';
import '../../../core/theme/kart_type.dart';

/// « Activez votre visibilité pour le networking » : proposé après le code,
/// puis rappelé une seule fois le jour J. Rien n'est activé sans un appui
/// sur « Activer ma visibilité ». Renvoie true si elle a été activée.
Future<bool> showVisibilitySheet(BuildContext context, {required int eventId, bool reminder = false}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => GlassSheet(child: _VisibilitySheet(eventId: eventId, reminder: reminder)),
  );
  return result == true;
}

class _VisibilitySheet extends StatefulWidget {
  final int eventId;
  final bool reminder;

  const _VisibilitySheet({required this.eventId, required this.reminder});

  @override
  State<_VisibilitySheet> createState() => _VisibilitySheetState();
}

class _VisibilitySheetState extends State<_VisibilitySheet> {
  bool _busy = false;

  Future<void> _activate() async {
    setState(() => _busy = true);
    try {
      await EventSpaceService().setVisibility(widget.eventId, true);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      FeedbackOverlay.showError(context, title: 'Réglage non enregistré', subtitle: getErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(Icons.diversity_3_rounded, size: 40, color: tokens.activeBlue),
            const SizedBox(height: 12),
            Text(
              widget.reminder ? "C'est le jour J !" : 'Vous êtes inscrit·e',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: KartType.body, fontWeight: FontWeight.w600, color: tokens.textSecondary),
            ),
            const SizedBox(height: 4),
            Text(
              'Activez votre visibilité pour le networking',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.sectionTitle, fontWeight: FontWeight.w600, color: tokens.textPrimary),
            ),
            const SizedBox(height: 12),
            Text(
              "Les participants qui l'ont activée se voient entre eux : nom, photo, poste, entreprise et les coordonnées "
              "affichées sur votre carte publique. Vous pourrez la désactiver à tout moment dans l'espace de l'événement. "
              "L'organisateur voit tous les inscrits.",
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _activate,
              child: Text(_busy ? 'Activation…' : 'Activer ma visibilité'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(false),
              child: const Text('Plus tard'),
            ),
          ],
        ),
      ),
    );
  }
}
