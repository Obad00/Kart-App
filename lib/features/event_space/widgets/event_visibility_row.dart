import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../core/theme/kart_type.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../services/event_space_service.dart';

/// « Ma visibilité » : une ligne et son interrupteur.
class EventVisibilityRow extends StatefulWidget {
  final EventSpaceService service;
  final int eventId;
  final bool visible;
  final Future<void> Function() onChanged;

  const EventVisibilityRow({super.key, required this.service, required this.eventId, required this.visible, required this.onChanged});

  @override
  State<EventVisibilityRow> createState() => _EventVisibilityRowState();
}

class _EventVisibilityRowState extends State<EventVisibilityRow> {
  bool _busy = false;

  // Enregistrement puis rechargement, séparés : un rechargement qui échoue
  // n'est pas annoncé comme un échec d'enregistrement.
  Future<void> _toggle(bool value) async {
    setState(() => _busy = true);
    try {
      await widget.service.setVisibility(widget.eventId, value);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        FeedbackOverlay.showError(context, title: 'Réglage non enregistré', subtitle: saveErrorMessage(e));
      }
      return;
    }
    try {
      await widget.onChanged();
    } catch (_) {
      // Rechargé au prochain affichage ; le réglage est enregistré.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    return MergeSemantics(
      child: InkWell(
        onTap: _busy ? null : () => _toggle(!widget.visible),
        excludeFromSemantics: true,
        child: Row(
          children: [
            Icon(widget.visible ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20, color: tokens.textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Ma visibilité', style: TextStyle(fontSize: KartType.body, fontWeight: KartType.bold, color: tokens.textPrimary)),
                  Text(widget.visible ? 'Les participants visibles vous voient' : 'Les autres participants ne vous voient pas',
                      style: TextStyle(fontSize: KartType.label, height: 1.3, color: tokens.textSecondary)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch.adaptive(value: widget.visible, onChanged: _busy ? null : _toggle),
          ],
        ),
      ),
    );
  }
}
