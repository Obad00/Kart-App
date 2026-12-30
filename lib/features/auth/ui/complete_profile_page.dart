import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../../digital_card/providers/card_provider.dart';
import '../../../shared/services/card_service.dart';
import '../../../shared/widgets/auth_text_field.dart';
import '../../../shared/widgets/auth_primary_button.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../../../core/theme/kart_type.dart';

class CompleteProfilePage extends StatefulWidget {
  const CompleteProfilePage({super.key});

  @override
  State<CompleteProfilePage> createState() => _CompleteProfilePageState();
}

class _CompleteProfilePageState extends State<CompleteProfilePage>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _firstnameCtrl = TextEditingController();
  final _lastnameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  bool _isLoading = false;

  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _animController.forward();

    _initializeFields();
  }

  void _initializeFields() {
    final auth = context.read<AuthProvider>();
    final user = auth.user;
    if (user != null) {
      _firstnameCtrl.text = user.firstname;
      _lastnameCtrl.text = user.lastname;
      _emailCtrl.text = user.email;
      _phoneCtrl.text = user.phone ?? '';
    }
  }

  bool _isFormValid() {
    return _firstnameCtrl.text.trim().isNotEmpty &&
        _lastnameCtrl.text.trim().isNotEmpty &&
        _emailCtrl.text.contains('@') &&
        _phoneCtrl.text.length >= 8;
  }

  @override
  void dispose() {
    _firstnameCtrl.dispose();
    _lastnameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_isFormValid()) return;

    setState(() => _isLoading = true);

    final auth = context.read<AuthProvider>();
    final success = await auth.updateProfile(
      firstname: _firstnameCtrl.text.trim(),
      lastname: _lastnameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
    );

    if (!mounted) return;

    if (success) {
      await _proceed();
    } else {
      setState(() => _isLoading = false);
      FeedbackOverlay.showError(context, title: 'Profil non enregistré', subtitle: auth.error ?? 'Une erreur est survenue');
    }
  }

  Future<void> _skip() async {
    // Même en skippant, on crée la carte puis on va vers les plans.
    setState(() => _isLoading = true);
    await _proceed();
  }

  /// Nouveau compte Google/Apple : email déjà vérifié par le fournisseur,
  /// donc pas d'EmailVerificationPage — on reproduit ici ce qu'elle fait
  /// une fois l'email confirmé (carte digitale par défaut + invitation à
  /// compléter poste/entreprise), puis l'accueil, qui affiche l'onboarding.
  Future<void> _proceed() async {
    try {
      await CardService.createDefaultCard();
    } catch (e) {
      // Non bloquant : MyDigitalCardPage retombe sur le CTA "Créer ma carte".
      debugPrint('⚠️ Création auto de la carte échouée (non bloquant): $e');
    }

    if (!mounted) return;
    await context.read<CardProvider>().loadCardSummary();
    if (!mounted) return;

    // Comme l'inscription par e-mail : plus de choix de formule, l'accueil
    // affiche l'onboarding.
    Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: colors.surface,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 28,
              vertical: 32,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  // Welcome icon
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.green.withValues(alpha: 0.3),
                          Colors.green.withValues(alpha: 0.1),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.green.withValues(alpha: 0.3),
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.check_circle_outline_rounded,
                        color: Colors.green,
                        size: 36,
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  Text(
                    'Bienvenue ${auth.user?.firstname ?? ''} !',
                    style: TextStyle(
                      fontFamily: KartType.titles,
                      fontSize: KartType.tabTitle,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                      letterSpacing: -0.5,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Votre compte a été créé avec succès.\nComplétez vos informations pour continuer.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.onSurface.withValues(alpha: 0.6),
                      fontSize: KartType.body,
                      height: 1.4,
                    ),
                  ),

                  const SizedBox(height: 36),

                  // Stepper indicator
                  Row(
                    children: [
                      _buildStep(colors, 1, 'Profil', true),
                      _buildStepLine(colors),
                      _buildStep(colors, 2, 'Plan', false),
                    ],
                  ),

                  const SizedBox(height: 32),

                  // Form Card
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: colors.onSurface
                          .withValues(alpha: isDark ? 0.03 : 0.035),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: colors.onSurface
                            .withValues(alpha: isDark ? 0.08 : 0.1),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Informations personnelles',
                          style: TextStyle(
                            fontFamily: KartType.titles,
                            fontSize: KartType.sectionTitle,
                            fontWeight: FontWeight.w600,
                            color: colors.onSurface,
                          ),
                        ),

                        const SizedBox(height: 6),

                        Text(
                          'Ces informations seront visibles sur votre carte digitale',
                          style: TextStyle(
                            color: colors.onSurface.withValues(alpha: 0.5),
                            fontSize: KartType.secondary,
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Prénom
                        AuthTextField(
                          label: 'Prénom',
                          hint: 'Votre prénom',
                          controller: _firstnameCtrl,
                          prefixIcon: Icons.person_outline_rounded,
                          onChanged: (_) => setState(() {}),
                        ),

                        const SizedBox(height: 20),

                        // Nom
                        AuthTextField(
                          label: 'Nom',
                          hint: 'Votre nom',
                          controller: _lastnameCtrl,
                          prefixIcon: Icons.person_outline_rounded,
                          onChanged: (_) => setState(() {}),
                        ),

                        const SizedBox(height: 20),

                        // Email
                        AuthTextField(
                          label: 'Email',
                          hint: 'votre@email.com',
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          prefixIcon: Icons.mail_outline_rounded,
                          onChanged: (_) => setState(() {}),
                        ),

                        const SizedBox(height: 20),

                        // Téléphone
                        AuthTextField(
                          label: 'Téléphone',
                          hint: '+221 7* *** ** **',
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          prefixIcon: Icons.phone_outlined,
                          onChanged: (_) => setState(() {}),
                        ),

                        const SizedBox(height: 32),

                        // Submit
                        AuthPrimaryButton(
                          label: 'Continuer',
                          icon: Icons.arrow_forward_rounded,
                          loading: _isLoading,
                          onTap: _isFormValid() ? _submit : null,
                        ),

                        const SizedBox(height: 16),

                        Center(
                          child: TextButton(
                            onPressed: _isLoading ? null : _skip,
                            child: Text(
                              'Passer cette étape',
                              style: TextStyle(
                                color: colors.onSurface.withValues(alpha: 0.5),
                                fontSize: KartType.body,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep(
      ColorScheme colors, int number, String label, bool isActive) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive
                  ? colors.onSurface
                  : colors.onSurface.withValues(alpha: 0.1),
              border: Border.all(
                color: isActive
                    ? colors.onSurface
                    : colors.onSurface.withValues(alpha: 0.2),
                width: 2,
              ),
            ),
            child: Center(
              child: Text(
                '$number',
                style: TextStyle(
                  color: isActive
                      ? colors.surface
                      : colors.onSurface.withValues(alpha: 0.5),
                  fontWeight: FontWeight.w600,
                  fontSize: KartType.body,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              color: isActive
                  ? colors.onSurface
                  : colors.onSurface.withValues(alpha: 0.4),
              fontSize: KartType.label,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepLine(ColorScheme colors) {
    return Expanded(
      child: Container(
        height: 2,
        margin: const EdgeInsets.only(bottom: 24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              colors.onSurface.withValues(alpha: 0.4),
              colors.onSurface.withValues(alpha: 0.1),
            ],
          ),
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    );
  }
}
