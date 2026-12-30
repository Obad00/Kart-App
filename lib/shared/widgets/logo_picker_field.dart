import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/kart_tokens.dart';
import '../utils/crop_image.dart';
import '../../shared/widgets/glass_sheet.dart';
import '../../core/ui/feedback/feedback_overlay.dart';
import '../../core/theme/kart_type.dart';

/// Choix proposé après la sélection d'un logo.
enum _LogoMode {
  /// Logo gardé en entier (le serveur retire les marges vides).
  fit,

  /// Recadrage libre par l'utilisateur.
  crop,
}

class LogoPickerField extends StatefulWidget {
  final String label;
  final String title;
  final String? initialUrl;
  final ValueChanged<String?> onLogoChanged;

  const LogoPickerField({
    super.key,
    required this.label,
    this.title = 'Logo de l\'entreprise',
    this.initialUrl,
    required this.onLogoChanged,
  });

  @override
  State<LogoPickerField> createState() => _LogoPickerFieldState();
}

class _LogoPickerFieldState extends State<LogoPickerField> {
  File? _selectedImage;
  String? _imageUrl;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _imageUrl = widget.initialUrl;
  }

  Future<void> _pickImage() async {
    HapticFeedback.lightImpact();

    // Afficher un bottom sheet pour choisir la source
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => GlassSheet(child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Text(
                'Choisir une image',
                style: TextStyle(
                  fontFamily: KartType.titles,
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: KartType.sectionTitle,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildSourceOption(
                    icon: Icons.photo_library_outlined,
                    label: 'Galerie',
                    onTap: () {
                      Navigator.pop(context);
                      _pickFromSource(ImageSource.gallery);
                    },
                  ),
                  _buildSourceOption(
                    icon: Icons.camera_alt_outlined,
                    label: 'Camera',
                    onTap: () {
                      Navigator.pop(context);
                      _pickFromSource(ImageSource.camera);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      )),
    );
  }

  Widget _buildSourceOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        decoration: BoxDecoration(
          color: colors.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.onSurface.withValues(alpha: 0.1)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF2563EB).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: const Color(0xFF3B82F6), size: 32),
            ),
            const SizedBox(height: 12),
            Text(
              label,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: KartType.body,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickFromSource(ImageSource source) async {
    try {
      // Pas de imageQuality : il recompresserait un PNG détouré en JPEG et
      // lui ferait perdre sa transparence. Le serveur réduit à 1024 px.
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (pickedFile == null || !mounted) return;

      // Un logo n'est plus forcé dans un carré (un logo horizontal y était
      // coupé) : par défaut il est gardé en entier, et le recadrage libre
      // reste possible pour qui veut couper des marges.
      final mode = await _chooseLogoMode(pickedFile.path);
      if (mode == null || !mounted) return;

      String path = pickedFile.path;
      if (mode == _LogoMode.crop) {
        final cropped = await cropLogoImage(context, pickedFile.path);
        if (cropped == null || !mounted) return;
        path = cropped.path;
      }

      final file = File(path);
      if (await file.exists()) {
        setState(() {
          _selectedImage = file;
          _imageUrl = null;
        });
        widget.onLogoChanged(path);
        HapticFeedback.mediumImpact();
      } else {
        throw Exception('Fichier introuvable');
      }
    } catch (e) {
      debugPrint('Erreur image picker: $e');
      if (mounted) {
        FeedbackOverlay.showError(context, title: 'Logo non envoyé', subtitle: e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  /// « Ajuster » (logo entier, par défaut) ou « Recadrer » (ratio libre).
  /// null si la feuille est fermée sans choisir : rien n'est modifié.
  Future<_LogoMode?> _chooseLogoMode(String path) {
    return showModalBottomSheet<_LogoMode>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final colors = Theme.of(sheetContext).colorScheme;
        return GlassSheet(child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: colors.onSurface.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  'Votre logo',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: KartType.titles,
                    color: colors.onSurface,
                    fontSize: KartType.sectionTitle,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                // Aperçu entier, tel qu'il sera gardé avec « Ajuster ».
                Container(
                  height: 120,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _previewBackground,
                    borderRadius: BorderRadius.circular(12),
                    // Sans elle, le blanc cassé se confond avec la feuille
                    // en thème clair.
                    border: Border.all(
                      color: KartTokens.of(sheetContext).softBorder,
                    ),
                  ),
                  child: Image.file(File(path), fit: BoxFit.contain),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () =>
                      Navigator.pop(sheetContext, _LogoMode.fit),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Ajuster',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: KartType.body),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Le logo est gardé en entier, sans être coupé.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.onSurface.withValues(alpha: 0.65),
                    fontSize: KartType.label,
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton(
                  onPressed: () =>
                      Navigator.pop(sheetContext, _LogoMode.crop),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.onSurface,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: BorderSide(
                      color: colors.onSurface.withValues(alpha: 0.2),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Recadrer',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: KartType.body),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Pour couper des marges ou choisir une zone.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.onSurface.withValues(alpha: 0.65),
                    fontSize: KartType.label,
                  ),
                ),
              ],
            ),
          ),
        ));
      },
    );
  }

  /// Fond clair derrière un logo affiché en entier (`BoxFit.contain`) : la
  /// plupart des logos sont dessinés pour un fond blanc.
  static const Color _previewBackground = Color(0xFFF7F5F0);

  void _removeImage() {
    HapticFeedback.lightImpact();
    setState(() {
      _selectedImage = null;
      _imageUrl = null;
    });
    widget.onLogoChanged(null);
  }

  Widget _buildPreview() {
    if (_selectedImage != null) {
      return Container(
        width: 100,
        height: 100,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: _previewBackground,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: KartTokens.of(context).softBorder),
        ),
        // Logo entier, jamais coupé.
        child: Image.file(_selectedImage!, fit: BoxFit.contain),
      );
    } else if (_imageUrl != null && _imageUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Image.network(
          _imageUrl!,
          width: 100,
          height: 100,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stack) => _buildPlaceholder(),
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return _buildLoading();
          },
        ),
      );
    }
    return _buildPlaceholder();
  }

  Widget _buildPlaceholder() {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 100,
      height: 100,
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colors.onSurface.withValues(alpha: 0.1),
          width: 2,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.add_photo_alternate_outlined,
            size: 32,
            color: colors.onSurface.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 4),
          Text(
            'Logo',
            style: TextStyle(
              color: colors.onSurface.withValues(alpha: 0.65),
              fontSize: KartType.label,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoading() {
    return Container(
      width: 100,
      height: 100,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2,
          ),
        ),
      ),
    );
  }

  bool get _hasImage =>
      _selectedImage != null || (_imageUrl != null && _imageUrl!.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Label
        Text(
          widget.label,
          style: TextStyle(
            color: colors.onSurface.withValues(alpha: 0.65),
            fontSize: KartType.secondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 12),

        // Container principal
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colors.onSurface.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: colors.onSurface.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            children: [
              // Aperçu du logo
              GestureDetector(
                onTap: _pickImage,
                child: _buildPreview(),
              ),

              const SizedBox(width: 20),

              // Actions
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: TextStyle(
                        fontFamily: KartType.titles,
                        color: colors.onSurface,
                        fontSize: KartType.cardTitle,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _hasImage
                          ? 'Appuyez pour modifier'
                          : 'Format PNG ou JPG recommandé',
                      style: TextStyle(
                        color: colors.onSurface.withValues(alpha: 0.65),
                        fontSize: KartType.label,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Boutons
                    Row(
                      children: [
                        // Bouton sélectionner
                        Expanded(
                          child: GestureDetector(
                            onTap: _pickImage,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF2563EB),
                                    Color(0xFF3B82F6),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.upload_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _hasImage ? 'Modifier' : 'Choisir',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: KartType.secondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Bouton supprimer
                        if (_hasImage) ...[
                          const SizedBox(width: 10),
                          GestureDetector(
                            onTap: _removeImage,
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.red.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Colors.red.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: Colors.red[400],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
