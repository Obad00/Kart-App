import 'package:flutter/material.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../shared/widgets/text_scale_clamp.dart';

/// Deux dispositions à l'essai ; une seule restera.
enum SparseProfileLayout {
  /// Photo en pleine largeur, feuille, cases d'informations.
  photo,

  /// Photo ronde centrée, deux blocs pleins.
  centered,
}

/// Profil d'une autre personne qui n'a ni bio, ni parcours, ni compétences,
/// ni réseaux. Aplats seulement : pas de dégradé, de flou ni de halo.
///
/// Le bouton est fixé en bas et garde sa hauteur dans tous les états : une
/// réponse à une demande ne déplace rien.
class SparseProfileView extends StatelessWidget {
  static const night = Color(0xFF002842);
  static const connectHint = 'Connectez-vous pour échanger vos coordonnées.';

  /// En dessous, une photo en pleine largeur serait floue.
  static const minPhotoPixels = 480;

  final SparseProfileLayout layout;
  final ImageProvider? photo;
  final VoidCallback? onPhotoTap;
  final String initials;
  final String name;
  final String jobTitle;
  final String company;
  final String city;
  final int connections;

  /// Bouton « … » ; null sur une page sans menu.
  final Widget? menu;
  final Widget? action;
  final bool showHint;

  /// Déjà un contact : coordonnées activées.
  final List<({IconData icon, String value, VoidCallback onTap})> contactLines;
  final List<Widget> extra;

  const SparseProfileView({
    super.key,
    required this.layout,
    required this.initials,
    required this.name,
    this.photo,
    this.onPhotoTap,
    this.jobTitle = '',
    this.company = '',
    this.city = '',
    this.connections = 0,
    this.menu,
    this.action,
    this.showHint = false,
    this.contactLines = const [],
    this.extra = const [],
  });

  static TextStyle body(double size, FontWeight weight, Color color) =>
      TextStyle(fontFamily: 'Archivo', fontSize: size, height: 1.35, fontWeight: weight, color: color);

  static Color blockColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2A2A2A) : const Color(0xFFF1F3F5);

  String get _connectionsLabel => connections > 1 ? 'Connexions' : 'Connexion';

  @override
  Widget build(BuildContext context) {
    final photoFirst = layout == SparseProfileLayout.photo;
    final surface = photoFirst ? KartTokens.of(context).sheetBackground : KartTokens.of(context).pageBackground;
    return ColoredBox(
      color: surface,
      child: Column(
        children: [
          Expanded(child: photoFirst ? _photoLayout(context, surface) : _centeredLayout(context)),
          if (action != null) _bottomAction(context, surface),
        ],
      ),
    );
  }

  Widget _bottomAction(BuildContext context, Color surface) {
    final theme = Theme.of(context);
    const family = TextStyle(fontFamily: 'Archivo');
    return ColoredBox(
      color: surface,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: SizedBox(
            height: TextScaleClamp.grow(context, 52),
            child: Theme(
              data: theme.copyWith(
                elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(textStyle: family)),
                outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(textStyle: family)),
              ),
              child: action!,
            ),
          ),
        ),
      ),
    );
  }

  Widget _topButtons(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 8, 16, 0),
        child: Row(
          children: [
            if (Navigator.of(context).canPop())
              RoundWhiteButton(
                child: IconButton(
                  tooltip: 'Retour',
                  color: night,
                  icon: const Icon(Icons.arrow_back_rounded, size: 22),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            const Spacer(),
            if (menu != null) RoundWhiteButton(child: menu!),
          ],
        ),
      );

  // ── Photo en pleine largeur ─────────────────────────────────────────

  Widget _photoLayout(BuildContext context, Color surface) {
    final tokens = KartTokens.of(context);
    final heroHeight = MediaQuery.sizeOf(context).height * 0.4;
    const overlap = 28.0;
    final cells = [
      if (city.isNotEmpty) (Icons.location_on_outlined, city, 'Ville'),
      if (connections > 0) (Icons.people_alt_outlined, '$connections', _connectionsLabel),
      if (company.isNotEmpty) (Icons.business_outlined, company, 'Entreprise'),
    ];
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      child: Stack(
        children: [
          SizedBox(
            height: heroHeight,
            width: double.infinity,
            child: GestureDetector(onTap: onPhotoTap, child: SharpPhoto(photo: photo, initials: initials)),
          ),
          Padding(
            padding: EdgeInsets.only(top: heroHeight - overlap),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
              decoration: BoxDecoration(color: surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(overlap))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _name(context, TextAlign.start),
                  if (jobTitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(jobTitle, style: body(15, FontWeight.w500, tokens.textPrimary)),
                  ],
                  if (company.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(company, style: body(14, FontWeight.w400, tokens.textSecondary)),
                  ],
                  if (cells.isNotEmpty) ...[
                    const SizedBox(height: 20),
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
                  ..._after(context, TextAlign.start),
                ],
              ),
            ),
          ),
          _topButtons(context),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, IconData icon, String value, String label) {
    final tokens = KartTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
      decoration: BoxDecoration(color: blockColor(context), borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Icon(icon, size: 20, color: tokens.textPrimary),
          const SizedBox(height: 8),
          Text(value, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: body(14, FontWeight.w600, tokens.textPrimary)),
          const SizedBox(height: 2),
          FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: body(12, FontWeight.w400, tokens.textSecondary))),
        ],
      ),
    );
  }

  // ── Identité centrée ────────────────────────────────────────────────

  Widget _centeredLayout(BuildContext context) {
    final tokens = KartTokens.of(context);
    final blocks = [
      if (city.isNotEmpty) (Icons.location_on_outlined, city, 'Ville'),
      if (connections > 0) (Icons.people_alt_outlined, '$connections', _connectionsLabel),
    ];
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      child: Column(
        children: [
          _topButtons(context),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              children: [
                GestureDetector(
                  onTap: onPhotoTap,
                  child: ClipOval(child: SizedBox.square(dimension: 148, child: SharpPhoto(photo: photo, initials: initials, minPixels: 0, initialsSize: 48))),
                ),
                const SizedBox(height: 20),
                _name(context, TextAlign.center),
                if (jobTitle.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(jobTitle, textAlign: TextAlign.center, style: body(15, FontWeight.w500, tokens.textPrimary)),
                ],
                if (company.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(company, textAlign: TextAlign.center, style: body(14, FontWeight.w400, tokens.textSecondary)),
                ],
                if (blocks.isNotEmpty) ...[
                  const SizedBox(height: 28),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, block) in blocks.indexed) ...[
                          if (i > 0) const SizedBox(width: 12),
                          Expanded(child: _block(context, block.$1, block.$2, block.$3, dark: i == 0)),
                        ],
                      ],
                    ),
                  ),
                ],
                ..._after(context, TextAlign.center),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _block(BuildContext context, IconData icon, String value, String label, {required bool dark}) {
    final tokens = KartTokens.of(context);
    final color = dark ? Colors.white : tokens.textPrimary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        // Fond de page déjà gris très clair : le bloc clair est un ton dessous.
        color: dark ? night : (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2A2A2A) : const Color(0xFFE6E9EC)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(height: 18),
          Text(value, maxLines: 2, overflow: TextOverflow.ellipsis, style: body(17, FontWeight.w600, color)),
          Text(label, style: body(13, FontWeight.w400, dark ? const Color(0xFFC9D3DB) : tokens.textSecondary)),
        ],
      ),
    );
  }

  // ── Commun ──────────────────────────────────────────────────────────

  Widget _name(BuildContext context, TextAlign align) => Text(
        name,
        textAlign: align,
        style: TextStyle(fontFamily: 'Syne', fontSize: 24, height: 1.2, fontWeight: FontWeight.w600, color: KartTokens.of(context).textPrimary),
      );

  List<Widget> _after(BuildContext context, TextAlign align) {
    final tokens = KartTokens.of(context);
    return [
      if (contactLines.isNotEmpty) ...[
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: layout == SparseProfileLayout.photo || Theme.of(context).brightness == Brightness.dark ? blockColor(context) : const Color(0xFFE6E9EC),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                for (final line in contactLines)
                  InkWell(
                    onTap: line.onTap,
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Row(
                        children: [
                          Icon(line.icon, size: 20, color: tokens.textPrimary),
                          const SizedBox(width: 12),
                          Expanded(child: Text(line.value, style: body(14, FontWeight.w500, tokens.textPrimary))),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
      if (showHint) ...[
        const SizedBox(height: 20),
        SizedBox(width: double.infinity, child: Text(connectHint, textAlign: align, style: body(13, FontWeight.w400, tokens.textSecondary))),
      ],
      for (final widget in extra) ...[const SizedBox(height: 12), widget],
    ];
  }
}

/// Rond blanc posé sur la photo ou le fond, avec une ombre très légère.
class RoundWhiteButton extends StatelessWidget {
  final Widget child;

  const RoundWhiteButton({super.key, required this.child});

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: 44,
        child: Material(
          color: Colors.white,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          elevation: 1,
          shadowColor: Colors.black26,
          child: IconTheme.merge(data: const IconThemeData(color: SparseProfileView.night), child: child),
        ),
      );
}

/// Photo si elle est assez grande pour rester nette, sinon initiales blanches
/// sur bleu nuit. Les initiales restent aussi pendant le chargement.
class SharpPhoto extends StatefulWidget {
  final ImageProvider? photo;
  final String initials;
  final int minPixels;
  final double initialsSize;

  const SharpPhoto({
    super.key,
    required this.photo,
    required this.initials,
    this.minPixels = SparseProfileView.minPhotoPixels,
    this.initialsSize = 88,
  });

  @override
  State<SharpPhoto> createState() => _SharpPhotoState();
}

class _SharpPhotoState extends State<SharpPhoto> {
  ImageStream? _stream;
  ImageInfo? _image;
  late final _listener = ImageStreamListener(_onImage, onError: (_, __) {});

  void _onImage(ImageInfo info, bool _) {
    final sharp = info.image.width >= widget.minPixels && info.image.height >= widget.minPixels;
    setState(() {
      _image?.dispose();
      _image = sharp ? info : null;
    });
    if (!sharp) info.dispose();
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
      return RawImage(image: image.image, fit: BoxFit.cover, alignment: const Alignment(0, -0.3), filterQuality: FilterQuality.medium);
    }
    return ColoredBox(
      color: SparseProfileView.night,
      child: Center(
        child: Text(
          widget.initials,
          textScaler: TextScaler.noScaling,
          style: TextStyle(fontFamily: 'Syne', fontSize: widget.initialsSize, fontWeight: FontWeight.w600, color: Colors.white),
        ),
      ),
    );
  }
}
