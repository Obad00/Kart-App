import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../features/explore/providers/connection_badge_provider.dart';
import '../../features/explore/providers/connection_store.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/event_space/services/event_space_service.dart';
import '../../features/contacts/providers/contacts_provider.dart';
import '../../features/contacts/providers/highlight_provider.dart';
import '../../features/digital_card/providers/card_provider.dart';
import '../../features/jobmatch/providers/jobmatch_provider.dart';
import '../../features/leads/providers/leads_provider.dart';
import '../../features/onboarding/providers/company_provider.dart';
import '../../features/plans/providers/plan_provider.dart';
import '../../features/profile_completion/providers/candidate_skills_provider.dart';
import '../../features/profile_completion/providers/profile_completion_provider.dart';
import '../../features/profile/providers/professional_document_provider.dart';

/// Déconnecte l'utilisateur ET réinitialise tous les providers qui gardent
/// des données propres à un compte en mémoire. Ces providers sont des
/// singletons créés une seule fois à la racine de l'app (MultiProvider) et
/// ne sont jamais recréés à la déconnexion — sans ce reset explicite, le
/// compte suivant connecté sur le même appareil pouvait voir, même
/// brièvement, les données du compte précédent (profil, compétences,
/// contacts...).
///
/// À utiliser à la place d'un appel direct à `AuthProvider.logout()`
/// partout où l'utilisateur se déconnecte.
Future<void> logoutAndResetSession(BuildContext context) async {
  await context.read<AuthProvider>().logout();
  if (!context.mounted) return;
  resetSessionProviders(context);
}

/// La partie "vider les providers" seule, sans repasser par
/// `AuthProvider.logout()` — pour les flux qui appellent déjà `logout()`
/// eux-mêmes en interne (ex: `AuthProvider.deleteAccount()`).
void resetSessionProviders(BuildContext context) {
  // Programme et images d'événements gardés en mémoire.
  EventSpaceService.clearMemory();
  ConnectionStore.instance.reset();
  context.read<ConnectionBadgeProvider>().clearBadge();
  context.read<CardProvider>().reset();
  context.read<ContactsProvider>().clear();
  context.read<HighlightProvider>().reset();
  context.read<ProfileCompletionProvider>().reset();
  context.read<CandidateSkillsProvider>().reset();
  context.read<ProfessionalDocumentProvider>().reset();
  context.read<JobMatchProvider>().reset();
  context.read<CompanyProvider>().reset();
  context.read<PlanProvider>().reset();
  context.read<LeadsProvider>().reset();
}

/// Symétrique de [logoutAndResetSession] : recharge les données du compte
/// désormais connecté. Ces providers ne sont chargés qu'une seule fois à
/// la création de l'app (dans le MultiProvider) — après une déconnexion
/// suivie d'une reconnexion (même compte ou un autre) sans redémarrage
/// complet de l'app, rien ne les rechargeait, ils restaient vides
/// indéfiniment. À appeler juste après une connexion réussie.
Future<void> loadSessionData(BuildContext context) async {
  await Future.wait([
    context.read<CardProvider>().loadCardSummary(),
    context.read<ContactsProvider>().fetchGroupedContacts(),
    context.read<HighlightProvider>().loadHighlights(),
    context.read<ProfileCompletionProvider>().load(),
    context.read<CandidateSkillsProvider>().load(),
    context.read<ProfessionalDocumentProvider>().load(),
    ConnectionStore.instance.refresh(),
  ]);
}
