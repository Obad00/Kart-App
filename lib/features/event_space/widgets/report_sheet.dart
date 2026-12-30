import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../../../shared/widgets/glass_dialog.dart';
import '../../../shared/widgets/glass_menu.dart';
import '../../../shared/widgets/glass_sheet.dart';
import '../../../shared/widgets/legal_consent_checkbox.dart' show kSupportEmail;
import '../services/event_space_service.dart';
import '../../../core/theme/kart_type.dart';

/// Signaler un événement ou une personne : motif dans une liste,
/// commentaire facultatif. L'auteur n'est jamais révélé à la cible.
Future<void> showReportSheet(
  BuildContext context, {
  required String targetType, // event | user
  required int targetId,
  required String targetName,
}) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => GlassSheet(
      child: _ReportForm(targetType: targetType, targetId: targetId, targetName: targetName, hostContext: context),
    ),
  );
}

/// Ce que le blocage fait vraiment (UserBlock côté serveur) : il ne masque ni
/// les contacts déjà enregistrés, ni les communautés, ni un lien de carte.
const blockEffect = "Vous ne vous verrez plus dans Explorer ni dans les événements";

/// Entrées communes du menu « … » d'une personne.
List<GlassMenuItem<String>> safetyMenuItems() => const [
      GlassMenuItem(value: 'report', icon: Icons.flag_outlined, title: 'Signaler', subtitle: reportHint),
      GlassMenuItem(value: 'block', icon: Icons.block_rounded, title: 'Bloquer', subtitle: blockEffect, destructive: true, dividerBefore: true),
    ];

const reportHint = "Prévenir l'équipe KART";

/// Bloquer une personne : confirmation, puis elle disparaît des listes,
/// dans les deux sens, sans être prévenue.
Future<bool> confirmAndBlock(BuildContext context, {required int userId, required String name}) async {
  final ok = await GlassDialog.confirm(
    context,
    title: 'Bloquer $name ?',
    message: "$blockEffect. "
        "Les demandes en attente entre vous sont annulées. Elle n'est pas prévenue. Vous pourrez la débloquer depuis votre profil.",
    confirmLabel: 'Bloquer',
  );
  if (!ok || !context.mounted) return false;
  try {
    await SafetyService().block(userId);
    if (context.mounted) {
      FeedbackOverlay.showSuccess(context, title: 'Personne bloquée', subtitle: '$blockEffect.');
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      FeedbackOverlay.showError(context, title: 'Blocage impossible', subtitle: getErrorMessage(e));
    }
    return false;
  }
}

class _ReportForm extends StatefulWidget {
  final String targetType;
  final int targetId;
  final String targetName;
  final BuildContext hostContext;

  const _ReportForm({required this.targetType, required this.targetId, required this.targetName, required this.hostContext});

  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  final _service = SafetyService();
  final _comment = TextEditingController();
  List<({String key, String label})> _reasons = const [];
  String? _reason;
  String? _error;
  bool _loading = true;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _service.reasons().then((value) {
      if (mounted) setState(() { _reasons = value; _loading = false; });
    }).catchError((Object e) {
      if (mounted) setState(() { _error = getErrorMessage(e); _loading = false; });
    });
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_reason == null) {
      setState(() => _error = 'Choisissez un motif.');
      return;
    }
    setState(() { _sending = true; _error = null; });
    try {
      final message = await _service.report(targetType: widget.targetType, targetId: widget.targetId, reason: _reason!, comment: _comment.text);
      if (!mounted) return;
      Navigator.of(context).pop();
      if (widget.hostContext.mounted) {
        FeedbackOverlay.showSuccess(widget.hostContext, title: 'Signalement envoyé', subtitle: message);
      }
    } catch (e) {
      if (mounted) setState(() { _error = getErrorMessage(e); _sending = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.targetType == 'event' ? "Signaler l'événement" : 'Signaler ${widget.targetName}',
                style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.sectionTitle, fontWeight: FontWeight.w600, color: tokens.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                "L'équipe KART examine chaque signalement sous 24 heures. Votre nom n'est jamais communiqué à la personne ou à l'organisateur signalés. "
                'En cas d’urgence : $kSupportEmail.',
                style: TextStyle(fontSize: KartType.secondary, color: tokens.textSecondary),
              ),
              const SizedBox(height: 12),
              if (_loading) const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
              RadioGroup<String>(
                groupValue: _reason,
                onChanged: (v) => setState(() { _reason = v; _error = null; }),
                child: Column(
                  children: [
                    for (final r in _reasons)
                      RadioListTile<String>(
                        value: r.key,
                        contentPadding: EdgeInsets.zero,
                        title: Text(r.label, style: TextStyle(color: tokens.textPrimary)),
                      ),
                  ],
                ),
              ),
              TextField(
                controller: _comment,
                maxLength: 1000,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Commentaire (facultatif)'),
              ),
              if (_error != null) ...[
                Text(_error!, style: TextStyle(color: tokens.negative, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
              ],
              FilledButton(
                onPressed: _sending || _loading ? null : _send,
                child: Text(_sending ? 'Envoi…' : 'Envoyer le signalement'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
