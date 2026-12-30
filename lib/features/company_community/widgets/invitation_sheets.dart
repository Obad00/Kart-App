import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../../../shared/widgets/glass_dialog.dart';
import '../../../shared/widgets/glass_sheet.dart';
import '../models/event_invitation.dart';
import '../services/event_invitations_service.dart';
import '../utils/phone_display.dart';
import 'invitation_category_field.dart';
import '../../../core/theme/kart_type.dart';

const _themeBlue = Color(0xFF3B82F6);

/// Ajout ([invitation] null) ou modification d'un invité.
typedef InvitationFormResult = ({bool changed, EventInvitation? created});

Future<InvitationFormResult> showInvitationFormSheet(
  BuildContext context, {
  required EventInvitationsService service,
  required int eventId,
  EventInvitation? invitation,
  Future<XFile?> Function()? pickPhoto,
  bool hasStands = true,
}) async {
  final result = await showModalBottomSheet<InvitationFormResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _InvitationFormSheet(
        service: service,
        eventId: eventId,
        invitation: invitation,
        pickPhoto: pickPhoto,
        hasStands: hasStands),
  );
  return result ?? (changed: false, created: null);
}

class _InvitationFormSheet extends StatefulWidget {
  final EventInvitationsService service;
  final int eventId;
  final EventInvitation? invitation;
  final Future<XFile?> Function()? pickPhoto;

  /// Option « stands » de l'événement : décochée, pas de champ Stand.
  final bool hasStands;

  const _InvitationFormSheet(
      {required this.service,
      required this.eventId,
      this.invitation,
      this.pickPhoto,
      this.hasStands = true});

  @override
  State<_InvitationFormSheet> createState() => _InvitationFormSheetState();
}

class _InvitationFormSheetState extends State<_InvitationFormSheet> {
  late final _name = TextEditingController(text: widget.invitation?.name);
  late final _phone = TextEditingController(text: widget.invitation?.phone);
  late final _email = TextEditingController(text: widget.invitation?.email);
  late final _category =
      TextEditingController(text: widget.invitation?.category);
  late final _stand =
      TextEditingController(text: widget.invitation?.standNumber);
  late final _guestTitle =
      TextEditingController(text: widget.invitation?.guestTitle);
  late final _honorMessage =
      TextEditingController(text: widget.invitation?.honorMessage);
  late String _type = widget.invitation?.type ?? 'standard';
  late String _civility = widget.invitation?.civility ?? 'Mme';
  Map<String, String> _honorDefaults = {};
  String _oldCivilityDefault = '';
  bool _saving = false;
  Uint8List? _photoBytes;
  String? _photoName;
  bool _removePhoto = false;
  bool get _editing => widget.invitation != null;
  bool get _isHonor => _type == 'honneur';
  bool get _canSubmit =>
      _name.text.trim().isNotEmpty &&
      (_isHonor || _phone.text.trim().isNotEmpty);
  ImageProvider? get _photoImage {
    if (_photoBytes != null) return MemoryImage(_photoBytes!);
    final url = widget.invitation?.photoUrl;
    return !_removePhoto && url != null ? NetworkImage(url) : null;
  }

  @override
  void initState() {
    super.initState();
    _loadHonorDefaults();
  }

  Future<void> _loadHonorDefaults() async {
    try {
      final defaults =
          await widget.service.honorDefaultMessages(widget.eventId);
      if (!mounted) return;
      setState(() {
        _honorDefaults = defaults;
        if (_honorMessage.text.trim().isEmpty) {
          _honorMessage.text = defaults[_civility] ?? '';
        }
        _oldCivilityDefault = defaults[_civility] ?? '';
      });
    } catch (e) {
      if (!mounted) return;
      FeedbackOverlay.showError(context,
          title: 'Message indisponible',
          subtitle: EventInvitationsService.errorMessage(e));
    }
  }

  void _changeCivility(String? value) {
    if (value == null) return;
    setState(() {
      if (_honorMessage.text.trim().isEmpty ||
          _honorMessage.text == _oldCivilityDefault) {
        _honorMessage.text = _honorDefaults[value] ?? '';
      }
      _civility = value;
      _oldCivilityDefault = _honorDefaults[value] ?? '';
    });
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _phone,
      _email,
      _category,
      _stand,
      _guestTitle,
      _honorMessage
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _clean(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _pickPhoto() async {
    try {
      final file = await (widget.pickPhoto?.call() ??
          ImagePicker().pickImage(source: ImageSource.gallery));
      if (file == null || !mounted) return;
      final extension = file.name.split('.').last.toLowerCase();
      if (!['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
        FeedbackOverlay.showError(context,
            title: 'Format non pris en charge',
            subtitle: 'Choisissez une image JPG, PNG ou WebP.');
        return;
      }
      if (await file.length() > 5 * 1024 * 1024) {
        if (!mounted) return;
        FeedbackOverlay.showError(context,
            title: 'Photo trop volumineuse',
            subtitle: 'La photo ne doit pas dépasser 5 Mo.');
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photoBytes = bytes;
        _photoName = file.name;
        _removePhoto = false;
      });
    } catch (e) {
      if (!mounted) return;
      FeedbackOverlay.showError(context,
          title: 'Photo inaccessible',
          subtitle: 'Impossible de lire la photo sélectionnée.');
    }
  }

  Future<void> _submit() async {
    if (!_canSubmit || _saving) return;
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    try {
      EventInvitation saved;
      if (_isHonor && _editing) {
        saved = await widget.service.updateHonor(
            widget.eventId, widget.invitation!.id,
            civility: _civility,
            name: _name.text.trim(),
            phone: _clean(_phone),
            guestTitle: _clean(_guestTitle),
            honorMessage: _honorMessage.text.trim());
      } else if (_isHonor) {
        saved = await widget.service.createHonor(widget.eventId,
            civility: _civility,
            name: _name.text.trim(),
            phone: _clean(_phone),
            guestTitle: _clean(_guestTitle),
            honorMessage: _honorMessage.text.trim());
      } else {
        // Catégorie nouvelle : créée seulement après confirmation.
        saved = await EventInvitationsService.withCategoryConfirmation(
          (create) => _editing
              ? widget.service.update(widget.eventId, widget.invitation!.id,
                  name: _name.text.trim(),
                  phone: _phone.text.trim(),
                  email: _clean(_email),
                  category: _clean(_category),
                  standNumber: widget.hasStands ? _clean(_stand) : null,
                  createMissingCategories: create)
              : widget.service.create(widget.eventId,
                  name: _name.text.trim(),
                  phone: _phone.text.trim(),
                  email: _clean(_email),
                  category: _clean(_category),
                  standNumber: widget.hasStands ? _clean(_stand) : null,
                  createMissingCategories: create),
          (names) => InvitationCategoryField.confirmCreate(context, names),
        );
      }
      if (!mounted) return;
      if (!_editing && _isHonor && !saved.createdNow) {
        navigator.pop((changed: true, created: saved));
        return;
      }
      try {
        if (_isHonor && _photoBytes != null) {
          final url = await widget.service
              .uploadPhoto(widget.eventId, saved.id, _photoBytes!, _photoName!);
          saved = saved.withPhotoUrl(url);
        } else if (_isHonor && _removePhoto) {
          await widget.service.removePhoto(widget.eventId, saved.id);
          saved = saved.withPhotoUrl(null);
        }
      } catch (e) {
        if (!mounted) return;
        FeedbackOverlay.showError(context,
            title: _editing ? 'Invité enregistré' : 'Invitation créée',
            subtitle:
                'La photo n’a pas pu être enregistrée. Modifiez l’invitation pour réessayer. ${EventInvitationsService.errorMessage(e)}');
        navigator.pop((changed: true, created: null));
        return;
      }
      if (!mounted) return;
      FeedbackOverlay.showSuccess(
        context,
        title: _editing ? 'Invité modifié' : 'Invité ajouté',
        subtitle: _editing
            ? '${_name.text.trim()} a été mis(e) à jour.'
            : '${_name.text.trim()} est dans la liste, prêt(e) à recevoir son invitation.',
      );
      navigator.pop((changed: true, created: _editing ? null : saved));
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      FeedbackOverlay.showError(context,
          title: 'Erreur', subtitle: EventInvitationsService.errorMessage(e));
    }
  }

  Future<void> _delete() async {
    final invitation = widget.invitation!;
    final confirmed = await GlassDialog.confirm(
      context,
      title: 'Retirer de la liste ?',
      message:
          '${invitation.name} ne fera plus partie des invités. Son lien d\'invitation ne fonctionnera plus.',
      confirmLabel: 'Retirer',
    );
    if (!confirmed || !mounted) return;
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    try {
      await widget.service.delete(widget.eventId, invitation.id);
      if (!mounted) return;
      FeedbackOverlay.showSuccess(context,
          title: 'Invité retiré',
          subtitle: '${invitation.name} a été retiré(e) de la liste.');
      navigator.pop((changed: true, created: null));
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      FeedbackOverlay.showError(context,
          title: 'Erreur', subtitle: EventInvitationsService.errorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return GlassSheet(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 24,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              Text(
                _editing ? "Modifier l'invité" : 'Ajouter un invité',
                style: TextStyle(
                    fontFamily: KartType.titles,
                    fontSize: KartType.sectionTitle,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface),
              ),
              const SizedBox(height: 4),
              Text(
                _isHonor
                    ? 'Le téléphone est facultatif. Sans numéro, le lien pourra être copié.'
                    : 'Sans indicatif, le numéro est considéré comme sénégalais (+221).',
                style: TextStyle(
                    fontSize: KartType.secondary,
                    color: colors.onSurface.withValues(alpha: 0.55)),
              ),
              const SizedBox(height: 20),
              if (!_editing) ...[
                DropdownButtonFormField<String>(
                  initialValue: _type,
                  decoration: _decoration('Type d’invitation', colors),
                  dropdownColor: colors.surface,
                  items: const [
                    DropdownMenuItem(
                        value: 'standard', child: Text('Invitation classique')),
                    DropdownMenuItem(
                        value: 'honneur', child: Text('Invitation d’honneur')),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _type = value ?? 'standard'),
                ),
                const SizedBox(height: 12),
              ] else if (_isHonor) ...[
                Text('Invitation d’honneur',
                    style: TextStyle(
                        color: Colors.amber.shade700,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
              ],
              _field(_name, 'Nom complet', colors),
              const SizedBox(height: 12),
              _field(
                  _phone,
                  _isHonor
                      ? 'Téléphone WhatsApp (facultatif)'
                      : 'Téléphone WhatsApp',
                  colors,
                  keyboardType: TextInputType.phone),
              if (_isHonor) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _civility,
                  decoration: _decoration('Civilité', colors),
                  dropdownColor: colors.surface,
                  items: const [
                    DropdownMenuItem(value: 'Mme', child: Text('Mme')),
                    DropdownMenuItem(value: 'M.', child: Text('M.')),
                  ],
                  onChanged: _saving ? null : _changeCivility,
                ),
                const SizedBox(height: 12),
                _field(_guestTitle, 'Fonction ou titre (facultatif)', colors),
                const SizedBox(height: 12),
                TextField(
                  controller: _honorMessage,
                  minLines: 4,
                  maxLines: 7,
                  maxLength: 2000,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(color: colors.onSurface, fontSize: KartType.body),
                  decoration:
                      _decoration('Message protocolaire', colors).copyWith(
                    helperText:
                        'Proposition KART modifiable ; affichée sur la page et dans WhatsApp.',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: colors.onSurface.withValues(alpha: 0.08),
                      foregroundImage: _photoImage,
                      onForegroundImageError:
                          _photoImage == null ? null : (_, __) {},
                      child: const Icon(Icons.person_outline),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: _saving ? null : _pickPhoto,
                            child: Text(_photoBytes != null ||
                                    (!_removePhoto &&
                                        widget.invitation?.photoUrl != null)
                                ? 'Remplacer'
                                : 'Ajouter une photo'),
                          ),
                          if (_photoBytes != null ||
                              (!_removePhoto &&
                                  widget.invitation?.photoUrl != null))
                            TextButton(
                              onPressed: _saving
                                  ? null
                                  : () => setState(() {
                                        _photoBytes = null;
                                        _photoName = null;
                                        _removePhoto =
                                            widget.invitation?.photoUrl != null;
                                      }),
                              child: const Text('Retirer'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text('JPG, PNG ou WebP · 5 Mo maximum',
                    style: TextStyle(
                        fontSize: KartType.label,
                        color: colors.onSurface.withValues(alpha: 0.6))),
              ],
              const SizedBox(height: 12),
              if (!_isHonor) ...[
                _field(_email, 'Email (facultatif)', colors,
                    keyboardType: TextInputType.emailAddress),
                const SizedBox(height: 12),
                InvitationCategoryField(
                  controller: _category,
                  service: widget.service,
                  eventId: widget.eventId,
                ),
                if (widget.hasStands) ...[
                const SizedBox(height: 12),
                _field(
                  _stand,
                  'Numéro de stand (facultatif)',
                  colors,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                ),
                const SizedBox(height: 4),
                Text(
                  'Un numéro de stand place l’invité dans votre catégorie d’exposants (à créer dans les catégories si besoin).',
                  style: TextStyle(
                    color: colors.onSurface.withValues(alpha: 0.6),
                    fontSize: KartType.label,
                  ),
                ),
                ],
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: KartTokens.fillBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _canSubmit && !_saving ? _submit : null,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : Text(
                          _editing
                              ? 'Enregistrer'
                              : (_phone.text.trim().isEmpty
                                  ? 'Ajouter'
                                  : 'Ajouter et ouvrir WhatsApp'),
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
              if (_editing) ...[
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: _saving ? null : _delete,
                    child: const Text('Retirer de la liste',
                        style: TextStyle(
                            color: Colors.redAccent,
                            fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // Même champ que « Ajouter un contact » (fond léger, bordure bleue au focus).
  Widget _field(
      TextEditingController controller, String label, ColorScheme colors,
      {TextInputType? keyboardType,
      List<TextInputFormatter>? inputFormatters}) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      onChanged: (_) => setState(() {}),
      style: TextStyle(color: colors.onSurface, fontSize: KartType.body),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: colors.onSurface.withValues(alpha: 0.5)),
        filled: true,
        fillColor: colors.onSurface.withValues(alpha: 0.05),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _themeBlue, width: 1.5),
        ),
      ),
    );
  }

  InputDecoration _decoration(String label, ColorScheme colors) =>
      InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: colors.onSurface.withValues(alpha: 0.5)),
        filled: true,
        fillColor: colors.onSurface.withValues(alpha: 0.05),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _themeBlue, width: 1.5),
        ),
      );
}

/// Rapport d'ajout depuis les contacts : ajoutés, déjà invités, invalides.
Future<void> showInvitationReportSheet(
    BuildContext context, InvitationReport report) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _InvitationReportSheet(report: report),
  );
}

class _InvitationReportSheet extends StatelessWidget {
  final InvitationReport report;

  const _InvitationReportSheet({required this.report});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green = isDark ? const Color(0xFF34D399) : const Color(0xFF047857);
    final red = isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return GlassSheet(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            20, 24, 20, bottomInset > 24 ? bottomInset : 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            Text(
              report.created > 0 ? 'Invités ajoutés' : 'Aucun invité ajouté',
              style: TextStyle(
                  fontFamily: KartType.titles,
                  fontSize: KartType.sectionTitle,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurface),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                    child: _ReportCount(
                        value: report.created,
                        label: 'ajouté(s)',
                        color: green)),
                const SizedBox(width: 10),
                Expanded(
                    child: _ReportCount(
                        value: report.duplicates,
                        label: 'déjà invité(s)',
                        color: colors.onSurface)),
                const SizedBox(width: 10),
                Expanded(
                    child: _ReportCount(
                        value: report.invalid.length,
                        label: 'numéro(s) invalide(s)',
                        color:
                            report.invalid.isEmpty ? colors.onSurface : red)),
              ],
            ),
            if (report.invalid.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text('Non ajoutés',
                  style: TextStyle(
                      fontSize: KartType.label,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface.withValues(alpha: 0.6))),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final row in report.invalid)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(row.name.isEmpty ? 'Sans nom' : row.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontFamily: KartType.titles,
                                          fontSize: KartType.cardTitle,
                                          fontWeight: FontWeight.w600,
                                          color: colors.onSurface)),
                                  if (report
                                          .phonesByLine[row.line]?.isNotEmpty ??
                                      false)
                                    Text(
                                        formatPhoneForDisplay(
                                            report.phonesByLine[row.line]!),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontSize: KartType.label,
                                            color: colors.onSurface
                                                .withValues(alpha: 0.5))),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(row.reason,
                                style: TextStyle(
                                    fontSize: KartType.secondary,
                                    color: colors.onSurface
                                        .withValues(alpha: 0.55))),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: KartTokens.fillBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Terminé',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportCount extends StatelessWidget {
  final int value;
  final String label;
  final Color color;

  const _ReportCount(
      {required this.value, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.06)),
      ),
      child: Column(
        children: [
          Text('$value',
              style: TextStyle(
                  fontSize: KartType.tabTitle,
                  fontWeight: FontWeight.w600,
                  color: color)),
          const SizedBox(height: 2),
          Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: KartType.label,
                  color: colors.onSurface.withValues(alpha: 0.55))),
        ],
      ),
    );
  }
}

/// Poignée des feuilles (même trait que « Ajouter un contact »).
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        width: 40,
        height: 4,
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: colors.onSurface.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}
