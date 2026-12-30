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

  /// true : bouton "Se connecter" compact (simple tap), pour une rangée
  /// étroite où la piste à glisser n'a pas la place de fonctionner.
  /// false (défaut) : "glisser pour se connecter" et boutons Accepter /
  /// Refuser en toutes lettres, pour un profil ouvert (cf. PublicCardPage).
  final bool compact;

  /// true : boutons ordinaires sur toute la place donnée par le parent, de
  /// même hauteur dans tous les états (carte d'un profil court).
  final bool fullWidth;

  const ConnectActionButton({
    super.key,
    required this.userId,
    required this.userName,
    this.initialStatus = ConnectionStatus.none,
    this.initialRequestId,
    this.compact = false,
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
        if (!compact) {
          return RequestAnswerButtons(
            busy: busy,
            stretch: fullWidth,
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
        if (compact) {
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
        return _SlideToConnectButton(
          busy: busy,
          onConfirm: () => _send(context),
        );
    }
  }

  /// Se connecter et En attente ; les autres états suivent la version normale.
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
      case ConnectionStatus.pendingReceived:
      case ConnectionStatus.contact:
        return null;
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

/// Piste "glisser pour se connecter" façon iOS, à la place d'un simple
/// bouton — sert uniquement pour l'action principale (aucune demande en
/// cours) ; les autres états (envoyée/reçue) restent des contrôles compacts
/// classiques, un geste de glissement n'y apportant rien.
class _SlideToConnectButton extends StatefulWidget {
  final bool busy;
  final VoidCallback onConfirm;

  const _SlideToConnectButton({required this.busy, required this.onConfirm});

  @override
  State<_SlideToConnectButton> createState() => _SlideToConnectButtonState();
}

class _SlideToConnectButtonState extends State<_SlideToConnectButton>
    with SingleTickerProviderStateMixin {
  static const double _height = 46;
  static const double _thumbSize = 38;
  static const double _padding = 4;

  late final AnimationController _snapController;
  double _dragX = 0;
  double _maxDrag = 0;
  bool _confirmed = false;

  @override
  void initState() {
    super.initState();
    _snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        setState(() => _dragX = _snapController.value);
      });
  }

  @override
  void dispose() {
    _snapController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _SlideToConnectButton old) {
    super.didUpdateWidget(old);
    // Envoi refusé : le curseur revient au départ.
    if (old.busy && !widget.busy) {
      _confirmed = false;
      _dragX = 0;
    }
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (_confirmed || widget.busy) return;
    setState(() {
      _dragX = (_dragX + details.delta.dx).clamp(0.0, _maxDrag);
    });
  }

  void _onDragEnd(DragEndDetails details) {
    if (_confirmed || widget.busy) return;
    final threshold = _maxDrag * 0.7;
    if (_dragX >= threshold) {
      setState(() {
        _confirmed = true;
        _dragX = _maxDrag;
      });
      widget.onConfirm();
    } else {
      _snapController.value = _dragX;
      _snapController.animateBack(0, curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = _confirmed || widget.busy;

    // Piste volontairement plus étroite que la carte (pas toute la largeur)
    // — un slider aussi large que le bouton "Voir la carte" d'avant donnait
    // l'impression d'un gros bouton plein plutôt que d'un geste ponctuel.
    // Alignment.center (pas centerLeft) : le seul appelant (PublicCardPage)
    // enveloppe déjà ce widget dans un Center, mais un Align sans
    // widthFactor s'étend à toute la largeur disponible dès que l'axe est
    // borné — ce Center-là n'avait donc aucun effet visible, le bouton
    // restait collé à gauche.
    return Align(
      alignment: Alignment.center,
      child: FractionallySizedBox(
        widthFactor: 0.68,
        child: SizedBox(
          height: _height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              _maxDrag = (constraints.maxWidth - _thumbSize - _padding * 2)
                  .clamp(0.0, double.infinity);
              final progress =
                  _maxDrag == 0 ? 0.0 : (_dragX / _maxDrag).clamp(0.0, 1.0);

              return Container(
                decoration: BoxDecoration(
                  color: Color.lerp(
                      _themeBlue.withValues(alpha: 0.12), KartTokens.fillBlue, progress),
                  borderRadius: BorderRadius.circular(_height / 2),
                  border: Border.all(color: _themeBlue.withValues(alpha: 0.3)),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Opacity(
                      opacity: (1 - progress * 1.4).clamp(0.0, 1.0),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: _thumbSize + _padding * 2),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          // "Se connecter" plutôt que "Glisser pour
                          // connecter" : plus court et plus lisible dans la
                          // piste à 68% de largeur, ce qui permet aussi une
                          // taille de texte plus grande sans être réduite
                          // par le FittedBox.
                          child: Text(
                            'Se connecter',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: KartType.sectionTitle,
                              fontWeight: FontWeight.w600,
                              color: KartTokens.textColor(context, _themeBlue),
                            ),
                          ),
                        ),
                      ),
                    ),
                    AnimatedPositioned(
                      duration: locked
                          ? const Duration(milliseconds: 200)
                          : Duration.zero,
                      curve: Curves.easeOut,
                      left: _padding + (locked ? _maxDrag : _dragX),
                      top: _padding,
                      child: GestureDetector(
                        onHorizontalDragUpdate: _onDragUpdate,
                        onHorizontalDragEnd: _onDragEnd,
                        child: Container(
                          width: _thumbSize,
                          height: _thumbSize,
                          decoration: const BoxDecoration(
                              color: KartTokens.fillBlue, shape: BoxShape.circle),
                          child: widget.busy
                              ? const Padding(
                                  padding: EdgeInsets.all(10),
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : Icon(
                                  _confirmed
                                      ? Icons.check_rounded
                                      : Icons.arrow_forward_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;

  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
            fontSize: KartType.label,
            fontWeight: FontWeight.w600,
            color: KartTokens.textColor(context, color)),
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
