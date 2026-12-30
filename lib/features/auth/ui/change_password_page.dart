import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../../../shared/widgets/auth_text_field.dart';
import '../../../shared/widgets/auth_primary_button.dart';
import '../../../shared/utils/status_bar_style.dart';
import '../../../core/theme/kart_type.dart';

/// Écran de changement de mot de passe volontaire, accessible depuis
/// Profil > Réglages. Contrairement à [ForceChangePasswordPage], l'utilisateur
/// peut revenir en arrière et n'est pas redirigé après succès.
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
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
      FeedbackOverlay.showSuccess(
        context,
        title: 'Succès',
        subtitle: 'Mot de passe mis à jour avec succès.',
      );
      Navigator.pop(context);
    } else {
      FeedbackOverlay.showError(context, title: 'Mot de passe non modifié', subtitle: auth.error ?? 'Une erreur est survenue');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        systemOverlayStyle: statusBarStyleFor(context),
        elevation: 0,
        iconTheme: IconThemeData(color: colors.onSurface),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              Text(
                'Changer le mot de passe',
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
                'Saisissez votre mot de passe actuel puis choisissez-en un nouveau.',
                style: TextStyle(color: colors.onSurface.withValues(alpha: 0.65), fontSize: KartType.body),
              ),
              const SizedBox(height: 32),
              AuthTextField(
                label: 'Mot de passe actuel',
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
                label: 'Mettre à jour',
                icon: Icons.check_rounded,
                loading: _isSubmitting,
                onTap: _isValid ? _submit : null,
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
