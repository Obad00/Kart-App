import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../core/theme/kart_type.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../../../shared/utils/company_color_helper.dart' show readableForegroundOn;
import '../../../shared/widgets/sticky_header_delegate.dart';
import '../../public_card/widgets/sparse_profile_view.dart' show PhotoTop, RoundWhiteButton;
import '../models/event_space_models.dart';
import 'event_poster.dart';

/// Page d'un événement : barre fixe, affiche, puis une feuille arrondie.
/// Partagée par l'espace événement et par la fiche d'un highlight.
///
/// La barre prend la couleur du bord haut de l'affiche, qui semble ainsi
/// continuer derrière l'heure et les boutons sans être cachée par eux.
class EventPageFrame extends StatefulWidget {
  final ScrollController controller;
  final String title;

  /// Null pendant le chargement ou après un échec : [placeholder] est affiché.
  final SpaceEvent? event;
  final Widget placeholder;

  /// Bouton de droite, à placer dans un [EventBarButton].
  final Widget? action;

  /// Posée sur le nom dans [header] : la barre l'affiche une fois passé dessous.
  final GlobalKey nameKey;
  final RefreshCallback onRefresh;

  /// Haut de la feuille.
  final Widget header;
  final List<Widget> slivers;

  const EventPageFrame({
    super.key,
    required this.controller,
    required this.title,
    required this.event,
    required this.placeholder,
    required this.nameKey,
    required this.onRefresh,
    required this.header,
    required this.slivers,
    this.action,
  });

  static double barExtent(BuildContext context) => MediaQuery.paddingOf(context).top + 60;

  /// Feuille : blanche, ou le fond de page en thème sombre.
  static Color sheetColor(BuildContext context) {
    final tokens = KartTokens.of(context);
    return Theme.of(context).brightness == Brightness.dark ? tokens.pageBackground : tokens.sheetBackground;
  }

  /// Ouvre un lien ou un itinéraire hors de l'app.
  static Future<void> launch(BuildContext context, Uri uri) async {
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on PlatformException {
      // Aucune application ne sait l'ouvrir.
    }
    if (!ok && context.mounted) {
      FeedbackOverlay.showError(context, title: 'Lien indisponible', subtitle: "Impossible d'ouvrir ce lien.");
    }
  }

  @override
  State<EventPageFrame> createState() => _EventPageFrameState();
}

class _EventPageFrameState extends State<EventPageFrame> {
  final _nameHidden = ValueNotifier(false);
  PosterTones? _tones;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_watchName);
  }

  @override
  void didUpdateWidget(EventPageFrame old) {
    super.didUpdateWidget(old);
    if (old.event?.imageUrl != widget.event?.imageUrl) _tones = null;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_watchName);
    _nameHidden.dispose();
    super.dispose();
  }

  /// Relevé une fois la page dessinée : pendant le défilement, la position lue
  /// est celle d'avant, et un saut d'onglet n'est suivi d'aucun autre relevé.
  void _watchName() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _nameHidden.value = _nameIsHidden();
    });
  }

  bool _nameIsHidden() {
    final box = widget.nameKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return widget.controller.hasClients && widget.controller.offset > 200;
    return box.localToGlobal(Offset(0, box.size.height)).dy < EventPageFrame.barExtent(context);
  }

  /// Bleu nuit seulement sans affiche ; neutre tant qu'elle se charge.
  Color _barColor(BuildContext context) {
    final event = widget.event;
    if (event == null) return EventPageFrame.sheetColor(context);
    if (event.imageUrl == null) return KartTokens.night;
    return _tones?.top ?? KartTokens.sheetBlock(context);
  }

  @override
  Widget build(BuildContext context) {
    final bar = _barColor(context);
    final luminance = bar.computeLuminance();
    final event = widget.event;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: PhotoTop.of(luminance, luminance) == PhotoTop.light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: EventPageFrame.sheetColor(context),
        body: event == null
            ? Column(
                children: [
                  _bar(context, bar),
                  Expanded(child: widget.placeholder),
                ],
              )
            : _page(context, bar, event),
      ),
    );
  }

  Widget _page(BuildContext context, Color bar, SpaceEvent event) {
    final barExtent = EventPageFrame.barExtent(context);
    return Stack(
      children: [
        // Rebond d'iOS en haut de page : la couleur de l'affiche continue.
        AnimatedBuilder(
          animation: widget.controller,
          builder: (_, __) => Container(
            key: const Key('event-top-color'),
            color: bar,
            height: barExtent + (widget.controller.hasClients ? math.max(0, -widget.controller.offset) : 0) + 1,
          ),
        ),
        RefreshIndicator(
          edgeOffset: barExtent,
          onRefresh: widget.onRefresh,
          child: CustomScrollView(
            controller: widget.controller,
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPersistentHeader(pinned: true, delegate: FixedHeader(height: barExtent, child: _bar(context, bar))),
              SliverToBoxAdapter(
                child: EventPoster(
                  imageUrl: event.imageUrl,
                  logoUrl: event.organizerLogoUrl,
                  onTones: (tones) => setState(() => _tones = tones),
                  sheet: Container(
                    key: const Key('event-sheet'),
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                    decoration: BoxDecoration(
                      color: EventPageFrame.sheetColor(context),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(EventPoster.corner)),
                    ),
                    child: widget.header,
                  ),
                ),
              ),
              ...widget.slivers,
            ],
          ),
        ),
      ],
    );
  }

  Widget _bar(BuildContext context, Color color) => Container(
        height: EventPageFrame.barExtent(context),
        color: color,
        padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 8, 16, 8),
        child: Row(
          children: [
            if (Navigator.of(context).canPop())
              EventBarButton(
                child: IconButton(
                  tooltip: 'Retour',
                  padding: EdgeInsets.zero,
                  color: KartTokens.night,
                  icon: const Icon(Icons.arrow_back_rounded, size: 22),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              )
            else
              const SizedBox(width: 44),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ValueListenableBuilder(
                  valueListenable: _nameHidden,
                  builder: (context, hidden, _) {
                    final shown = widget.event == null || hidden;
                    return AnimatedOpacity(
                      opacity: shown ? 1 : 0,
                      duration: const Duration(milliseconds: 150),
                      child: ExcludeSemantics(
                        excluding: !shown,
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontFamily: KartType.titles,
                              fontSize: KartType.barTitle,
                              fontWeight: KartType.bold,
                              color: readableForegroundOn(color)),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            widget.event == null ? const SizedBox(width: 44) : widget.action ?? const SizedBox(width: 44),
          ],
        ),
      );
}

/// Bouton de la barre : rond blanc, avec un filet qui le garde visible sur une
/// affiche blanche.
class EventBarButton extends StatelessWidget {
  final Widget child;

  const EventBarButton({super.key, required this.child});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: KartTokens.light.softBorder)),
        child: RoundWhiteButton(child: child),
      );
}

/// Bloc fixe en haut du défilement, de hauteur constante.
class FixedHeader extends StickyHeaderDelegate {
  FixedHeader({required super.height, required super.child});
}
