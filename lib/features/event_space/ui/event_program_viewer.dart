import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../models/event_space_models.dart';
import '../services/event_space_service.dart';

/// « Voir le programme » : catalogue plein écran. PDF affiché page par page
/// (zoom, numéro de page), images avec zoom. Chargement, erreur, réessai ;
/// hors ligne, le cache de l'app (vidé à la déconnexion) ressert le fichier.
class EventProgramViewer extends StatefulWidget {
  final List<SpaceFile> files;
  final int initialIndex;

  const EventProgramViewer({super.key, required this.files, this.initialIndex = 0});

  @override
  State<EventProgramViewer> createState() => _EventProgramViewerState();
}

class _EventProgramViewerState extends State<EventProgramViewer> {
  late int _index = widget.initialIndex.clamp(0, widget.files.length - 1);

  @override
  Widget build(BuildContext context) {
    final file = widget.files[_index];
    final appBar = GlassAppBar(
      title: Text(file.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      bottom: widget.files.length > 1
          ? PreferredSize(
              preferredSize: const Size.fromHeight(48),
              child: SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (var i = 0; i < widget.files.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 8, bottom: 8),
                        child: ChoiceChip(
                          label: Text(widget.files[i].title),
                          selected: i == _index,
                          onSelected: (_) => setState(() => _index = i),
                        ),
                      ),
                  ],
                ),
              ),
            )
          : null,
    );
    final top = appBar.preferredSize.height + MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      extendBodyBehindAppBar: true,
      appBar: appBar,
      body: Padding(
        padding: EdgeInsets.only(top: top),
        child: _FileView(key: ValueKey(file.id), file: file),
      ),
    );
  }
}

class _FileView extends StatefulWidget {
  final SpaceFile file;

  const _FileView({super.key, required this.file});

  @override
  State<_FileView> createState() => _FileViewState();
}

class _FileViewState extends State<_FileView> {
  final _service = EventSpaceService();
  Uint8List? _bytes;
  PdfControllerPinch? _pdf;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pdf?.dispose();
    super.dispose();
  }

  Future<void> _load({bool refresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bytes = await _service.bytes(widget.file.url, refresh: refresh);
      if (!mounted) return;
      _pdf?.dispose();
      _pdf = widget.file.isPdf ? PdfControllerPinch(document: PdfDocument.openData(bytes)) : null;
      setState(() {
        _bytes = bytes;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = getErrorMessage(e, fallback: 'Le programme ne peut pas être affiché. Vérifiez votre connexion.');
        _loading = false;
      });
    }
  }

  Widget _errorView(String message) {
    final tokens = KartTokens.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded, size: 40, color: tokens.textSecondary),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: tokens.textPrimary)),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => _load(refresh: true), child: const Text('Réessayer')),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return _errorView(_error!);

    final pdf = _pdf;
    if (pdf == null) {
      return InteractiveViewer(
        minScale: 1,
        maxScale: 5,
        child: Center(
          child: Image.memory(
            _bytes!,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => _errorView("Cette image ne peut pas être affichée."),
          ),
        ),
      );
    }

    final tokens = KartTokens.of(context);
    return Stack(
      children: [
        PdfViewPinch(
          controller: pdf,
          builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
            options: const DefaultBuilderOptions(),
            documentLoaderBuilder: (_) => const Center(child: CircularProgressIndicator()),
            pageLoaderBuilder: (_) => const Center(child: CircularProgressIndicator()),
            // PDF protégé ou abîmé non détecté à l'envoi : message propre.
            errorBuilder: (_, __) => _errorView("Ce PDF ne peut pas être ouvert (fichier protégé ou abîmé). Demandez une autre version à l'organisateur."),
          ),
        ),
        Positioned(
          bottom: 16 + MediaQuery.of(context).padding.bottom,
          left: 0,
          right: 0,
          child: Center(
            child: PdfPageNumber(
              controller: pdf,
              builder: (_, state, page, pagesCount) => pagesCount == null
                  ? const SizedBox.shrink()
                  : Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(color: tokens.cardBlack.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(20)),
                      child: Text('Page $page / $pagesCount', style: TextStyle(color: tokens.onCard, fontWeight: FontWeight.w700)),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
