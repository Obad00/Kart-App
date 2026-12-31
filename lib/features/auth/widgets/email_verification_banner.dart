import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/kart_tokens.dart';
import '../data/email_verification_service.dart';
import '../providers/auth_provider.dart';
import '../ui/email_verification_page.dart';
import '../../../core/theme/kart_type.dart';

/// Bandeau non bloquant pour un compte non vérifié qui n'est pas soumis à la
/// vérification obligatoire (ancien compte, ancien build, visiteur
/// d'événement qui a ajouté une vraie adresse).
///
/// « Recevoir le code » l'envoie puis ouvre la saisie. Un code déjà parti :
/// « Saisir le code », jusqu'à ce qu'un nouvel envoi soit permis.
class EmailVerificationBanner extends StatefulWidget {
  final EmailVerificationService? service;

  const EmailVerificationBanner({super.key, this.service});

  @override
  State<EmailVerificationBanner> createState() => _EmailVerificationBannerState();
}

class _EmailVerificationBannerState extends State<EmailVerificationBanner> {
  late final EmailVerificationService _service = widget.service ?? EmailVerificationService();
  Timer? _timer;
  int _cooldown = 0;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start(context.read<AuthProvider>().user?.emailVerificationRetryAfter ?? 0);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start(int seconds) {
    _timer?.cancel();
    _cooldown = seconds;
    if (seconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _cooldown--);
      if (_cooldown <= 0) timer.cancel();
    });
  }

  Future<void> _receive() async {
    if (_cooldown > 0) return _openCode();
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await _service.resend();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.sent ? null : result.message;
      _start(result.retryAfter);
    });
    if (result.sent) await _openCode();
  }

  Future<void> _changeEmail() async {
    final auth = context.read<AuthProvider>();
    final email = await EmailVerificationPage.askEmail(context, auth.user?.email ?? '');
    if (email == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    // Le serveur envoie le code à la nouvelle adresse (PUT /me).
    final error = await auth.changeLoginEmail(email);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
      if (error == null) _start(auth.user?.emailVerificationRetryAfter ?? 60);
    });
    if (error == null) await _openCode();
  }

  Future<void> _openCode() => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => EmailVerificationPage(blocking: false, service: widget.service, cooldown: _cooldown)),
      );

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null || !user.emailVerificationBanner || user.emailVerified) {
      return const SizedBox.shrink();
    }

    final tokens = KartTokens.of(context);
    final error = _error;
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(top: 16),
      decoration: BoxDecoration(
        // Pages claires beiges : le gris des feuilles blanches s'y perd.
        color: Theme.of(context).brightness == Brightness.dark ? KartTokens.sheetBlock(context) : tokens.sheetBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.softBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.mail_outline_rounded, size: 22, color: tokens.textPrimary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Confirmez votre email',
                        style: TextStyle(fontSize: KartType.body, fontWeight: KartType.bold, color: tokens.textPrimary)),
                    const SizedBox(height: 2),
                    Text(user.email, style: TextStyle(fontSize: KartType.secondary, height: 1.35, color: tokens.textSecondary)),
                    if (error != null) ...[
                      const SizedBox(height: 6),
                      Text(error, style: TextStyle(fontSize: KartType.secondary, height: 1.35, color: tokens.textPrimary)),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: FilledButton(
                  onPressed: _busy ? null : _receive,
                  child: Text(_cooldown > 0 ? 'Saisir le code' : 'Recevoir le code', textAlign: TextAlign.center),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  onPressed: _busy ? null : _changeEmail,
                  child: const Text('Modifier', textAlign: TextAlign.center),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
