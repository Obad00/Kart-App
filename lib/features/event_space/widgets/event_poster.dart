import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../shared/widgets/photo_viewer.dart';
import '../models/event_space_models.dart';

/// Affiche entière sur bleu nuit, à sa vraie proportion : toute la largeur,
/// ou toute la hauteur permise pour une affiche verticale. Le bloc a
/// exactement sa hauteur, sans vide au-dessus ni en dessous. Sans affiche :
/// aplat avec le logo de l'organisateur, sinon une icône.
class EventPoster extends StatefulWidget {
  /// Part de l'écran laissée au plus à une affiche verticale.
  static const maxHeightShare = 0.4;

  final SpaceEvent event;

  const EventPoster({super.key, required this.event});

  @override
  State<EventPoster> createState() => _EventPosterState();
}

class _EventPosterState extends State<EventPoster> {
  ImageStream? _stream;
  ImageInfo? _image;
  bool _failed = false;
  late final _listener = ImageStreamListener(
    (info, _) => setState(() {
      _image?.dispose();
      _image = info;
      _failed = false;
    }),
    onError: (_, __) {
      if (mounted) setState(() => _failed = true);
    },
  );

  void _resolve() {
    final url = widget.event.imageUrl;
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
    if (old.event.imageUrl == widget.event.imageUrl) return;
    _image?.dispose();
    _image = null;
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
    final url = widget.event.imageUrl;
    if (url == null || (_failed && _image == null)) return _flat();
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      final image = _image?.image;
      var size = Size(width, width * 0.6);
      if (image != null) {
        final source = Size(image.width.toDouble(), image.height.toDouble());
        final box = Size(width, MediaQuery.sizeOf(context).height * EventPoster.maxHeightShare);
        size = applyBoxFit(BoxFit.contain, source, box).destination;
      }
      return ColoredBox(
        color: KartTokens.night,
        child: Center(
          heightFactor: 1,
          child: Semantics(
            button: true,
            label: "Voir l'affiche en plein écran",
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => PhotoViewer.show(context, url),
              child: SizedBox.fromSize(
                size: size,
                child: image == null ? null : RawImage(image: image, fit: BoxFit.fill, filterQuality: FilterQuality.medium),
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _flat() {
    final logo = widget.event.organizerLogoUrl;
    const icon = Icon(Icons.event_rounded, size: 56, color: Colors.white);
    return Container(
      height: 168,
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
