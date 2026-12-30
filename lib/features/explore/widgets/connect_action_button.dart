import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../models/explore_user.dart';
import '../providers/connection_store.dart';
import '../../../shared/widgets/text_scale_clamp.dart';
import '../../../core/theme/kart_type.dart';
import '../../../core/theme/kart_tokens.dart';

const _themeBlue = Color(0xFF3B82F6);

/// Bouton de mise en relation : Se connecter, Annuler, Accepter ou Refuser.
/// L'état vient de [ConnectionStore], commun à tous les écrans : répondre
/// ici met à jour les listes, les demandes, les contacts et le compteur.
class ConnectActionButton extends StatelessWidget {
  final int userId;
  final String userName;

  /// Ce que l'écran a reçu du serveur, tant que l'état commun ne sait rien.
  final ConnectionStatus initialStatus;
  final int? initialRequestId;

  /// true : boutons ordinaires sur toute la place donnée par le parent, de
  /// même hauteur dans tous les états (profil, fiche d'un participant).
  /// false : petit bouton, pour une ligne de liste.
  final bool fullWidth;

  const ConnectActionButton({
    super.key,
    required this.userId,
    required this.userName,
    this.initialStatus = ConnectionStatus.none,
    this.initialRequestId,
    this.fullWidth = false,
  });

  ConnectionStore get _store => ConnectionStore.instance;

  void _send(BuildContext context) =>
      sendConnectionRequest(context, userId: userId, userName: userName);

  void _cancel(BuildContext context, int requestId) => cancelConnectionRequest(
      context,
      userId: userId,
      userName: userName,
      requestId: requestId);

  void _respond(BuildContext context, int requestId, bool accept) {
    HapticFeedback.lightImpact();
    respondToRequest(context,
        userId: userId,
        userName: userName,
        requestId: requestId,
        accept: accept);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _store,
        builder: (context, _) => _buildFor(
          context,
          _store.linkOf(userId,
              fallback: initialStatus, fallbackRequestId: initialRequestId),
          _store.isBusy(userId),
        ),
      );

  /// Bouton dessiné à 34, avec une zone à toucher de 48 autour.
  static double _compactHeight(BuildContext context) =>
      TextScaleClamp.grow(context, 34);

  Widget _buildFor(BuildContext context, ConnectionLink link, bool busy) {
    final requestId = link.requestId;
    if (fullWidth) {
      final wide = _fullWidthButton(context, link.status, requestId, busy);
      if (wide != null) return wide;
    }
    switch (link.status) {
      case ConnectionStatus.contact:
        // Déjà un contact : un état, rien à proposer. Le contact se gère
        // depuis l'onglet Contacts.
        return const _Badge(label: 'Contact', color: Colors.green);

      case ConnectionStatus.pendingSent:
        return OutlinedButton.icon(
          onPressed: (busy || requestId == null)
              ? null
              : () => _cancel(context, requestId),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.grey,
            minimumSize: Size(0, _compactHeight(context)),
            maximumSize: Size(double.infinity, _compactHeight(context)),
            tapTargetSize: MaterialTapTargetSize.padded,
            side: const BorderSide(color: Colors.grey),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          icon: busy
              ? const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.grey),
                )
              : const Icon(Icons.close_rounded, size: 14),
          // Rétrécit plutôt que d'être coupé (police agrandie, Android).
          label: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Envoyée',
                maxLines: 1, style: TextStyle(fontSize: KartType.secondary)),
          ),
        );

      case ConnectionStatus.pendingReceived:
        if (requestId == null) {
          return const _Badge(label: 'Vous a invité·e', color: _themeBlue);
        }
        if (fullWidth) {
          return RequestAnswerButtons(
            busy: busy,
            stretch: true,
            onAnswer: (accept) => _respond(context, requestId, accept),
          );
        }
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _CircleActionButton(
              icon: Icons.close_rounded,
              label: 'Refuser',
              color: Colors.red,
              busy: busy,
              onTap: () => _respond(context, requestId, false),
            ),
            const SizedBox(width: 8),
            _CircleActionButton(
              icon: Icons.check_rounded,
              label: 'Accepter',
              color: Colors.green,
              busy: busy,
              onTap: () => _respond(context, requestId, true),
            ),
          ],
        );

      case ConnectionStatus.none:
        return ElevatedButton(
          onPressed: busy ? null : () => _send(context),
          style: ElevatedButton.styleFrom(
            backgroundColor: KartTokens.fillBlue,
            foregroundColor: Colors.white,
            elevation: 0,
            minimumSize: Size(0, _compactHeight(context)),
            maximumSize: Size(double.infinity, _compactHeight(context)),
            tapTargetSize: MaterialTapTargetSize.padded,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
          ),
          child: busy
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              // Rétrécit plutôt que d'être coupé (police agrandie, Android).
              : const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Se connecter',
                    maxLines: 1,
                    style: TextStyle(
                        fontSize: KartType.secondary,
                        fontWeight: FontWeight.w600),
                  ),
                ),
        );
    }
  }

  /// Se connecter, En attente et Contact ; Refuser / Accepter suivent la
  /// version normale.
  Widget? _fullWidthButton(BuildContext context, ConnectionStatus status,
      int? requestId, bool busy) {
    final colors = Theme.of(context).colorScheme;
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    Widget content(String text, Color color, {IconData? icon}) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                SizedBox(
                    width: 16,
                    height: 16,
                    child:
                        CircularProgressIndicator(strokeWidth: 2, color: color))
              else ...[
                Text(text,
                    maxLines: 1,
                    style: const TextStyle(
                        fontSize: KartType.body,
                        fontWeight: FontWeight.w600)),
                if (icon != null) ...[
                  const SizedBox(width: 8),
                  Icon(icon, size: 16)
                ],
              ],
            ],
          ),
        );
    switch (status) {
      case ConnectionStatus.none:
        return SizedBox.expand(
          child: ElevatedButton(
            onPressed: busy ? null : () => _send(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: KartTokens.fillBlue,
              foregroundColor: Colors.white,
              disabledBackgroundColor: KartTokens.fillBlue,
              disabledForegroundColor: Colors.white,
              elevation: 0,
              shape: shape,
            ),
            child: content('Se connecter', Colors.white),
          ),
        );
      case ConnectionStatus.pendingSent:
        // Toucher annule la demande, comme « Envoyée » ailleurs.
        return SizedBox.expand(
          child: Tooltip(
            message: 'Annuler la demande',
            child: OutlinedButton(
              onPressed: (busy || requestId == null)
                  ? null
                  : () => _cancel(context, requestId),
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.onSurface.withValues(alpha: 0.75),
                side:
                    BorderSide(color: colors.onSurface.withValues(alpha: 0.2)),
                shape: shape,
              ),
              child: content('En attente', colors.onSurface,
                  icon: requestId == null ? null : Icons.close_rounded),
            ),
          ),
        );
      case ConnectionStatus.contact:
        return const Center(child: _Badge(label: 'Contact', color: Colors.green, icon: Icons.check_rounded));
      case ConnectionStatus.pendingReceived:
        return requestId == null ? const Center(child: _Badge(label: 'Vous a invité·e', color: _themeBlue)) : null;
    }
  }
}

void sendConnectionRequest(BuildContext context,
    {required int userId, required String userName}) {
  HapticFeedback.mediumImpact();
  runConnectionAction(
      context,
      () => ConnectionStore.instance.send(userId),
      (link) => switch (link.status) {
            ConnectionStatus.pendingReceived =>
              '$userName vous a déjà envoyé une demande',
            ConnectionStatus.contact => '$userName est dans vos contacts',
            _ => 'Demande envoyée à $userName',
          });
}

void cancelConnectionRequest(BuildContext context,
    {required int userId, required String userName, required int requestId}) {
  HapticFeedback.lightImpact();
  runConnectionAction(
      context,
      () => ConnectionStore.instance.cancel(userId, requestId),
      (_) => 'Demande à $userName annulée');
}

/// Réponse à une demande reçue. Un seul message, quel que soit l'écran.
Future<void> respondToRequest(
  BuildContext context, {
  required int userId,
  required String userName,
  required int requestId,
  required bool accept,
}) =>
    runConnectionAction(
      context,
      () => ConnectionStore.instance.respond(userId, requestId, accept: accept),
      // Refus : rien à annoncer. Sauf si la demande avait déjà une réponse.
      (link) => link.status == ConnectionStatus.contact
          ? '$userName ajouté·e à vos contacts'
          : null,
    );

/// Lance une action et affiche le résultat. Le message passe par l'écran du
/// dessus : le bouton a pu disparaître entre-temps (la ligne quitte la liste).
Future<void> runConnectionAction(
  BuildContext context,
  Future<ConnectionOutcome> Function() action,
  String? Function(ConnectionLink link) success,
) async {
  final overlay = Overlay.of(context, rootOverlay: true);
  final outcome = await action();
  if (outcome.ignored || !overlay.mounted) return;
  if (outcome.error != null) {
    FeedbackOverlay.showError(overlay.context,
        overlay: overlay,
        title: 'Action non enregistrée',
        subtitle: outcome.error!);
    return;
  }
  final message = success(outcome.link);
  if (message != null) {
    FeedbackOverlay.showSuccess(overlay.context,
        overlay: overlay, title: 'Succès', subtitle: message);
  }
}

/// Accepter / Refuser en toutes lettres (profil d'une demande reçue).
class RequestAnswerButtons extends StatelessWidget {
  final bool busy;
  final ValueChanged<bool> onAnswer;

  /// true : remplit la hauteur donnée par le parent.
  final bool stretch;

  const RequestAnswerButtons(
      {super.key,
      required this.busy,
      required this.onAnswer,
      this.stretch = false});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    const padding = EdgeInsets.symmetric(vertical: 14, horizontal: 8);
    Widget label(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text,
              maxLines: 1,
              style: const TextStyle(
                  fontSize: KartType.body, fontWeight: FontWeight.w600)),
        );
    return Row(
      crossAxisAlignment:
          stretch ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: busy ? null : () => onAnswer(false),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.onSurface,
              side: BorderSide(color: colors.onSurface.withValues(alpha: 0.2)),
              padding: padding,
              shape: shape,
            ),
            child: label('Refuser'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton(
            onPressed: busy ? null : () => onAnswer(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: KartTokens.fillBlue,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: padding,
              shape: shape,
            ),
            child: label('Accepter'),
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const _Badge({required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: KartTokens.textColor(context, color)),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                  fontSize: KartType.label,
                  fontWeight: FontWeight.w600,
                  color: KartTokens.textColor(context, color)),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool busy;
  final VoidCallback onTap;

  const _CircleActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: busy ? null : onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: busy
              ? Padding(
                  padding: const EdgeInsets.all(8),
                  child:
                      CircularProgressIndicator(strokeWidth: 2, color: color),
                )
              : Icon(icon, color: color, size: 18),
        ),
      ),
    );
  }
}
