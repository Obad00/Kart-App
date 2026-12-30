import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../../../shared/widgets/auth_text_field.dart';
import '../../../shared/widgets/auth_primary_button.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../../../core/theme/kart_type.dart';

/// Écran non-contournable affiché tant que l'utilisateur n'a pas remplacé
/// son mot de passe temporaire (invitation entreprise).
class ForceChangePasswordPage extends StatefulWidget {
  const ForceChangePasswordPage({super.key});

  @override
  State<ForceChangePasswordPage> createState() =>
      _ForceChangePasswordPageState();
}

class _ForceChangePasswordPageState extends State<ForceChangePasswordPage> {
  final _currentPasswordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _currentPasswordCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  bool get _isValid =>
      _currentPasswordCtrl.text.isNotEmpty &&
      _newPasswordCtrl.text.length >= 8 &&
      _newPasswordCtrl.text == _confirmPasswordCtrl.text;

  Future<void> _submit() async {
    if (!_isValid) return;
    setState(() => _isSubmitting = true);

    final auth = context.read<AuthProvider>();
    final success = await auth.changePassword(
      currentPassword: _currentPasswordCtrl.text,
      newPassword: _newPasswordCtrl.text,
      newPasswordConfirmation: _confirmPasswordCtrl.text,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (success) {
      Navigator.pushReplacementNamed(context, '/home');
    } else {
      FeedbackOverlay.showError(context, title: 'Mot de passe non modifié', subtitle: auth.error ?? 'Une erreur est survenue');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: colors.surface,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        colors.onSurface.withValues(alpha: isDark ? 0.12 : 0.08),
                        colors.onSurface.withValues(alpha: isDark ? 0.04 : 0.03),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(
                    Icons.lock_outline_rounded,
                    color: colors.onSurface,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Sécurisez votre compte',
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
                  'Choisissez un nouveau mot de passe pour continuer.',
                  style: TextStyle(color: colors.onSurface.withValues(alpha: 0.6), fontSize: KartType.body),
                ),
                const SizedBox(height: 32),
                AuthTextField(
                  label: 'Mot de passe temporaire',
                  controller: _currentPasswordCtrl,
                  obscureText: true,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 16),
                AuthTextField(
                  label: 'Nouveau mot de passe',
                  controller: _newPasswordCtrl,
                  obscureText: true,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 16),
                AuthTextField(
                  label: 'Confirmer le nouveau mot de passe',
                  controller: _confirmPasswordCtrl,
                  obscureText: true,
                  matchController: _newPasswordCtrl,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 32),
                AuthPrimaryButton(
                  label: 'Continuer',
                  icon: Icons.arrow_forward_rounded,
                  loading: _isSubmitting,
                  onTap: _isValid ? _submit : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
