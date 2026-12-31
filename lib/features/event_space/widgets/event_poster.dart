import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../shared/widgets/photo_viewer.dart';

/// Couleurs des bords haut et bas d'une affiche.
@immutable
class PosterTones {
  final Color top;
  final Color bottom;

  const PosterTones(this.top, this.bottom);

  /// Événement sans affiche.
  static const none = PosterTones(KartTokens.night, KartTokens.night);

  static Future<PosterTones?> of(ui.Image image) async {
    const width = 64;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..drawColor(Colors.white, BlendMode.src);
    final source = Size(image.width.toDouble(), image.height.toDouble());
    final strip = math.max(1.0, source.height * 0.01);
    for (final (i, y) in [0.0, source.height - strip].indexed) {
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, y, source.width, strip),
        Rect.fromLTWH(0, i.toDouble(), width.toDouble(), 1),
        Paint()..filterQuality = FilterQuality.none,
      );
    }
    final picture = recorder.endRecording();
    ui.Image? small;
    try {
      small = await picture.toImage(width, 2);
      final bytes = await small.toByteData();
      if (bytes == null) return null;
      return PosterTones(dominant(bytes, 0, width), dominant(bytes, width, width));
    } finally {
      small?.dispose();
      picture.dispose();
    }
  }

  /// Couleur la plus présente : un texte ou un logo près du bord ne la change
  /// pas, ce qu'une simple moyenne ferait.
  @visibleForTesting
  static Color dominant(ByteData rgba, int from, int count) {
    final groups = <int, List<int>>{};
    for (var i = from; i < from + count; i++) {
      final r = rgba.getUint8(i * 4), g = rgba.getUint8(i * 4 + 1), b = rgba.getUint8(i * 4 + 2);
      final sum = groups.putIfAbsent((r >> 5) << 6 | (g >> 5) << 3 | b >> 5, () => [0, 0, 0, 0]);
      sum[0] += r;
      sum[1] += g;
      sum[2] += b;
      sum[3]++;
    }
    final best = groups.values.reduce((a, b) => b[3] > a[3] ? b : a);
    return Color.fromARGB(255, best[0] ~/ best[3], best[1] ~/ best[3], best[2] ~/ best[3]);
  }
}

/// Affiche d'un bord à l'autre de l'écran, et la feuille posée dessous.
///
/// Affiche horizontale : entière, la feuille commence à son bord bas. Affiche
/// verticale : alignée en haut, [maxHeightShare] de l'écran au plus, son bas
/// passe sous la feuille ; un appui l'ouvre en entier. Sans affiche : aplat
/// bleu nuit avec le logo de l'organisateur, sinon une icône.
class EventPoster extends StatefulWidget {
  static const maxHeightShare = 0.5;

  /// Coins arrondis de la feuille.
  static const corner = 28.0;

  final String? imageUrl;
  final String? logoUrl;
  final Widget sheet;

  /// Couleurs des bords, dès que l'affiche est chargée ou qu'elle a échoué.
  final ValueChanged<PosterTones>? onTones;

  const EventPoster({super.key, required this.imageUrl, this.logoUrl, required this.sheet, this.onTones});

  @override
  State<EventPoster> createState() => _EventPosterState();
}

class _EventPosterState extends State<EventPoster> {
  ImageStream? _stream;
  ImageInfo? _image;
  PosterTones? _tones;
  bool _failed = false;
  late final _listener = ImageStreamListener(
    (info, _) {
      setState(() {
        _image?.dispose();
        _image = info;
        _failed = false;
      });
      _readTones(info);
    },
    onError: (_, __) {
      if (!mounted || _image != null) return;
      setState(() => _failed = true);
      widget.onTones?.call(PosterTones.none);
    },
  );

  Future<void> _readTones(ImageInfo info) async {
    final copy = info.image.clone();
    try {
      final tones = await PosterTones.of(copy);
      if (tones == null || !mounted || _image != info) return;
      setState(() => _tones = tones);
      widget.onTones?.call(tones);
    } catch (_) {
      // Lecture impossible : la page garde sa couleur neutre.
    } finally {
      copy.dispose();
    }
  }

  void _resolve() {
    final url = widget.imageUrl;
    final stream = url == null ? null : CachedNetworkImageProvider(url).resolve(createLocalImageConfiguration(context));
    if (stream != null && stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = stream?..addListener(_listener);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(EventPoster old) {
    super.didUpdateWidget(old);
    if (old.imageUrl == widget.imageUrl) return;
    _image?.dispose();
    _image = null;
    _tones = null;
    _failed = false;
    _resolve();
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.imageUrl;
    final flat = url == null || _failed;
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      final image = _image?.image;
      var height = flat ? 168.0 : width * 0.6;
      var sheetTop = height;
      if (!flat && image != null) {
        final full = width * image.height / image.width;
        final most = MediaQuery.sizeOf(context).height * EventPoster.maxHeightShare;
        height = math.min(full, most);
        // Coupée : l'affiche continue derrière les coins de la feuille.
        sheetTop = full > most ? most - EventPoster.corner : full;
      }
      final under = flat ? KartTokens.night : _tones?.bottom ?? KartTokens.sheetBlock(context);
      return Stack(
        children: [
          // Un peu plus haut que la feuille : aucun liseré quand la hauteur ne
          // tombe pas sur un pixel entier.
          Positioned(top: sheetTop - 1, left: 0, right: 0, height: EventPoster.corner + 2, child: ColoredBox(color: under)),
          SizedBox(height: height, width: width, child: flat ? _flat() : _poster(url, image)),
          Padding(padding: EdgeInsets.only(top: sheetTop), child: widget.sheet),
        ],
      );
    });
  }

  Widget _poster(String url, ui.Image? image) => Semantics(
        button: true,
        label: "Voir l'affiche en plein écran",
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => PhotoViewer.show(context, url),
          child: image == null
              ? ColoredBox(color: KartTokens.sheetBlock(context))
              // Fond blanc : une affiche transparente n'a pas de couleur à elle.
              : ColoredBox(
                  color: Colors.white,
                  child: RawImage(image: image, fit: BoxFit.fitWidth, alignment: Alignment.topCenter, filterQuality: FilterQuality.medium),
                ),
        ),
      );

  Widget _flat() {
    final logo = widget.logoUrl;
    const icon = Icon(Icons.event_rounded, size: 56, color: Colors.white);
    return Container(
      color: KartTokens.night,
      alignment: Alignment.center,
      padding: const EdgeInsets.only(bottom: 16),
      child: logo == null
          ? icon
          : ClipOval(
              child: Container(
                width: 104,
                height: 104,
                color: Colors.white,
                padding: const EdgeInsets.all(18),
                child: CachedNetworkImage(
                  imageUrl: logo,
                  fit: BoxFit.contain,
                  errorWidget: (_, __, ___) => const Icon(Icons.event_rounded, size: 48, color: KartTokens.night),
                ),
              ),
            ),
    );
  }
}
