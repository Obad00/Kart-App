import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:showcaseview/showcaseview.dart';
import 'config/feature_flags.dart';
import 'core/deep_links/deep_link_service.dart';
import 'core/network/api_client.dart';
import 'core/services/connectivity_provider.dart';
import 'core/services/push_notification_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'shared/utils/session_reset.dart';
import 'shared/widgets/offline_banner.dart';
import 'shared/widgets/text_scale_clamp.dart';

import 'features/auth/providers/auth_provider.dart';
import 'features/digital_card/providers/card_provider.dart';
import 'features/navigation/home_shell.dart';

import 'features/contacts/providers/highlight_provider.dart';
import 'features/contacts/providers/contacts_provider.dart';
import 'features/onboarding/providers/company_provider.dart';
import 'features/plans/providers/plan_provider.dart';
import 'features/plans/services/plan_service.dart';

// Payment
import 'features/payment/providers/payment_provider.dart';
import 'features/payment/models/payment.dart';

// Card Scanner
import 'features/card_scanner/providers/card_scan_provider.dart';

// Leads
import 'features/leads/providers/leads_provider.dart';
import 'features/leads/ui/leads_page.dart';

import 'features/digital_card/ui/my_digital_card_guard.dart';
import 'features/auth/ui/splash_screen.dart';
import 'features/auth/ui/login_page.dart';
import 'features/auth/ui/forgot_password_page.dart';
import 'features/auth/ui/register_page.dart';
import 'features/auth/ui/email_verification_page.dart';
import 'features/auth/ui/complete_profile_page.dart';
import 'features/auth/ui/force_change_password_page.dart';
import 'features/auth/ui/consent_page.dart';
import 'features/auth/ui/suspended_page.dart';
import 'features/onboarding/ui/profile_setup/profile_setup_page.dart';
import 'features/auth/ui/change_password_page.dart';
import 'features/onboarding/ui/onboarding_company_choice_page.dart';
import 'features/onboarding/ui/create_company_page.dart';
import 'features/onboarding/ui/join_company_page.dart';
import 'features/company_info/ui/company_info_page.dart';
import 'features/plans/ui/plan_selection_page.dart';
import 'package:kart_app/features/scan/ui/scan_page.dart';

// Payment screens
import 'features/payment/ui/plans_screen.dart';
import 'features/payment/ui/payment_method_screen.dart';
import 'features/payment/ui/payment_processing_screen.dart';
import 'features/payment/ui/payment_result_screen.dart';

// Card Scanner screens
import 'features/card_scanner/ui/card_scanner_screen.dart';
import 'features/card_scanner/ui/image_preview_screen.dart';
import 'features/card_scanner/ui/scan_result_screen.dart';

import 'features/profile_completion/providers/profile_completion_provider.dart';
import 'features/profile_completion/services/profile_completion_service.dart';
import 'features/profile_completion/providers/candidate_skills_provider.dart';
import 'features/profile_completion/services/candidate_skills_service.dart';
import 'features/profile/providers/professional_document_provider.dart';
import 'features/profile/services/professional_document_service.dart';
import 'features/jobmatch/providers/jobmatch_provider.dart';
import 'features/jobmatch/services/jobmatch_service.dart';
import 'features/explore/providers/connection_badge_provider.dart';
import 'features/explore/providers/connection_store.dart';
import 'shared/tour/tab_bar_tour_gate.dart';
import 'core/theme/kart_type.dart';

final navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  // IMPORTANT : plusieurs providers lancent leur premier appel réseau dès
  // leur création dans le MultiProvider ci-dessous (compétences, contacts,
  // complétion de profil...), avant même que le splash screen ne finisse
  // son animation. Sans ce await ici, ces appels partaient parfois avant
  // que le token d'authentification soit attaché au client réseau
  // (ApiClient.init() est asynchrone — lecture du secure storage) : la
  // requête échouait silencieusement (401) et la liste restait vide,
  // même si les données existaient bien côté serveur.
  WidgetsFlutterBinding.ensureInitialized();
  await ApiClient.init();
  runApp(const KartApp());
}

class KartApp extends StatefulWidget {
  const KartApp({super.key});

  @override
  State<KartApp> createState() => _KartAppState();
}

class _KartAppState extends State<KartApp> {
  late final DeepLinkService _deepLinkService;
  late final PushNotificationService _pushNotificationService;

  @override
  void initState() {
    super.initState();
    _deepLinkService = DeepLinkService(navigatorKey)..init();
    _pushNotificationService = PushNotificationService(navigatorKey)..init();
  }

  @override
  void dispose() {
    _deepLinkService.dispose();
    _pushNotificationService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => ConnectivityProvider()),
        ChangeNotifierProvider(
          create: (context) {
            final auth = AuthProvider()
              ..onSessionExpired = () => resetSessionProviders(context);
            // 403 account_suspended sur n'importe quelle requête : écran
            // « Compte suspendu », une seule fois.
            ApiClient.onAccountSuspended = () {
              if (auth.markSuspended()) {
                navigatorKey.currentState
                    ?.pushNamedAndRemoveUntil('/suspended', (_) => false);
              }
            };
            return auth;
          },
        ),
        ChangeNotifierProvider(create: (_) => CardProvider()),
        ChangeNotifierProvider(create: (_) => HighlightProvider()),
        ChangeNotifierProvider(
            create: (_) {
              final contacts = ContactsProvider()..fetchGroupedContacts();
              // Demande acceptée, d'où que ce soit : contact affiché aussitôt.
              ConnectionStore.instance.onContactAdded = contacts.fetchGroupedContacts;
              return contacts;
            }),
        ChangeNotifierProvider(create: (_) => CompanyProvider()),
        ChangeNotifierProvider(
            create: (_) => PlanProvider(service: PlanService())),
        ChangeNotifierProvider(create: (_) => PaymentProvider()),
        ChangeNotifierProvider(create: (_) => CardScanProvider()),
        ChangeNotifierProvider(create: (_) => LeadsProvider()),
        ChangeNotifierProvider(
          create: (_) => ProfileCompletionProvider(
            ProfileCompletionService(),
          )..load(),
        ),
        ChangeNotifierProvider(
          create: (_) => CandidateSkillsProvider(
            CandidateSkillsService(),
          )..load(),
        ),
        ChangeNotifierProvider(
          create: (_) => ProfessionalDocumentProvider(
            ProfessionalDocumentService(),
          )..load(),
        ),
        ChangeNotifierProvider(
          create: (_) => JobMatchProvider(JobMatchService()),
        ),
        ChangeNotifierProvider(
          create: (_) => ConnectionBadgeProvider()..refresh(),
        ),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          return ScrollConfiguration(
            behavior: const ScrollBehavior().copyWith(scrollbars: false),
            child: MaterialApp(
              navigatorKey: navigatorKey,
              debugShowCheckedModeBanner: false,
              builder: (context, child) => ShowCaseWidget(
                builder: (context) => Column(
                  children: [
                    const OfflineBanner(),
                    // Police système bornée (1.0–1.3) : tout le Navigator,
                    // dialogues et feuilles compris.
                    Expanded(child: TextScaleClamp(child: child!)),
                  ],
                ),
                // Débloque les tours secondaires (Profil, Explorer...) qui
                // attendent que celui de la barre de nav soit terminé — cf.
                // TabBarTourGate. Appelé à la fin de CHAQUE séquence de
                // showcase, mais comme les tours secondaires n'en déclenchent
                // aucune tant que la porte n'est pas ouverte, la toute
                // première à se terminer est nécessairement celle de la
                // barre de nav (ou rien, si elle a été sautée/déjà vue).
                onFinish: () => TabBarTourGate.open(),
                // Boutons Précédent/Passer/Suivant affichés sur CHAQUE guide
                // de l'app (tous écrans confondus) — pas besoin de les
                // redéfinir par tour. "Passer" ferme juste l'overlay ; le
                // guide est déjà marqué comme vu dès son démarrage (cf.
                // TourPrefs), donc il ne revient pas au prochain lancement.
                globalTooltipActionConfig: const TooltipActionConfig(
                  position: TooltipActionPosition.outside,
                  alignment: MainAxisAlignment.spaceBetween,
                ),
                globalTooltipActions: [
                  TooltipActionButton(
                    type: TooltipDefaultActionType.previous,
                    name: 'Précédent',
                    backgroundColor: Colors.transparent,
                    textStyle: const TextStyle(
                      color: Colors.white70,
                      fontSize: KartType.label,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TooltipActionButton(
                    type: TooltipDefaultActionType.skip,
                    name: 'Passer',
                    backgroundColor: Colors.transparent,
                    textStyle: const TextStyle(
                      color: Colors.white70,
                      fontSize: KartType.label,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TooltipActionButton(
                    type: TooltipDefaultActionType.next,
                    name: 'Suivant',
                    backgroundColor: Colors.white,
                    textStyle: const TextStyle(
                      color: Colors.black,
                      fontSize: KartType.label,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: themeProvider.themeMode,
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: const [
                Locale('fr', 'FR'),
                Locale('en', 'US'),
              ],
              locale: const Locale('fr', 'FR'),

              /// 🔐 ROUTE PAR DÉFAUT (OBLIGATOIRE)
              initialRoute: '/',

              routes: {
                '/': (_) => const SplashScreen(),
                '/splash': (_) => const SplashScreen(),
                '/login': (_) => const LoginPage(),
                '/register': (_) => const RegisterPage(),
                '/verify-email': (_) => const EmailVerificationPage(),
                '/forgot-password': (_) => const ForgotPasswordPage(),
                '/complete-profile': (_) => const CompleteProfilePage(),
                '/consent': (_) => const ConsentPage(),
                '/suspended': (_) => const SuspendedPage(),
                '/onboarding': (_) => const ProfileSetupPage(),
                '/force-change-password': (_) =>
                    const ForceChangePasswordPage(),
                '/change-password': (_) => const ChangePasswordPage(),
                '/my-company': (_) => const CompanyInfoPage(),

                // Plans
                '/plans': (_) => const PlanSelectionPage(),

                // Payment
                '/payment/plans': (_) => const PlansScreen(),
                '/payment/methods': (_) => const PaymentMethodScreen(),
                '/payment/processing': (_) => const PaymentProcessingScreen(),
                '/payment/result': (context) {
                  final payment =
                      ModalRoute.of(context)?.settings.arguments as Payment;
                  return PaymentResultScreen(payment: payment);
                },

                // Card Scanner
                '/card-scanner': (_) => const CardScannerScreen(),
                '/card-scanner/preview': (_) => const ImagePreviewScreen(),
                '/card-scanner/result': (_) => const ScanResultScreen(),

                // Onboarding (fonctionnalités Entreprise — masquées via FeatureFlags)
                if (FeatureFlags.businessFeaturesEnabled) ...{
                  '/onboarding-company': (_) =>
                      const OnboardingCompanyChoicePage(),
                  '/create-company': (_) => const CreateCompanyPage(),
                  '/company/create': (_) => const CreateCompanyPage(),
                  '/join-company': (_) => const JoinCompanyPage(),
                },

                '/scan': (_) => const ScanPage(),
                '/my-card': (_) => const MyDigitalCardGuard(),
                '/leads': (_) => const LeadsPage(),
                '/home': (context) {
                  final args = ModalRoute.of(context)?.settings.arguments
                      as Map<String, dynamic>?;

                  return HomeShell(
                    initialIndex: args?['tab'] ?? 0,
                    forceTourReplay: args?['replayTour'] ?? false,
                    openDashboardTab: args?['openDashboardTab'] as int?,
                    openExploreTab: args?['openExploreTab'] as int?,
                  );
                },
              },
              onUnknownRoute: (settings) => MaterialPageRoute(
                builder: (_) => const HomeShell(),
              ),
            ),
          );
        },
      ),
    );
  }
}
