import 'package:flutter/material.dart';
import 'package:phone_form_field/phone_form_field.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

import '../../../core/theme/kart_tokens.dart';
import '../models/nfc_order_failure.dart';
import 'nfc_card_widgets.dart';
import '../../../shared/widgets/glass_sheet.dart';
import '../../../core/theme/kart_type.dart';

/// Formulaire de commande d'une carte NFC : téléphone, adresse de
/// livraison, notes. Aucun prix ni paiement dans l'app — KART recontacte
/// l'utilisateur. Une carte par commande ; pour en vouloir plusieurs, on
/// passe par le support.
///
/// [onSubmit] renvoie l'échec à afficher (sous les champs concernés ou
/// au-dessus du bouton), ou null en cas de succès (la feuille se ferme alors
/// en renvoyant true).
class NfcOrderSheet extends StatefulWidget {
  final String? initialPhone;
  final Future<NfcOrderFailure?> Function({
    required String phone,
    required String address,
    String? notes,
  }) onSubmit;

  /// Ouvre le support WhatsApp ; null si aucun numéro n'est configuré (le
  /// lien « Besoin de plusieurs cartes ? » est alors masqué).
  final VoidCallback? onContactSupport;

  const NfcOrderSheet({
    super.key,
    required this.onSubmit,
    this.initialPhone,
    this.onContactSupport,
  });

  static Future<bool?> show(
    BuildContext context, {
    required Future<NfcOrderFailure?> Function({
      required String phone,
      required String address,
      String? notes,
    }) onSubmit,
    String? initialPhone,
    VoidCallback? onContactSupport,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GlassSheet(
          child: NfcOrderSheet(
        onSubmit: onSubmit,
        initialPhone: initialPhone,
        onContactSupport: onContactSupport,
      )),
    );
  }

  @override
  State<NfcOrderSheet> createState() => _NfcOrderSheetState();
}

class _NfcOrderSheetState extends State<NfcOrderSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _phone = PhoneController(initialValue: _initialPhone());
  final _address = TextEditingController();
  final _notes = TextEditingController();
  bool _busy = false;
  String? _error;

  /// Erreurs 422 du serveur par champ, effacées dès que le champ change.
  Map<String, String> _fieldErrors = {};

  PhoneNumber _initialPhone() {
    const defaultCountry = IsoCode.SN;
    final initialPhone = widget.initialPhone?.trim();
    if (initialPhone == null || initialPhone.isEmpty) {
      return const PhoneNumber(isoCode: defaultCountry, nsn: '');
    }

    try {
      return PhoneNumber.parse(
        initialPhone,
        destinationCountry: defaultCountry,
      );
    } on PhoneNumberException {
      return const PhoneNumber(isoCode: defaultCountry, nsn: '');
    }
  }

  @override
  void dispose() {
    _phone.dispose();
    _address.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    _fieldErrors = {};
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    final failure = await widget.onSubmit(
      phone: _phone.value.international,
      address: _address.text.trim(),
      notes: _notes.text.trim(),
    );
    if (!mounted) return;

    if (failure == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _error = failure.message;
        _fieldErrors = Map.of(failure.fieldErrors);
      });
      _formKey.currentState!.validate();
    }
  }

  InputDecoration _decoration(KartTokens t, String label, IconData icon) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color),
        );

    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: t.textSecondary),
      prefixIcon: Icon(icon, color: t.textSecondary),
      filled: true,
      fillColor: t.softFill,
      border: border(t.softBorder),
      enabledBorder: border(t.softBorder),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = KartTokens.of(context);
    final fieldStyle = TextStyle(color: t.textPrimary, fontSize: KartType.body);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Commander ma carte',
                  style: TextStyle(
                    fontFamily: KartType.titles,
                    color: t.textPrimary,
                    fontSize: KartType.sectionTitle,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Choisissez le pays et saisissez votre numéro. Nous vous contacterons pour la livraison.',
                  style: TextStyle(color: t.textSecondary, fontSize: KartType.secondary),
                ),
                const SizedBox(height: 16),
                PhoneFormField(
                  key: const ValueKey('nfc-order-phone'),
                  controller: _phone,
                  style: fieldStyle,
                  decoration: _decoration(t, 'Téléphone', Icons.phone_outlined)
                      .copyWith(counterText: ''),
                  shouldLimitLengthByCountry: true,
                  onChanged: (_) =>
                      _fieldErrors.remove(NfcOrderFailure.phoneField),
                  validator: PhoneValidator.compose([
                    PhoneValidator.required(
                      context,
                      errorText: 'Indiquez un numéro où vous joindre.',
                    ),
                    PhoneValidator.valid(
                      context,
                      errorText:
                          'Ce numéro semble invalide. Vérifiez le pays et le numéro.',
                    ),
                    (_) => _fieldErrors[NfcOrderFailure.phoneField],
                  ]),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _address,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  onChanged: (_) =>
                      _fieldErrors.remove(NfcOrderFailure.addressField),
                  maxLength: 500,
                  minLines: 2,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  style: fieldStyle,
                  decoration: _decoration(
                    t,
                    'Adresse de livraison',
                    Icons.location_on_outlined,
                  ).copyWith(counterText: ''),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? "Indiquez l'adresse de livraison."
                      : _fieldErrors[NfcOrderFailure.addressField],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notes,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  onChanged: (_) =>
                      _fieldErrors.remove(NfcOrderFailure.notesField),
                  validator: (_) => _fieldErrors[NfcOrderFailure.notesField],
                  maxLength: 1000,
                  minLines: 1,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  style: fieldStyle,
                  decoration: _decoration(
                    t,
                    'Notes (facultatif)',
                    Icons.notes_rounded,
                  ).copyWith(counterText: ''),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(color: t.negative, fontSize: KartType.secondary),
                  ),
                ],
                const SizedBox(height: 16),
                NfcPrimaryButton(
                  label: 'Envoyer ma commande',
                  busy: _busy,
                  onPressed: _submit,
                ),
                if (widget.onContactSupport != null) ...[
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton(
                      onPressed: widget.onContactSupport,
                      style: TextButton.styleFrom(
                        foregroundColor: t.textSecondary,
                      ),
                      child: const Text(
                        'Besoin de plusieurs cartes ? Contactez-nous',
                        style: TextStyle(fontSize: KartType.secondary),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
