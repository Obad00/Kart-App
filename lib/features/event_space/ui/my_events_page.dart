import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../models/event_space_models.dart';
import '../services/event_space_service.dart';
import '../widgets/events_to_follow_section.dart';
import 'event_space_page.dart';

/// Tous les événements : à suivre (publiés) et ceux que j'ai rejoints,
/// même dépubliés ou terminés.
class MyEventsPage extends StatefulWidget {
  const MyEventsPage({super.key});

  @override
  State<MyEventsPage> createState() => _MyEventsPageState();
}

class _MyEventsPageState extends State<MyEventsPage> {
  final _service = EventSpaceService();
  List<SpaceEvent> _mine = const [];
  List<SpaceEvent> _explore = const [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([_service.mine(), _service.explore()]);
      if (!mounted) return;
      final mineIds = results[0].map((e) => e.id).toSet();
      setState(() {
        _mine = results[0];
        _explore = results[1].where((e) => !mineIds.contains(e.id)).toList();
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = getErrorMessage(e);
        _loading = false;
      });
    }
  }

  Future<void> _open(SpaceEvent e) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EventSpacePage(eventId: e.id, preview: e)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    final appBar = GlassAppBar(title: const Text('Événements'));
    final top = appBar.preferredSize.height + MediaQuery.of(context).padding.top;

    Widget section(String title, List<SpaceEvent> events) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 16, 0, 10),
              child: Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: tokens.textPrimary)),
            ),
            for (final e in events)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SizedBox(
                  height: 196,
                  child: SpaceEventCard(event: e, width: double.infinity, onTap: () => _open(e)),
                ),
              ),
          ],
        );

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
                padding: EdgeInsets.fromLTRB(16, top, 16, 32),
                children: [
                  if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Text(_error!, style: TextStyle(color: tokens.negative))),
                  if (_mine.isNotEmpty) section('Mes événements', _mine),
                  if (_explore.isNotEmpty) section('Événements à suivre', _explore),
                  if (_mine.isEmpty && _explore.isEmpty && _error == null)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text('Aucun événement pour le moment.', textAlign: TextAlign.center, style: TextStyle(color: tokens.textSecondary)),
                    ),
                ],
              ),
            ),
    );
  }
}
