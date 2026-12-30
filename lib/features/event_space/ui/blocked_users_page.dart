import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/glass_dialog.dart';
import '../services/event_space_service.dart';
import '../../../core/theme/kart_type.dart';

/// Profil → Personnes bloquées : liste et déblocage.
class BlockedUsersPage extends StatefulWidget {
  const BlockedUsersPage({super.key});

  @override
  State<BlockedUsersPage> createState() => _BlockedUsersPageState();
}

class _BlockedUsersPageState extends State<BlockedUsersPage> {
  final _service = SafetyService();
  List<({int userId, String name, String? avatar})> _rows = const [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await _service.blocks();
      if (mounted) setState(() { _rows = rows; _error = null; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = getErrorMessage(e); _loading = false; });
    }
  }

  Future<void> _unblock(({int userId, String name, String? avatar}) row) async {
    final ok = await GlassDialog.confirm(
      context,
      title: 'Débloquer ${row.name} ?',
      message: 'Vous pourrez de nouveau vous voir dans Explorer et dans les événements.',
      confirmLabel: 'Débloquer',
      isDestructive: false,
    );
    if (!ok || !mounted) return;
    try {
      await _service.unblock(row.userId);
      if (!mounted) return;
      FeedbackOverlay.showSuccess(context, title: 'Personne débloquée', subtitle: row.name);
      _load();
    } catch (e) {
      if (mounted) FeedbackOverlay.showError(context, title: 'Déblocage impossible', subtitle: getErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    final appBar = GlassAppBar(title: const Text('Personnes bloquées'));
    final top = appBar.preferredSize.height + MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      extendBodyBehindAppBar: true,
      appBar: appBar,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              edgeOffset: top,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, top + 8, 16, 32),
                children: [
                  Text(
                    "Une personne bloquée ne vous voit plus et vous ne la voyez plus, dans Explorer comme dans les événements. Elle n'en est pas prévenue.",
                    style: TextStyle(color: tokens.textSecondary, fontSize: KartType.secondary),
                  ),
                  const SizedBox(height: 12),
                  if (_error != null) Text(_error!, style: TextStyle(color: tokens.negative)),
                  if (_rows.isEmpty && _error == null)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('Aucune personne bloquée.', textAlign: TextAlign.center, style: TextStyle(color: tokens.textSecondary)),
                    ),
                  for (final row in _rows)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 20,
                        backgroundColor: tokens.activeBlueBackground,
                        backgroundImage: row.avatar != null ? CachedNetworkImageProvider(row.avatar!) : null,
                        child: row.avatar == null ? Text(row.name.isEmpty ? '?' : row.name[0].toUpperCase(), style: TextStyle(color: KartTokens.textColor(context, tokens.activeBlue))) : null,
                      ),
                      title: Text(row.name, style: TextStyle(color: tokens.textPrimary, fontWeight: FontWeight.w600)),
                      trailing: TextButton(onPressed: () => _unblock(row), child: const Text('Débloquer')),
                    ),
                ],
              ),
            ),
    );
  }
}
