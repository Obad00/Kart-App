import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/glass_dialog.dart';
import '../utils/event_space_logic.dart';
import '../../../core/theme/kart_type.dart';

/// Organisateur : « Partager l'événement ». Code de l'événement, lien
/// d'inscription, lien de téléchargement et message complet modifiable, à
/// reprendre dans son propre mail (KART n'envoie aucun email).
/// Réservé à company.events.manage (jamais l'agent d'accueil).
class EventSharePage extends StatefulWidget {
  final int eventId;
  final String eventName;
  final String? publicUrl;

  const EventSharePage({super.key, required this.eventId, required this.eventName, this.publicUrl});

  @override
  State<EventSharePage> createState() => _EventSharePageState();
}

class _EventSharePageState extends State<EventSharePage> {
  final _message = TextEditingController();
  String _code = '';
  String? _alert;
  String? _registrationUrl;
  String? _error;
  bool _loading = true;
  bool _busy = false;
  bool _edited = false;

  @override
  void initState() {
    super.initState();
    _registrationUrl = widget.publicUrl;
    _load();
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  String _defaultMessage() => buildShareMessage(eventName: widget.eventName, code: _code, registrationUrl: _registrationUrl);

  void _applyCode(Map data) {
    final previous = _code;
    _code = data['code']?.toString() ?? '';
    _alert = data['alert_message']?.toString();
    if (!_edited) {
      _message.text = _defaultMessage();
    } else if (previous.isNotEmpty && _code.isNotEmpty) {
      _message.text = _message.text.replaceAll(previous, _code);
    }
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        ApiClient.dio.get('/events/${widget.eventId}/access-code'),
        ApiClient.dio.get('/events/${widget.eventId}'),
      ]);
      final event = (results[1].data['event'] as Map?) ?? const {};
      final external = event['external_registration_url']?.toString();
      if (isHttpsUrl(external)) _registrationUrl = external;
      if (!mounted) return;
      setState(() {
        _applyCode(results[0].data['data'] as Map);
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _error = getErrorMessage(e); _loading = false; });
    }
  }

  Future<void> _regenerate() async {
    final ok = await GlassDialog.confirm(
      context,
      title: 'Régénérer le code ?',
      message: "L'ancien code ne fonctionnera plus pour les nouvelles entrées : envoyez le nouveau à vos inscrits. Les personnes déjà entrées gardent leur accès.",
      confirmLabel: 'Régénérer',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final response = await ApiClient.dio.post('/events/${widget.eventId}/access-code/regenerate');
      if (!mounted) return;
      setState(() => _applyCode(response.data['data'] as Map));
      FeedbackOverlay.showSuccess(context, title: 'Nouveau code', subtitle: "Pensez à l'envoyer à vos inscrits.");
    } catch (e) {
      if (mounted) FeedbackOverlay.showError(context, title: 'Code non régénéré', subtitle: getErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy(String text, String what) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) FeedbackOverlay.showSuccess(context, title: 'Copié', subtitle: what);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    final appBar = GlassAppBar(title: const Text("Partager l'événement"));
    final top = appBar.preferredSize.height + MediaQuery.of(context).padding.top;

    Widget row(String label, String value, String what) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: KartType.label, fontWeight: FontWeight.w600, color: tokens.textSecondary)),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(child: SelectableText(value, style: TextStyle(color: tokens.textPrimary))),
                  IconButton(tooltip: 'Copier', icon: const Icon(Icons.copy_rounded), onPressed: () => _copy(value, what)),
                ],
              ),
            ],
          ),
        );

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      extendBodyBehindAppBar: true,
      appBar: appBar,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.fromLTRB(16, top + 12, 16, 32 + MediaQuery.of(context).padding.bottom),
              children: [
                if (_error != null) ...[
                  Text(_error!, style: TextStyle(color: tokens.negative)),
                  const SizedBox(height: 12),
                ],
                Text(
                  "À reprendre dans le mail que vous envoyez à vos inscrits : KART n'envoie aucun email à leur place.",
                  style: TextStyle(color: tokens.textSecondary),
                ),
                const SizedBox(height: 16),
                Text("Code de l'événement", style: TextStyle(fontSize: KartType.label, fontWeight: FontWeight.w600, color: tokens.textSecondary)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(_code.isEmpty ? '······' : _code,
                        style: TextStyle(fontSize: KartType.tabTitle, letterSpacing: 6, fontWeight: FontWeight.w600, color: tokens.textPrimary, fontFeatures: const [FontFeature.tabularFigures()])),
                    const Spacer(),
                    IconButton(tooltip: 'Copier le code', icon: const Icon(Icons.copy_rounded), onPressed: _code.isEmpty ? null : () => _copy(_code, "Code de l'événement")),
                  ],
                ),
                TextButton(onPressed: _busy ? null : _regenerate, child: const Text('Régénérer le code')),
                if (_alert != null) Text(_alert!, style: TextStyle(color: tokens.negative, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                if (_registrationUrl != null) row("Lien d'inscription", _registrationUrl!, "Lien d'inscription"),
                row("Lien de téléchargement de l'app", kartDownloadUrl, 'Lien de téléchargement'),
                Text('Message complet (modifiable)', style: TextStyle(fontSize: KartType.label, fontWeight: FontWeight.w600, color: tokens.textSecondary)),
                const SizedBox(height: 6),
                TextField(
                  controller: _message,
                  minLines: 8,
                  maxLines: 18,
                  onChanged: (v) => _edited = v != _defaultMessage(),
                  decoration: const InputDecoration(border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => _copy(_message.text, 'Message complet'),
                  icon: const Icon(Icons.copy_all_rounded),
                  label: const Text('Copier le message complet'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => SharePlus.instance.share(ShareParams(text: _message.text)),
                  icon: const Icon(Icons.ios_share_rounded),
                  label: const Text('Partager…'),
                ),
              ],
            ),
    );
  }
}
