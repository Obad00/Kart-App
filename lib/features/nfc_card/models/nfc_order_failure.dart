import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';

/// Échec d'une commande : erreurs de validation (422) à afficher sous leur
/// champ, et/ou message général à afficher au-dessus du bouton.
class NfcOrderFailure {
  static const phoneField = 'delivery_phone';
  static const addressField = 'delivery_address';
  static const notesField = 'notes';

  final String? message;
  final Map<String, String> fieldErrors;

  const NfcOrderFailure({this.message, this.fieldErrors = const {}});

  factory NfcOrderFailure.from(Object error, {required String fallback}) {
    final response = error is DioException ? error.response : null;
    final status = response?.statusCode;

    final data = response?.data;
    if (status == 422 && data is Map && data['errors'] is Map) {
      const known = {phoneField, addressField, notesField};
      final fields = <String, String>{};
      String? message;

      (data['errors'] as Map).forEach((key, value) {
        final first = value is List ? value.firstOrNull : value;
        if (first is! String || first.isEmpty) return;
        if (known.contains(key)) {
          fields[key as String] = first;
        } else {
          message ??= first; // Pas de champ à l'écran pour cette erreur.
        }
      });

      if (fields.isNotEmpty || message != null) {
        return NfcOrderFailure(message: message, fieldErrors: fields);
      }
    }

    return NfcOrderFailure(message: getErrorMessage(error, fallback: fallback));
  }
}
