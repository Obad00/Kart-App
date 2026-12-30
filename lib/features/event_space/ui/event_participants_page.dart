import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../shared/widgets/app_search_bar.dart';
import '../../../shared/widgets/filter_pill_chip.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/social_row.dart';
import '../../explore/models/explore_user.dart';
import '../../explore/providers/connection_store.dart';
import '../../explore/widgets/connect_action_button.dart';
import '../../public_card/ui/public_card_page.dart';
import '../models/event_space_models.dart';
import '../services/event_space_service.dart';
import '../widgets/report_sheet.dart';
import 'event_visibility_sheet.dart';
import '../../../core/theme/kart_type.dart';
import '../../../core/theme/kart_buttons.dart';

/// Participants d'un événement : règle réciproque appliquée par le serveur
/// (seuls les participants visibles se voient ; l'organisateur voit tout le
/// monde). Recherche, filtre par catégorie, pagination ; aucun export.
class EventParticipantsPage extends StatefulWidget {
  final int eventId;
  final String eventName;

  const EventParticipantsPage({super.key, required this.eventId, required this.eventName});

  @override
  State<EventParticipantsPage> createState() => _EventParticipantsPageState();
}

class _EventParticipantsPageState extends State<EventParticipantsPage> {
  final _service = EventSpaceService();
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  final List<SpacePerson> _people = [];
  ParticipantsPage? _last;
  String? _category;
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) _loadMore();
    });
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // Seule la dernière demande compte : une recherche lente ne doit pas
  // remplacer la liste rétablie par la croix.
  int _request = 0;

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = _people.isEmpty;
      _error = null;
    });
    try {
      final page = await _service.participants(widget.eventId, search: _search.text.trim(), category: _category);
      if (!mounted || request != _request) return;
      setState(() {
        _last = page;
        _people
          ..clear()
          ..addAll(page.people);
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = getErrorMessage(e, fallback: 'Les participants ne sont pas disponibles.');
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    final last = _last;
    if (_loadingMore || last == null || last.currentPage >= last.lastPage) return;
    final request = _request;
    setState(() => _loadingMore = true);
    try {
      final page = await _service.participants(widget.eventId, search: _search.text.trim(), category: _category, page: last.currentPage + 1);
      if (!mounted || request != _request) return;
      setState(() {
        _last = page;
        final known = _people.map((p) => p.id).toSet();
        _people.addAll(page.people.where((p) => !known.contains(p.id)));
      });
    } catch (_) {
      // La page suivante sera retentée au prochain défilement.
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    // Champ vidé (croix) : la liste revient tout de suite.
    if (value.trim().isEmpty) {
      _load();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  Future<void> _activateVisibility() async {
    final activated = await showVisibilitySheet(context, eventId: widget.eventId);
    if (activated && mounted) _load();
  }

  /// Profil complet si la carte est publique ; sinon, et pour l'équipe qui
  /// organise, la petite fiche. Le profil ne reçoit aucune coordonnée d'ici.
  void _openPerson(SpacePerson person) {
    // Sinon le clavier revient avec la liste.
    FocusManager.instance.primaryFocus?.unfocus();
    if (person.hasPublicCard && _last?.teamView != true) {
      _openCard(person);
    } else {
      _openSheet(person);
    }
  }

  Future<void> _openCard(SpacePerson person) async {
    final link = ConnectionStore.instance.linkOf(person.id, fallback: person.connectionStatus, fallbackRequestId: person.connectionRequestId);
    final result = await Navigator.of(context).push<Object?>(MaterialPageRoute(
      builder: (_) => PublicCardPage(
        slug: person.cardSlug!,
        initialConnectionStatus: link.status,
        initialConnectionRequestId: link.requestId,
        eventCategory: person.category,
      ),
    ));
    if (result == PublicCardPage.blocked) _remove(person);
  }

  void _remove(SpacePerson person) {
    if (mounted) setState(() => _people.removeWhere((p) => p.id == person.id));
  }

  void _openSheet(SpacePerson person) {
    final tokens = KartTokens.of(context);
    final links = socialLinks(person.fields);
    showModalBottomSheet(
      context: context,
      backgroundColor: tokens.sheetBackground,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: _Avatar(person: person, radius: 36)),
              const SizedBox(height: 12),
              Text(person.name, textAlign: TextAlign.center, style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.sectionTitle, fontWeight: FontWeight.w600, color: tokens.textPrimary)),
              if (person.subtitle.isNotEmpty)
                Text(person.subtitle, textAlign: TextAlign.center, style: TextStyle(color: tokens.textSecondary)),
              if (person.category != null)
                Text(person.category!, textAlign: TextAlign.center, style: TextStyle(color: tokens.textSecondary, fontSize: KartType.label)),
              if (_last?.teamView == true && person.networkingVisible != null) ...[
                const SizedBox(height: 6),
                Text(
                  [person.networkingVisible! ? 'Visible pour le networking' : 'Non visible des autres participants', if (person.entrySourceLabel != null) person.entrySourceLabel!].join(' · '),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: tokens.textSecondary, fontSize: KartType.label),
                ),
              ],
              const SizedBox(height: 12),
              if (links.isNotEmpty) ...[
                SocialRow(links: links, alignment: Alignment.center),
                const SizedBox(height: 12),
              ],
              // Coordonnées : l'API ne les donne qu'à l'équipe qui organise.
              for (final key in const ['phone', 'email'])
                if (person.fields[key] case final value?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SelectableText(value, textAlign: TextAlign.center, style: TextStyle(fontSize: KartType.body, color: tokens.textPrimary)),
                  ),
              const SizedBox(height: 4),
              SizedBox(
                height: KartButtons.heightOf(context),
                child: ConnectActionButton(
                  userId: person.id,
                  userName: person.name,
                  initialStatus: person.connectionStatus,
                  initialRequestId: person.connectionRequestId,
                  fullWidth: true,
                ),
              ),
              if (person.hasPublicCard) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size.fromHeight(KartButtons.heightOf(context)),
                  ),
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    _openCard(person);
                  },
                  child: const Text('Voir la carte'),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      style: TextButton.styleFrom(foregroundColor: tokens.textPrimary),
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        showReportSheet(context, targetType: 'user', targetId: person.id, targetName: person.name);
                      },
                      child: const Text('Signaler'),
                    ),
                  ),
                  Expanded(
                    child: TextButton(
                      style: TextButton.styleFrom(foregroundColor: tokens.negative),
                      onPressed: () async {
                        Navigator.of(sheetContext).pop();
                        final blocked = await confirmAndBlock(context, userId: person.id, name: person.name);
                        if (blocked) _remove(person);
                      },
                      child: const Text('Bloquer'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    final appBar = GlassAppBar(title: Text(widget.eventName));
    final top = appBar.preferredSize.height + MediaQuery.of(context).padding.top;
    final last = _last;

    Widget content;
    if (_loading) {
      content = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      content = ListView(children: [
        Padding(
          padding: const EdgeInsets.all(32),
          child: Column(children: [
            Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: tokens.textPrimary)),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Réessayer')),
          ]),
        ),
      ]);
    } else if (last?.optInRequired == true) {
      content = ListView(children: [
        Padding(
          padding: const EdgeInsets.all(28),
          child: Column(children: [
            Icon(Icons.visibility_off_outlined, size: 40, color: tokens.textSecondary),
            const SizedBox(height: 12),
            Text(last!.message ?? 'Activez votre visibilité pour voir les participants.', textAlign: TextAlign.center, style: TextStyle(color: tokens.textPrimary)),
            const SizedBox(height: 16),
            FilledButton(onPressed: _activateVisibility, child: const Text('Activer ma visibilité')),
          ]),
        ),
      ]);
    } else {
      content = ListView.builder(
        controller: _scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        itemCount: _people.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                last?.teamView == true
                    ? "En tant qu'organisateur, vous voyez tous les inscrits, y compris ceux qui n'ont pas activé leur visibilité."
                    : _people.isEmpty && _search.text.trim().isNotEmpty
                        ? 'Aucun participant ne correspond à votre recherche.'
                    : _people.isEmpty
                        ? "Aucun participant visible pour l'instant."
                        : 'Participants qui ont activé leur visibilité.',
                style: TextStyle(fontSize: KartType.label, color: tokens.textSecondary),
              ),
            );
          }
          if (index == _people.length + 1) {
            return _loadingMore ? const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())) : const SizedBox.shrink();
          }
          final person = _people[index - 1];
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(vertical: 2),
            leading: _Avatar(person: person, radius: 22),
            // Même taille et même graisse que dans « Mes demandes ».
            title: Text(person.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.cardTitle, fontWeight: FontWeight.w600, color: tokens.textPrimary)),
            subtitle: person.subtitle.isEmpty ? null : Text(person.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: KartType.label, color: tokens.textSecondary)),
            trailing: ListenableBuilder(
              listenable: ConnectionStore.instance,
              builder: (_, __) => ConnectionStore.instance.linkOf(person.id, fallback: person.connectionStatus).status == ConnectionStatus.contact
                  ? Icon(Icons.check_circle_rounded, color: tokens.activeBlue)
                  : const Icon(Icons.chevron_right_rounded),
            ),
            onTap: () => _openPerson(person),
          );
        },
      );
    }

    final categories = last?.categories ?? const <String>[];
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      extendBodyBehindAppBar: true,
      appBar: appBar,
      body: Padding(
        padding: EdgeInsets.only(top: top),
        child: Column(
          children: [
            if (last?.optInRequired != true) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: AppSearchBar(controller: _search, hintText: 'Rechercher un participant', onChanged: _onSearch),
              ),
              if (categories.isNotEmpty)
                SizedBox(
                  height: FilterPillChip.heightOf(context),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final c in [null, ...categories])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterPillChip(
                            label: c ?? 'Tous',
                            active: _category == c,
                            onTap: () {
                              setState(() => _category = c);
                              _load();
                            },
                          ),
                        ),
                    ],
                  ),
                ),
            ],
            Expanded(child: RefreshIndicator(onRefresh: _load, child: content)),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final SpacePerson person;
  final double radius;

  const _Avatar({required this.person, required this.radius});

  @override
  Widget build(BuildContext context) {
    final initial = person.name.isEmpty ? '?' : person.name[0].toUpperCase();
    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: KartTokens.initialsBackground(context),
      child: Text(initial, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
    );
    if (person.avatar == null) return fallback;
    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: person.avatar!,
        width: radius * 2,
        height: radius * 2,
        fit: BoxFit.cover,
        errorWidget: (_, __, ___) => fallback,
      ),
    );
  }
}
