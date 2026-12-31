import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../core/theme/kart_type.dart';
import '../../../shared/widgets/expandable_text.dart';
import '../../../shared/widgets/social_row.dart';
import '../../../core/theme/kart_buttons.dart';
import 'contact_lines.dart';
import 'group_pin.dart';

/// Profil d'une autre personne qui a peu de rubriques (voir
/// [ProfileContent.usesLargePhoto]). Aplats seulement : pas de dégradé, de
/// flou ni de halo.
///
/// La feuille a la hauteur de son contenu et reste en bas, collée au bouton ;
/// la photo (ou le bleu nuit) prend tout le reste, au moins 40 % de l'écran.
/// Si le contenu est long, l'ensemble défile et le bouton reste en place.
/// Le bouton garde sa hauteur dans tous les états.
class SparseProfileView extends StatefulWidget {
  static const connectHint = 'Connectez-vous pour échanger vos coordonnées.';

  /// En dessous, une photo en pleine largeur serait floue.
  static const minPhotoPixels = 480;

  /// Part de l'écran toujours laissée à la photo.
  static const minPhotoShare = 0.4;

  final ImageProvider? photo;
  final VoidCallback? onPhotoTap;
  final String initials;
  final String name;
  final String jobTitle;
  final String company;
  final List<SocialLink> networks;
  final String bio;
  final String city;
  final int connections;

  /// Bouton « … » ; null sur une page sans menu.
  final Widget? menu;
  final Widget? action;
  final bool showHint;

  /// Déjà un contact : coordonnées activées.
  final List<ContactLine> contactLines;

  /// Catégorie de la personne dans l'événement d'où l'on vient.
  final String? eventCategory;

  /// Étiquette du groupe, à cheval sur le bord haut de la feuille.
  final Widget? pin;
  final List<Widget> extra;

  /// Rubriques remplies (parcours, compétences…), après l'identité.
  final List<Widget> sections;

  const SparseProfileView({
    super.key,
    required this.initials,
    required this.name,
    this.photo,
    this.onPhotoTap,
    this.jobTitle = '',
    this.company = '',
    this.networks = const [],
    this.bio = '',
    this.city = '',
    this.connections = 0,
    this.menu,
    this.action,
    this.showHint = false,
    this.contactLines = const [],
    this.eventCategory,
    this.pin,
    this.extra = const [],
    this.sections = const [],
  });

  @override
  State<SparseProfileView> createState() => _SparseProfileViewState();
}

class _SparseProfileViewState extends State<SparseProfileView> {
  static const _corner = 28.0;

  /// Haut de la photo. Sans photo, le bleu nuit est sombre.
  PhotoTop _top = PhotoTop.dark;

  static Color _blockColor(BuildContext context) => KartTokens.sheetBlock(context);

  final _sheetKey = GlobalKey();
  final _pinKey = GlobalKey();

  /// La feuille a atteint les boutons du haut : barre unie avec le nom.
  bool _collapsed = false;

  static const _barHeight = 60.0;

  /// Il reste du contenu sous le bouton : un filet les sépare.
  bool _more = false;

  /// La position de la feuille vient de la mise en page, pas de l'écran : au
  /// moment du message, le défilement n'est pas encore dessiné.
  bool _onMetrics(ScrollMetrics metrics) {
    final slot = _sheetKey.currentContext?.findRenderObject()?.parentData;
    if (metrics.axis != Axis.vertical || slot is! _SlotData) return false;
    // L'étiquette dépasse de la feuille : la barre arrive avant qu'elle touche
    // les boutons du haut.
    final pin = _pinKey.currentContext?.size?.height;
    final above = pin == null ? 0 : pin - GroupPin.touchHeight / 2;
    final collapsed = slot.offset.dy - metrics.pixels < MediaQuery.paddingOf(context).top + _barHeight + above;
    final more = metrics.extentAfter > 1;
    if (collapsed != _collapsed || more != _more) {
      setState(() {
        _collapsed = collapsed;
        _more = more;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final surface = KartTokens.of(context).sheetBackground;
    final statusBar = MediaQuery.paddingOf(context).top;
    final lightBehindStatusBar = _collapsed ? Theme.of(context).brightness == Brightness.light : _top == PhotoTop.light;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: lightBehindStatusBar ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: surface,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) => NotificationListener<ScrollNotification>(
                      onNotification: (notification) => _onMetrics(notification.metrics),
                      child: NotificationListener<ScrollMetricsNotification>(
                        onNotification: (notification) => _onMetrics(notification.metrics),
                        child: CustomScrollView(
                          physics: const ClampingScrollPhysics(),
                          slivers: [
                            SliverToBoxAdapter(
                              child: _PhotoAboveSheet(
                                available: constraints.maxHeight,
                                minPhoto: MediaQuery.sizeOf(context).height * SparseProfileView.minPhotoShare,
                                overlap: _corner,
                                pinInset: GroupPin.insetOf(context),
                                children: [_photo(statusBar), KeyedSubtree(key: _sheetKey, child: _sheet(context, surface)), if (widget.pin != null) KeyedSubtree(key: _pinKey, child: widget.pin!)],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_collapsed) _bar(context, surface, statusBar),
                  _topButtons(context, statusBar),
                ],
              ),
            ),
            if (widget.action != null) _bottomAction(context),
          ],
        ),
      ),
    );
  }

  Widget _photo(double statusBar) => Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: widget.onPhotoTap,
            child: SharpPhoto(
              photo: widget.photo,
              initials: widget.initials,
              onTop: (top) {
                if (mounted && top != _top) setState(() => _top = top);
              },
            ),
          ),
          // Haut de photo à la fois clair et sombre : aucune couleur d'icône
          // ne suffit, une bande unie aide.
          if (_top == PhotoTop.mixed) Positioned(top: 0, left: 0, right: 0, height: statusBar, child: const ColoredBox(color: Color(0x8C000000))),
        ],
      );

  Widget _bar(BuildContext context, Color surface, double statusBar) {
    final tokens = KartTokens.of(context);
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: statusBar + _barHeight,
      child: Container(
        padding: EdgeInsets.fromLTRB(76, statusBar, 76, 0),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: surface, border: Border(bottom: BorderSide(color: tokens.softBorder))),
        child: Text(
          widget.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.barTitle, fontWeight: KartType.bold, color: tokens.textPrimary),
        ),
      ),
    );
  }

  Widget _bottomAction(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(border: _more ? Border(top: BorderSide(color: KartTokens.of(context).softBorder)) : null),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: SizedBox(
            height: KartButtons.heightOf(context),
            child: widget.action!,
          ),
        ),
      ),
    );
  }

  Widget _topButtons(BuildContext context, double statusBar) => Padding(
        padding: EdgeInsets.fromLTRB(16, statusBar + 8, 16, 0),
        child: Row(
          children: [
            if (Navigator.of(context).canPop())
              RoundWhiteButton(
                child: IconButton(
                  tooltip: 'Retour',
                  color: KartTokens.night,
                  icon: const Icon(Icons.arrow_back_rounded, size: 22),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            const Spacer(),
            if (widget.menu != null) RoundWhiteButton(child: widget.menu!),
          ],
        ),
      );

  Widget _sheet(BuildContext context, Color surface) {
    final tokens = KartTokens.of(context);
    final cells = [
      if (widget.city.isNotEmpty) (Icons.location_on_outlined, widget.city, 'Ville'),
      if (widget.connections > 0) (Icons.people_alt_outlined, '${widget.connections}', widget.connections > 1 ? 'Connexions' : 'Connexion'),
    ];
    return Container(
      padding: EdgeInsets.fromLTRB(20, widget.pin == null ? 24 : 28, 20, 4),
      decoration: BoxDecoration(color: surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(_corner))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.name,
            style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.tabTitle, height: 1.2, fontWeight: KartType.bold, color: tokens.textPrimary),
          ),
          if (widget.jobTitle.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(widget.jobTitle, style: TextStyle(fontSize: KartType.body, height: 1.35, fontWeight: FontWeight.w500, color: tokens.textPrimary)),
          ],
          if (widget.company.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(widget.company, style: TextStyle(fontSize: KartType.body, height: 1.35, color: tokens.textSecondary)),
          ],
          if (widget.eventCategory != null) ...[
            const SizedBox(height: 2),
            Text(widget.eventCategory!, style: TextStyle(fontSize: KartType.secondary, height: 1.35, color: tokens.textSecondary)),
          ],
          if (widget.networks.isNotEmpty) ...[const SizedBox(height: 14), SocialRow(links: widget.networks)],
          if (widget.bio.isNotEmpty) ...[
            const SizedBox(height: 14),
            ExpandableText(widget.bio, maxLines: 3, style: TextStyle(fontSize: KartType.body, height: 1.5, color: tokens.textPrimary)),
          ],
          if (cells.isNotEmpty) ...[
            const SizedBox(height: 16),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, cell) in cells.indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(child: _cell(context, cell.$1, cell.$2, cell.$3)),
                  ],
                ],
              ),
            ),
          ],
          if (widget.contactLines.isNotEmpty) ...[const SizedBox(height: 10), ContactLines(lines: widget.contactLines)],
          if (widget.showHint) ...[
            const SizedBox(height: 14),
            Text(SparseProfileView.connectHint, style: TextStyle(fontSize: KartType.secondary, height: 1.35, color: tokens.textSecondary)),
          ],
          for (final extra in widget.extra) ...[const SizedBox(height: 12), extra],
          ...widget.sections,
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, IconData icon, String value, String label) {
    final tokens = KartTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(color: _blockColor(context), borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Icon(icon, size: 20, color: tokens.textPrimary),
          const SizedBox(height: 6),
          Text(value, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: KartType.body, fontWeight: KartType.bold, color: tokens.textPrimary)),
          const SizedBox(height: 2),
          Text(label, maxLines: 1, style: TextStyle(fontSize: KartType.label, color: tokens.textSecondary)),
        ],
      ),
    );
  }
}

/// Photo, feuille, puis étiquette éventuelle à cheval sur le bord. La feuille est mesurée d'abord ; la photo prend ce qui
/// reste de la hauteur visible, avec un minimum, et passe sous ses coins.
class _PhotoAboveSheet extends MultiChildRenderObjectWidget {
  final double available;
  final double minPhoto;
  final double overlap;

  /// Marge sous une étiquette d'une ligne, absente sur plusieurs.
  final double pinInset;

  const _PhotoAboveSheet({required this.available, required this.minPhoto, required this.overlap, required this.pinInset, required super.children});

  @override
  _RenderPhotoAboveSheet createRenderObject(BuildContext context) => _RenderPhotoAboveSheet(available, minPhoto, overlap, pinInset);

  @override
  void updateRenderObject(BuildContext context, _RenderPhotoAboveSheet renderObject) => renderObject.update(available, minPhoto, overlap, pinInset);
}

class _SlotData extends ContainerBoxParentData<RenderBox> {}

class _RenderPhotoAboveSheet extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _SlotData>, RenderBoxContainerDefaultsMixin<RenderBox, _SlotData> {
  double _available;
  double _minPhoto;
  double _overlap;
  double _pinInset;

  _RenderPhotoAboveSheet(this._available, this._minPhoto, this._overlap, this._pinInset);

  void update(double available, double minPhoto, double overlap, double pinInset) {
    if (available == _available && minPhoto == _minPhoto && overlap == _overlap && pinInset == _pinInset) return;
    _available = available;
    _minPhoto = minPhoto;
    _overlap = overlap;
    _pinInset = pinInset;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SlotData) child.parentData = _SlotData();
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final photo = firstChild!;
    final sheet = childAfter(photo)!;
    final pin = childAfter(sheet);
    sheet.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
    final rest = _available - sheet.size.height;
    final photoHeight = rest > _minPhoto ? rest : _minPhoto;
    photo.layout(BoxConstraints.tightFor(width: width, height: photoHeight + _overlap));
    (sheet.parentData! as _SlotData).offset = Offset(0, photoHeight);
    if (pin != null) {
      // La moitié de la largeur au plus. Sur plusieurs lignes, elle grandit
      // vers la photo, jamais vers le nom.
      pin.layout(BoxConstraints(maxWidth: (width - 40) / 2), parentUsesSize: true);
      (pin.parentData! as _SlotData).offset = Offset(width - 20 - pin.size.width, photoHeight + GroupPin.touchHeight / 2 - (pin.size.height > GroupPin.touchHeight ? _pinInset : 0) - pin.size.height);
    }
    size = constraints.constrain(Size(width, photoHeight + sheet.size.height));
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => defaultHitTestChildren(result, position: position);
}

/// Rond blanc posé sur la photo ou le fond, avec une ombre très légère.
class RoundWhiteButton extends StatelessWidget {
  final Widget child;

  final Color color;
  final Color iconColor;

  const RoundWhiteButton({super.key, required this.child, this.color = Colors.white, this.iconColor = KartTokens.night});

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: 44,
        child: Material(
          color: color,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          elevation: 1,
          shadowColor: Colors.black26,
          child: IconTheme.merge(data: IconThemeData(color: iconColor), child: child),
        ),
      );
}

/// Ce qu'il y a derrière l'heure (à gauche) et la batterie (à droite).
enum PhotoTop {
  /// Icônes blanches.
  dark,

  /// Icônes noires.
  light,

  /// Un côté clair, un côté sombre.
  mixed;

  /// Au-dessus de cette luminance, le noir contraste plus que le blanc.
  static const _limit = 0.18;

  static PhotoTop of(double left, double right) {
    if (left > _limit && right > _limit) return light;
    if (left <= _limit && right <= _limit) return dark;
    return mixed;
  }
}

/// Photo si elle est assez grande pour rester nette, sinon initiales blanches
/// sur bleu nuit. Les initiales restent aussi pendant le chargement.
class SharpPhoto extends StatefulWidget {
  final ImageProvider? photo;
  final String initials;
  final ValueChanged<PhotoTop>? onTop;

  const SharpPhoto({super.key, required this.photo, required this.initials, this.onTop});

  @override
  State<SharpPhoto> createState() => _SharpPhotoState();
}

class _SharpPhotoState extends State<SharpPhoto> {
  /// Vers le haut : un visage est rarement en bas d'une photo.
  static const _alignment = Alignment(0, -0.8);

  ImageStream? _stream;
  ImageInfo? _image;
  late final _listener = ImageStreamListener(_onImage, onError: (_, __) {});

  void _onImage(ImageInfo info, bool _) {
    const min = SparseProfileView.minPhotoPixels;
    final sharp = info.image.width >= min && info.image.height >= min;
    setState(() {
      _image?.dispose();
      _image = sharp ? info : null;
    });
    if (sharp) {
      // Après la mise en page : une photo déjà en mémoire arrive pendant la
      // construction, avant que la taille du cadre soit connue.
      final copy = info.image.clone();
      WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _readTop(copy) : copy.dispose());
    } else {
      info.dispose();
    }
  }

  /// Luminance moyenne du haut de la photo, à gauche et à droite : la bande
  /// est réduite à quelques pixels avant lecture.
  Future<void> _readTop(ui.Image image) async {
    ui.Image? small;
    try {
      final size = context.size ?? MediaQuery.sizeOf(context);
      final bar = MediaQuery.paddingOf(context).top;
      final fitted = applyBoxFit(BoxFit.cover, Size(image.width.toDouble(), image.height.toDouble()), size);
      final visible = _alignment.inscribe(fitted.source, Offset.zero & Size(image.width.toDouble(), image.height.toDouble()));
      final strip = Rect.fromLTWH(visible.left, visible.top, visible.width, visible.height * ((bar < 24 ? 24 : bar) / size.height).clamp(0.02, 1));
      const width = 8, height = 2;
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawImageRect(image, strip, Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), Paint()..filterQuality = FilterQuality.medium);
      final picture = recorder.endRecording();
      small = await picture.toImage(width, height);
      picture.dispose();
      final bytes = await small.toByteData();
      if (bytes == null || !mounted) return;
      double side(int from) {
        var sum = 0.0;
        for (var y = 0; y < height; y++) {
          for (var x = from; x < from + 3; x++) {
            final i = (y * width + x) * 4;
            sum += Color.fromARGB(255, bytes.getUint8(i), bytes.getUint8(i + 1), bytes.getUint8(i + 2)).computeLuminance();
          }
        }
        return sum / (3 * height);
      }

      widget.onTop?.call(PhotoTop.of(side(0), side(width - 3)));
    } finally {
      small?.dispose();
      image.dispose();
    }
  }

  void _resolve() {
    final stream = widget.photo?.resolve(createLocalImageConfiguration(context));
    if (stream?.key == _stream?.key && stream != null) return;
    _stream?.removeListener(_listener);
    _stream = stream?..addListener(_listener);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(SharpPhoto old) {
    super.didUpdateWidget(old);
    if (old.photo != widget.photo) {
      _image?.dispose();
      _image = null;
      _resolve();
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image != null) {
      return RawImage(image: image.image, fit: BoxFit.cover, alignment: _alignment, filterQuality: FilterQuality.medium);
    }
    return ColoredBox(
      color: KartTokens.night,
      child: Center(
        child: Text(
          widget.initials,
          textScaler: TextScaler.noScaling,
          style: const TextStyle(fontFamily: KartType.titles, fontSize: 88, fontWeight: KartType.bold, color: Colors.white),
        ),
      ),
    );
  }
}
