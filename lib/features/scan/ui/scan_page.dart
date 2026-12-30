import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../services/event_checkin_service.dart';
import '../services/scan_service.dart';
import '../../card_scanner/ui/card_scanner_screen.dart';
import '../../explore/providers/connection_store.dart';
import '../../digital_card/ui/my_digital_card_page.dart';
import '../../navigation/home_shell.dart';

import 'package:kart_app/core/ui/feedback/feedback_overlay.dart';
import '../../../shared/widgets/glass_sheet.dart';
import '../../../core/theme/kart_type.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

enum ScanMode { qr, myCard, physical }

class _ScanPageState extends State<ScanPage> {
  ScanMode _mode = ScanMode.qr;

  bool _isProcessing = false;

  final ScanService _service = ScanService();
  final EventCheckinService _eventCheckinService = EventCheckinService();
  final MobileScannerController _scannerController = MobileScannerController();

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

void _showComingSoonDialog() {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => GlassSheet(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Container(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.auto_awesome,
            size: 56,
            color: Colors.orange,
          ),
          const SizedBox(height: 16),
          const Text(
            "Fonctionnalité bientôt disponible",
            style: TextStyle(
              fontFamily: KartType.titles,
              color: Colors.white,
              fontSize: KartType.sectionTitle,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            "Le scan des cartes de visite physiques sera disponible dans la prochaine version de KART.",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white70,
              fontSize: KartType.body,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Compris"),
            ),
          ),
        ],
      ),
    ),
    ),
  );
}
  void _onDetect(BarcodeCapture capture) async {
    if (_isProcessing) return;

    if (capture.barcodes.isEmpty) return;

    final rawValue = capture.barcodes.first.rawValue;

    if (rawValue == null) return;

    // QR de check-in d'un événement (.../events/{slug}/checkin) : détecté
    // en premier, distinct du QR d'une carte perso (.../card/{slug}) —
    // même caméra/écran pour les deux, seule l'URL scannée diffère.
    final eventSlug = _extractEventCheckinSlug(rawValue);
    if (eventSlug != null) {
      await _handleEventCheckin(eventSlug);
      return;
    }

    final slug = _extractSlug(rawValue);

    if (slug == null) return;

    setState(() => _isProcessing = true);

    try {
      final result = await _service.scanCard(slug);

      if (!mounted) return;

      final statusCode = result['statusCode'];

      final message = result['message'];

      // Contact créé : demandes, listes et compteur suivent aussitôt.
      ConnectionStore.instance.onContactAdded?.call();
      ConnectionStore.instance.refresh();

      if (statusCode == 201) {
        _showSuccess(message);
        _goToContacts();
      } else if (statusCode == 200) {
        _showInfo(message);
        _goToContacts();
      }
    } on ScanException catch (e) {
      if (mounted) _showError(e.message);
    } catch (_) {
      _showError('Erreur inconnue');
    } finally {
      await Future.delayed(const Duration(milliseconds: 800));

      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  String? _extractSlug(String value) {
    final uri = Uri.tryParse(value);

    if (uri == null) return null;

    return uri.pathSegments.isNotEmpty ? uri.pathSegments.last : null;
  }

  /// Repère un slug d'événement dans .../events/{slug}/checkin — cherche
  /// littéralement "events" suivi de 2 segments (peu importe le préfixe
  /// avant, contrairement à _extractSlug qui prend juste le dernier
  /// segment, insuffisant ici puisque "checkin" serait pris pour le slug).
  String? _extractEventCheckinSlug(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null) return null;

    final segments = uri.pathSegments;
    final eventsIndex = segments.indexOf('events');
    if (eventsIndex < 0 || eventsIndex + 2 >= segments.length) return null;
    if (segments[eventsIndex + 2] != 'checkin') return null;

    return segments[eventsIndex + 1];
  }

  Future<void> _handleEventCheckin(String slug) async {
    setState(() => _isProcessing = true);
    try {
      final result = await _eventCheckinService.checkin(slug);

      if (!mounted) return;

      final eventName =
          (result['event'] as Map?)?['name']?.toString() ?? "l'événement";

      FeedbackOverlay.showSuccess(
        context,
        title: 'Présence enregistrée !',
        subtitle: 'Vous êtes noté·e présent·e à $eventName.',
      );

      await Future.delayed(const Duration(milliseconds: 900));
      if (mounted) Navigator.of(context).pop();
    } on EventCheckinException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError('Erreur inconnue');
    } finally {
      await Future.delayed(const Duration(milliseconds: 800));

      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _showSuccess(String message) {
    FeedbackOverlay.showSuccess(
      context,
      title: message,
      subtitle: 'La carte a été ajoutée à vos contacts',
    );
  }

  void _showInfo(String message) {
    FeedbackOverlay.showInfo(
      context,
      title: message,
      subtitle: 'Ce contact est déjà enregistré',
    );
  }

  void _showError(String message) {
    FeedbackOverlay.showError(context, title: 'Scan impossible', subtitle: message);
  }

  void _goToContacts() async {
    await Future.delayed(const Duration(milliseconds: 900));

    if (!mounted) return;

    // Index 1 : Contacts (Scan n'est plus dans la barre du bas, remplacé
    // par Explorer — la carte se retourne pour scanner).
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const HomeShell(initialIndex: 1),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bgColor = isDark ? Colors.black : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      body: Stack(
        children: [
          /// CAMERA QR
          if (_mode == ScanMode.qr)
            MobileScanner(
              controller: _scannerController,
              onDetect: _onDetect,
            ),

          /// MA CARTE
          if (_mode == ScanMode.myCard)
            const MyDigitalCardPage(minimal: true, embedded: true),

          /// SCAN PHYSIQUE
          if (_mode == ScanMode.physical) const CardScannerScreen(),

          /// FRAME QR
          if (_mode == ScanMode.qr)
            Center(
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: Colors.white,
                    width: 3,
                  ),
                ),
              ),
            ),

          /// HEADER
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                    onPressed: () {
                      Navigator.of(context).pushNamedAndRemoveUntil(
                        '/home',
                        (route) => false,
                        arguments: {'tab': 0},
                      );
                    },
                  ),
                  const Spacer(),
                  if (_mode == ScanMode.qr)
                    ValueListenableBuilder<MobileScannerState>(
                      valueListenable: _scannerController,
                      builder: (context, state, child) {
                        final torchOn = state.torchState == TorchState.on;
                        return IconButton(
                          icon: Icon(
                            torchOn ? Icons.flash_on : Icons.flash_off,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                          onPressed: () => _scannerController.toggleTorch(),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),

          /// TEXT INSTRUCTION
          if (_mode == ScanMode.qr)
            Positioned(
              bottom: MediaQuery.of(context).size.height * 0.18,
              left: 20,
              right: 20,
              child: const Center(
                child: Text(
                  "Scanner un Code QR pour partager votre KART",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: KartType.body,
                  ),
                ),
              ),
            ),

          /// BOTTOM SWITCHER
          Positioned(
            bottom: 40,
            left: 20,
            right: 20,
            child: Container(
              height: 60,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(40),
              ),
              child: Row(
                children: [
                  _button(
                    title: "Scanner",
                    active: _mode == ScanMode.qr,
                    onTap: () {
                      setState(() {
                        _mode = ScanMode.qr;
                      });
                    },
                  ),
                  _button(
                    title: "Ma KART",
                    active: _mode == ScanMode.myCard,
                    onTap: () {
                      setState(() {
                        _mode = ScanMode.myCard;
                      });
                    },
                  ),
                  // _button(
                  //   title: "Carte physique",
                  //   active: _mode == ScanMode.physical,
                  //   onTap: () {
                  //     setState(() {
                  //       _mode = ScanMode.physical;
                  //     });
                  //   },
                  // ),

                  _button(
                    title: "Carte physique",
                    active: false,
                    onTap: () {
                      _showComingSoonDialog();
                    },
                  ),
                ],
              ),
            ),
          ),

          /// LOADING
          if (_isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            )
        ],
      ),
    );
  }

  Widget _button({
    required String title,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Center(
            child: Text(
              title,
              style: TextStyle(
                color: active ? Colors.black : Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
