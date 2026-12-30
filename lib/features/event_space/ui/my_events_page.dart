import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../models/event_space_models.dart';
import '../services/event_space_service.dart';
import '../widgets/events_to_follow_section.dart';
import 'event_space_page.dart';
import '../../../core/theme/kart_type.dart';

/// « Tout voir » : mes événements (rejoints, même dépubliés ou terminés),
/// puis tous les événements publiés, page par page (en cours, à venir, puis
/// terminés en dernier). Tirer pour actualiser ; erreur avec « Réessayer ».
class MyEventsPage extends StatefulWidget {
  const MyEventsPage({super.key, this.service});

  /// Pour les tests.
  final EventSpaceService? service;

  @override
  State<MyEventsPage> createState() => _MyEventsPageState();
}

class _MyEventsPageState extends State<MyEventsPage> {
  late final EventSpaceService _service = widget.service ?? EventSpaceService();
  final _scroll = ScrollController();
  List<SpaceEvent> _mine = const [];
  List<SpaceEvent> _explore = const [];
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _page = 1;

  static const _perPage = 20;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _loadMore();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final results = await Future.wait([_service.mine(), _service.explorePage(perPage: _perPage)]);
      if (!mounted) return;
      final mine = results[0] as List<SpaceEvent>;
      final first = results[1] as ({List<SpaceEvent> events, bool hasMore});
      setState(() {
        _mine = mine;
        _explore = _withoutMine(first.events);
        _hasMore = first.hasMore;
        _page = 1;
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

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _error != null) return;
    setState(() => _loadingMore = true);
    try {
      final next = await _service.explorePage(page: _page + 1, perPage: _perPage);
      if (!mounted) return;
      final known = _explore.map((e) => e.id).toSet();
      setState(() {
        _explore = [..._explore, ..._withoutMine(next.events).where((e) => !known.contains(e.id))];
        _hasMore = next.hasMore;
        _page += 1;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = getErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  List<SpaceEvent> _withoutMine(List<SpaceEvent> events) {
    final mineIds = _mine.map((e) => e.id).toSet();
    return events.where((e) => !mineIds.contains(e.id)).toList();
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

    Widget title(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 10),
          child: Text(text, style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.sectionTitle, fontWeight: FontWeight.w600, color: tokens.textPrimary)),
        );
    Widget card(SpaceEvent e) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SizedBox(
            height: 196,
            child: SpaceEventCard(event: e, width: double.infinity, onTap: () => _open(e)),
          ),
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
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, top, 16, 32),
                children: [
                  if (_mine.isNotEmpty) ...[title('Mes événements'), ..._mine.map(card)],
                  if (_explore.isNotEmpty) ...[title('Tous les événements'), ..._explore.map(card)],
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: tokens.negative)),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            key: const Key('events-page-retry'),
                            onPressed: _explore.isEmpty && _mine.isEmpty ? _load : () {
                              setState(() => _error = null);
                              _loadMore();
                            },
                            child: const Text('Réessayer'),
                          ),
                        ],
                      ),
                    )
                  else if (_hasMore)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Center(
                        child: _loadingMore
                            ? const CircularProgressIndicator()
                            : OutlinedButton(onPressed: _loadMore, child: const Text('Voir plus')),
                      ),
                    ),
                  if (_mine.isEmpty && _explore.isEmpty && _error == null)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text('Aucun événement à venir pour le moment', textAlign: TextAlign.center, style: TextStyle(color: tokens.textSecondary)),
                    ),
                ],
              ),
            ),
    );
  }
}
