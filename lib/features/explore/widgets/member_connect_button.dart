import 'package:flutter/material.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../core/theme/kart_type.dart';
import '../../../shared/widgets/glass_dialog.dart';
import '../../../shared/widgets/glass_menu.dart';
import '../../../shared/widgets/touch_target.dart';
import '../models/explore_user.dart';
import '../providers/connection_store.dart';
import 'connect_action_button.dart';

/// Mise en relation dans la page d'une communauté. Même état et mêmes
/// messages que [ConnectActionButton], dessinés en aplats.
///
/// Rond (posé sur la photo) : plus, horloge, enveloppe ou coche.
/// Avec [showLabel] : « Se connecter » en toutes lettres, ou l'état.
class MemberConnectButton extends StatelessWidget {
  static const double _round = 36;

  final ExploreUser user;
  final bool showLabel;

  const MemberConnectButton({super.key, required this.user, this.showLabel = false});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ConnectionStore.instance,
        builder: (context, _) {
          final store = ConnectionStore.instance;
          final link = store.linkOf(user.id,
              fallback: user.connectionStatus, fallbackRequestId: user.connectionRequestId);
          return _build(context, link, store.isBusy(user.id));
        },
      );

  Widget _build(BuildContext context, ConnectionLink link, bool busy) {
    final requestId = link.requestId;
    switch (link.status) {
      case ConnectionStatus.none:
        return TouchTarget(
          label: 'Se connecter avec ${user.name}',
          onTap: busy ? null : () => sendConnectionRequest(context, userId: user.id, userName: user.name),
          child: _face(context, Icons.add_rounded, 'Se connecter', busy: busy, filled: true),
        );
      case ConnectionStatus.pendingSent:
        return TouchTarget(
          label: 'Demande envoyée à ${user.name}, annuler',
          onTap: busy || requestId == null ? null : () => _confirmCancel(context, requestId),
          child: _face(context, Icons.schedule_rounded, 'En attente', busy: busy),
        );
      case ConnectionStatus.pendingReceived:
        final face = _face(context, Icons.mail_rounded, 'Répondre', busy: busy, filled: true);
        if (busy || requestId == null) return ConstrainedBox(constraints: _touch, child: Center(widthFactor: 1, heightFactor: 1, child: face));
        return Semantics(
          button: true,
          container: true,
          label: 'Répondre à la demande de ${user.name}',
          child: GlassMenuButton<bool>(
            itemBuilder: (_) => const [
              GlassMenuItem(value: true, icon: Icons.check_rounded, title: 'Accepter'),
              GlassMenuItem(value: false, icon: Icons.close_rounded, title: 'Refuser'),
            ],
            onSelected: (accept) => respondToRequest(context,
                userId: user.id, userName: user.name, requestId: requestId, accept: accept),
            child: ConstrainedBox(
              constraints: _touch,
              child: Center(widthFactor: 1, heightFactor: 1, child: face),
            ),
          ),
        );
      case ConnectionStatus.contact:
        // Un état : le contact se gère depuis l'onglet Contacts.
        return Semantics(
          label: '${user.name} est dans vos contacts',
          excludeSemantics: true,
          child: ConstrainedBox(
            constraints: _touch,
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: _face(context, Icons.check_rounded, 'Contact', state: true),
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
      message: 'Votre demande à ${user.name} sera retirée.',
      cancelLabel: 'Garder',
      confirmLabel: 'Annuler la demande',
    );
    if (confirmed && context.mounted) {
      cancelConnectionRequest(context, userId: user.id, userName: user.name, requestId: requestId);
    }
  }

  /// [filled] : action, en bleu. Sinon un état ; [state] : sans fond en liste.
  Widget _face(BuildContext context, IconData icon, String text,
      {bool busy = false, bool filled = false, bool state = false}) {
    final tokens = KartTokens.of(context);
    if (showLabel) {
      final color = filled ? tokens.onActiveBlue : tokens.textSecondary;
      return ExcludeSemantics(
        child: Container(
          constraints: const BoxConstraints(minHeight: 34),
          padding: EdgeInsets.symmetric(horizontal: state ? 0 : 14, vertical: 7),
          decoration: BoxDecoration(
            color: filled ? tokens.activeBlue : (state ? null : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08)),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2, color: color))
              else ...[
                if (!filled) ...[Icon(icon, size: 16, color: color), const SizedBox(width: 5)],
                Text(text,
                    maxLines: 1,
                    style: TextStyle(fontSize: KartType.secondary, fontWeight: KartType.bold, color: color)),
              ],
            ],
          ),
        ),
      );
    }
    // Liseré blanc : le rond bleu se détache aussi d'un fond bleu.
    final color = filled ? Colors.white : (state ? tokens.activeBlue : KartTokens.night);
    return Container(
      width: _round,
      height: _round,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? tokens.activeBlue : Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: busy
          ? SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2, color: color))
          : Icon(icon, size: 20, color: color),
    );
  }
}
