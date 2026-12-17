import 'package:dio/dio.dart';

/// Message affiché pour toute réponse 5xx.
const serverErrorMessage =
    'Une erreur est survenue, réessayez dans un instant.';

/// Extrait un message d'erreur lisible et en français à partir d'une
/// exception d'appel API, plutôt que d'afficher `e.toString()` (technique,
/// en anglais) ou un message générique qui masque la vraie cause.
///
/// Priorité :
/// 1. Le premier message de validation renvoyé par le backend
///    (`errors: { champ: ["message"] }`, désormais en français grâce à
///    `lang/fr/validation.php`).
/// 2. Le `message` renvoyé par le backend, s'il est explicite (on ignore le
///    message générique Laravel "The given data was invalid.").
/// 3. Un message générique en français selon le type d'erreur réseau/HTTP.
///
/// Le corps d'une réponse 5xx n'est jamais affiché (« Server Error », trace) :
/// voir [serverErrorMessage].
String getErrorMessage(
  Object error, {
  String fallback = 'Une erreur est survenue. Réessayez.',
}) {
  if (error is! DioException) return fallback;

  final statusCode = error.response?.statusCode;
  if (statusCode != null && statusCode >= 500) return serverErrorMessage;

  final data = error.response?.data;

  if (data is Map) {
    final errors = data['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final firstField = errors.values.first;
      if (firstField is List && firstField.isNotEmpty) {
        return firstField.first.toString();
      }
      if (firstField is String && firstField.isNotEmpty) {
        return firstField;
      }
    }

    final message = data['message'];
    if (message is String &&
        message.isNotEmpty &&
        message != 'The given data was invalid.') {
      return message;
    }
  }

  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      return 'La connexion a expiré. Vérifiez votre connexion internet et réessayez.';
    case DioExceptionType.connectionError:
      return 'Impossible de se connecter. Vérifiez votre connexion internet.';
    case DioExceptionType.badCertificate:
      return 'Connexion sécurisée impossible. Réessayez plus tard.';
    case DioExceptionType.cancel:
      return 'Requête annulée.';
    case DioExceptionType.badResponse:
      switch (statusCode) {
        case 401:
          return 'Session expirée, reconnectez-vous.';
        case 403:
          return 'Action non autorisée.';
        case 404:
          return 'Ressource introuvable.';
        case 422:
          return 'Certaines informations sont invalides.';
        default:
          return fallback;
      }
    case DioExceptionType.unknown:
      return fallback;
  }
}

/// Raison d'un échec d'enregistrement, pour un message précis.
enum SaveFailure { offline, sessionExpired, emailNotVerified, refused, server, other }

SaveFailure saveFailureOf(Object error) {
  if (error is! DioException) return SaveFailure.other;
  final status = error.response?.statusCode;
  final data = error.response?.data;
  if (status == null) {
    switch (error.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return SaveFailure.offline;
      default:
        return SaveFailure.other;
    }
  }
  if (status == 401) return SaveFailure.sessionExpired;
  if (status == 403 && data is Map && data['code'] == 'email_not_verified') return SaveFailure.emailNotVerified;
  if (status == 403 || status == 404) return SaveFailure.refused;
  if (status >= 500) return SaveFailure.server;
  return SaveFailure.other;
}

/// Message d'un enregistrement qui a échoué (interrupteurs) : pas de
/// connexion, session expirée, refus (avec la raison du serveur s'il en
/// donne une), erreur serveur. Ne sert qu'à un vrai échec d'enregistrement,
/// jamais à un simple échec de rechargement.
String saveErrorMessage(Object error) {
  switch (saveFailureOf(error)) {
    case SaveFailure.offline:
      return 'Pas de connexion internet : le changement n\'est pas enregistré.';
    case SaveFailure.sessionExpired:
      return 'Votre session a expiré : reconnectez-vous pour enregistrer ce changement.';
    case SaveFailure.emailNotVerified:
      return 'Vérifiez votre adresse email pour enregistrer ce changement.';
    case SaveFailure.refused:
      final data = error is DioException ? error.response?.data : null;
      final message = data is Map ? data['message'] : null;
      return message is String && message.isNotEmpty && message != 'Unauthorized'
          ? message
          : 'Ce changement n\'est pas autorisé pour votre compte.';
    case SaveFailure.server:
      return 'Erreur du serveur : le changement n\'est pas enregistré. Réessayez dans un instant.';
    case SaveFailure.other:
      return getErrorMessage(error, fallback: 'Le changement n\'a pas pu être enregistré.');
  }
}
