import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/theme/kart_tokens.dart';
import '../services/event_space_service.dart';

/// Image protégée de l'espace (photo d'intervenant, logo, page du
/// programme) : lue avec le jeton, jamais par une URL publique.
class SpaceImage extends StatefulWidget {
  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final IconData placeholderIcon;

  const SpaceImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
    this.placeholderIcon = Icons.image_outlined,
  });

  @override
  State<SpaceImage> createState() => _SpaceImageState();
}

class _SpaceImageState extends State<SpaceImage> {
  late Future<Uint8List> _future = EventSpaceService().bytes(widget.url);

  @override
  void didUpdateWidget(covariant SpaceImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _future = EventSpaceService().bytes(widget.url);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    final placeholder = Container(
      width: widget.width,
      height: widget.height,
      color: tokens.softFill,
      alignment: Alignment.center,
      child: Icon(widget.placeholderIcon, color: tokens.textSecondary, size: 20),
    );
    final child = FutureBuilder<Uint8List>(
      future: _future,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) return placeholder;
        return Image.memory(
          snapshot.data!,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => placeholder,
        );
      },
    );
    return widget.borderRadius == null ? child : ClipRRect(borderRadius: widget.borderRadius!, child: child);
  }
}
