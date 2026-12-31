import 'package:flutter/material.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../shared/widgets/glass_dialog.dart';
import '../../../shared/widgets/glass_menu.dart';
import '../../../shared/widgets/touch_target.dart';
import '../models/explore_user.dart';
import '../providers/connection_store.dart';
import 'connect_action_button.dart';

/// Mise en relation dans une communauté ou un événement. Même état et mêmes
/// messages que [ConnectActionButton], dessinés en aplats.
///
/// Rond posé sur la photo, ou à droite d'une ligne ([onPhoto] false) : plus,
/// horloge, enveloppe ou coche.
class MemberConnectButton extends StatelessWidget {
  static const double _round = 36;

  final int userId;
  final String userName;
  final ConnectionStatus initialStatus;
  final int? initialRequestId;
  final bool onPhoto;

  const MemberConnectButton({
    super.key,
    required this.userId,
    required this.userName,
    required this.initialStatus,
    this.initialRequestId,
    this.onPhoto = true,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ConnectionStore.instance,
        builder: (context, _) {
          final store = ConnectionStore.instance;
          final link = store.linkOf(userId, fallback: initialStatus, fallbackRequestId: initialRequestId);
          return _build(context, link, store.isBusy(userId));
        },
      );

  Widget _build(BuildContext context, ConnectionLink link, bool busy) {
    final requestId = link.requestId;
    switch (link.status) {
      case ConnectionStatus.none:
        return TouchTarget(
          label: 'Se connecter avec $userName',
          onTap: busy ? null : () => sendConnectionRequest(context, userId: userId, userName: userName),
          child: _face(context, Icons.add_rounded, busy: busy, filled: true),
        );
      case ConnectionStatus.pendingSent:
        return TouchTarget(
          label: 'Demande envoyée à $userName, annuler',
          onTap: busy || requestId == null ? null : () => _confirmCancel(context, requestId),
          child: _face(context, Icons.schedule_rounded, busy: busy),
        );
      case ConnectionStatus.pendingReceived:
        final face = _face(context, Icons.mail_rounded, busy: busy, filled: true);
        if (busy || requestId == null) return ConstrainedBox(constraints: _touch, child: Center(widthFactor: 1, heightFactor: 1, child: face));
        return Semantics(
          button: true,
          container: true,
          label: 'Répondre à la demande de $userName',
          child: GlassMenuButton<bool>(
            itemBuilder: (_) => const [
              GlassMenuItem(value: true, icon: Icons.check_rounded, title: 'Accepter'),
              GlassMenuItem(value: false, icon: Icons.close_rounded, title: 'Refuser'),
            ],
            onSelected: (accept) => respondToRequest(context,
                userId: userId, userName: userName, requestId: requestId, accept: accept),
            child: ConstrainedBox(
              constraints: _touch,
              child: Center(widthFactor: 1, heightFactor: 1, child: face),
            ),
          ),
        );
      case ConnectionStatus.contact:
        // Un état : le contact se gère depuis l'onglet Contacts.
        return Semantics(
          label: '$userName est dans vos contacts',
          excludeSemantics: true,
          child: ConstrainedBox(
            constraints: _touch,
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: _face(context, Icons.check_rounded, state: true),
            ),
          ),
        );
    }
  }

  static const _touch = BoxConstraints(minWidth: TouchTarget.size, minHeight: TouchTarget.size);

  Future<void> _confirmCancel(BuildContext context, int requestId) async {
    final confirmed = await GlassDialog.confirm(
      context,
      title: 'Annuler la demande ?',
      message: 'Votre demande à $userName sera retirée.',
      cancelLabel: 'Garder',
      confirmLabel: 'Annuler la demande',
    );
    if (confirmed && context.mounted) {
      cancelConnectionRequest(context, userId: userId, userName: userName, requestId: requestId);
    }
  }

  /// [filled] : action, en bleu. Sinon un état, sur blanc.
  Widget _face(BuildContext context, IconData icon,
      {bool busy = false, bool filled = false, bool state = false}) {
    final tokens = KartTokens.of(context);
    // Liseré blanc : le rond bleu se détache aussi d'un fond bleu.
    final color = filled
        ? Colors.white
        : state
            ? (onPhoto ? tokens.activeBlue : KartTokens.readableBlue(context))
            : (onPhoto ? KartTokens.night : tokens.textPrimary);
    return Container(
      width: _round,
      height: _round,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? KartTokens.fillBlue : (onPhoto ? Colors.white : KartTokens.sheetBlock(context)),
        shape: BoxShape.circle,
        border: onPhoto ? Border.all(color: Colors.white, width: 2) : null,
      ),
      child: busy
          ? SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2, color: color))
          : Icon(icon, size: 20, color: color),
    );
  }
}
