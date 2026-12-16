import 'package:flutter/foundation.dart';
import '../../onboarding/models/company.dart';
import 'profile_score.dart';

class User {
  final int id;
  final String firstname;
  final String lastname;
  final String email;
  final String? avatar;
  final String? phone;
  final String plan;
  final String accountType;
  final String? companyRole;
  final bool mustChangePassword;
  final int? companyId;
  final Company? company;
  // Utilisé par l'écran "Vérifiez votre email" post-inscription (cf.
  // EmailVerificationPage) — absent des anciennes réponses /me en cache,
  // d'où le défaut à true pour ne jamais bloquer un compte existant.
  final bool emailVerified;

  /// Vérification obligatoire pas encore faite (inscription sur le site ou
  /// depuis un build avec l'écran du code) : HomeShell ouvre l'écran du
  /// code. Absent d'un serveur plus ancien : false.
  final bool emailVerificationRequired;

  /// Ancien compte (ou ancien build) non vérifié : bandeau non bloquant avec
  /// renvoi (cf. EmailVerificationBanner). Absent d'un serveur plus ancien : false.
  final bool emailVerificationBanner;

  /// Secondes avant le prochain renvoi autorisé par le serveur.
  final int emailVerificationRetryAfter;

  /// false avec un serveur d'avant le code : l'écran envoie alors lui-même
  /// le lien à l'ouverture, comme avant.
  final bool emailVerificationCodeSupported;
  // Compte créé via l'inscription événement avec un code PIN à 4 chiffres
  // comme mot de passe (EventRegistrationService, côté backend) — pilote
  // le nudge non bloquant "Sécurisez votre compte" (cf. SecurePinBanner),
  // distinct de mustChangePassword qui bloque l'accès à l'app.
  final bool hasTemporaryPin;
  // Accès à "Ma communauté" délégué par l'admin à un collaborateur
  // (company_role = member) sans le promouvoir admin — cf.
  // User::canManageCompanyCommunity() côté backend. Un owner/admin y a
  // toujours accès, indépendamment de ce champ (cf. canAccessCommunity).
  final bool canManageCommunity;
  // false pour un compte créé via Google/Apple : pas de mot de passe à
  // demander pour supprimer le compte (cf. _showDeleteAccountDialog).
  final bool hasPassword;

  /// Politique de confidentialité / CGU en vigueur pas encore acceptées :
  /// l'app affiche l'écran d'acceptation (ConsentPage). Absent d'un
  /// serveur plus ancien : false, rien n'est demandé.
  final bool consentRequired;

  /// Nouveau compte qui n'a pas encore fait (ni passé) l'onboarding
  /// (champ `onboarding_required` de /me). Absent d'un serveur plus ancien :
  /// false, rien n'est affiché.
  final bool onboardingRequired;

  /// Membre d'une entreprise dont la licence est suspendue (champ
  /// `suspended` de /me) : l'app n'affiche que l'écran « Compte suspendu ».
  /// Absent d'un serveur plus ancien : false, rien ne change.
  final bool suspended;

  /// Score de profil du serveur ; null avec un serveur plus ancien (l'app
  /// retombe alors sur son ancien calcul local).
  final ProfileScore? profileScore;

  /// Permissions effectives renvoyées par /me. null : backend plus ancien
  /// (champ absent) — les getters d'événements reprennent alors la règle
  /// précédente.
  final List<String>? permissions;

  /// Rappels pour compléter son profil (préférence, activée par défaut).
  final bool profileRemindersEnabled;

  User({
    required this.id,
    required this.firstname,
    required this.lastname,
    required this.email,
    this.avatar,
    this.phone,
    required this.plan,
    this.accountType = 'standard',
    this.companyRole,
    this.mustChangePassword = false,
    this.companyId,
    this.company,
    this.emailVerified = true,
    this.emailVerificationRequired = false,
    this.emailVerificationBanner = false,
    this.emailVerificationRetryAfter = 0,
    this.emailVerificationCodeSupported = false,
    this.hasTemporaryPin = false,
    this.canManageCommunity = false,
    this.hasPassword = true,
    this.consentRequired = false,
    this.onboardingRequired = false,
    this.suspended = false,
    this.profileScore,
    this.profileRemindersEnabled = true,
    this.permissions,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    debugPrint('👤 Parsing User from JSON:');
    debugPrint('   - firstname: ${json['firstname']}');
    debugPrint('   - lastname: ${json['lastname']}');
    debugPrint('   - email: ${json['email']}');
    debugPrint('   - phone: ${json['phone']}');
    debugPrint('   - company (raw): ${json['company']}');

    Company? parsedCompany;

    try {
      if (json['company'] != null) {
        parsedCompany = Company.fromJson(json['company']);
        debugPrint('✅ Company parsed successfully: ${parsedCompany.name}');
      } else {
        debugPrint('⚠️ No company data in JSON');
      }
    } catch (e) {
      debugPrint('❌ Error parsing Company: $e');
    }

    // company_id n'est plus renvoyé à plat par le backend : il est nesté
    // dans l'objet company (voir AuthService::buildUserPayload).
    final rawCompanyId = json['company_id'] ?? json['company']?['id'];

    return User(
      id: int.tryParse(json['id'].toString()) ?? 0,
      // Handle both 'firstname'/'name' and nested 'user' object from backend
      firstname: json['firstname'] ?? json['name'] ?? '',
      lastname: json['lastname'] ?? '',
      email: json['email'] ?? '',
      avatar: json['avatar'],
      phone: json['phone'],
      plan: json['plan'] ?? 'free',
      accountType: json['account_type'] ?? 'standard',
      companyRole: json['company_role'],
      mustChangePassword: json['must_change_password'] == true,
      companyId:
          rawCompanyId != null ? int.tryParse(rawCompanyId.toString()) : null,
      company: parsedCompany,
      // Absent dans une réponse plus ancienne (avant ce champ) : on
      // considère alors l'email déjà vérifié plutôt que de bloquer un
      // compte existant à tort.
      emailVerified: json['email_verified'] ?? true,
      emailVerificationRequired: json['email_verification_required'] == true,
      emailVerificationBanner: json['email_verification_banner'] == true,
      emailVerificationRetryAfter:
          int.tryParse('${json['email_verification_retry_after'] ?? 0}') ?? 0,
      emailVerificationCodeSupported:
          json.containsKey('email_verification_required'),
      hasTemporaryPin: json['has_temporary_pin'] == true,
      canManageCommunity: json['can_manage_community'] == true,
      hasPassword: json['has_password'] ?? true,
      consentRequired: json['consent_required'] == true,
      onboardingRequired: json['onboarding_required'] == true,
      suspended: json['suspended'] == true,
      profileScore: ProfileScore.fromJson(json['profile_score']),
      profileRemindersEnabled: (json['preferences'] is Map ? (json['preferences'] as Map)['profile_reminders'] : null) != false,
      permissions: json['permissions'] is List
          ? (json['permissions'] as List).map((p) => p.toString()).toList()
          : null,
    );
  }

  bool get isPro => plan != 'free';
  bool get hasCompany => companyId != null || company != null;
  bool get isCompanyOwnerOrAdmin =>
      companyRole == 'owner' || companyRole == 'admin';

  /// Qui peut ouvrir "Ma communauté" (événements/participants de
  /// l'entreprise) : owner/admin toujours, plus tout collaborateur à qui
  /// l'admin a explicitement délégué cet accès depuis le CRM — remonté
  /// côté produit : les collaborateurs ne la voyaient dans aucun cas.
  bool get canAccessCompanyCommunity =>
      isCompanyOwnerOrAdmin || canManageCommunity;

  bool _hasEventPermission(String permission, bool fallback) {
    if (!hasCompany) return false;
    final list = permissions;
    return list == null ? fallback : list.contains(permission);
  }

  /// Section événements de l'entreprise (liste, inscrits, présences).
  bool get canViewCompanyEvents =>
      _hasEventPermission('company.events.view', canAccessCompanyCommunity);

  /// Créer, modifier, inviter.
  bool get canManageCompanyEvents =>
      _hasEventPermission('company.events.manage', canAccessCompanyCommunity);

  /// Scan de carte et présences le jour J (règle précédente : tout
  /// membre de l'entreprise organisatrice).
  bool get canScanCompanyEvents =>
      _hasEventPermission('company.events.checkin', true);

  /// Email et téléphone des participants (absents des réponses sinon).
  bool get canSeeParticipantContacts => _hasEventPermission(
      'company.events.participants.contact', canAccessCompanyCommunity);
  String get fullName => '$firstname $lastname';
}
