import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../shared/widgets/text_scale_clamp.dart';
import '../../explore/widgets/explore_section_header.dart';
import '../models/event_space_models.dart';
import '../services/event_space_service.dart';
import '../ui/event_space_page.dart';
import '../ui/my_events_page.dart';
import '../utils/event_space_logic.dart';
import '../../../core/theme/kart_type.dart';

/// Explorer, « Événements » : événements publiés et non bloqués pour tous
/// les comptes (ceux de sa propre entreprise compris, « Votre événement »),
/// plus ceux déjà rejoints même dépubliés. En cours et à venir d'abord, puis
/// les terminés en dernier. Erreur affichée avec « Réessayer » ; liste vide :
/// « Aucun événement à venir pour le moment ».
class EventsToFollowSection extends StatefulWidget {
  const EventsToFollowSection({super.key, this.service});

  /// Pour les tests.
  final EventSpaceService? service;

  @override
  State<EventsToFollowSection> createState() => EventsToFollowSectionState();
}

class EventsToFollowSectionState extends State<EventsToFollowSection> {
  late final EventSpaceService _service = widget.service ?? EventSpaceService();
  List<SpaceEvent> _events = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    reload();
  }

  /// Tirer pour actualiser (Explorer).
  Future<void> reload() async {
    if (mounted) setState(() => _error = null);
    try {
      final results = await Future.wait([
        _service.explorePage(perPage: 12).then((page) => page.events),
        _service.mine(),
      ]);
      if (!mounted) return;
      setState(() {
        _events = mergeEventsToFollow<SpaceEvent>(
          explore: results[0],
          mine: results[1], // déjà marqués « joined » par l'API
          id: (e) => e.id,
          ended: (e) => e.ended,
          startsAt: (e) => e.startsAt,
        );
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

  Future<void> _open(SpaceEvent event) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EventSpacePage(eventId: event.id, preview: event)));
    if (mounted) reload();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    final hasUpcoming = _events.any((e) => !e.ended);
    Widget message(String text, {bool retry = false}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: tokens.softFill,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: tokens.softBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: TextStyle(color: tokens.textSecondary)),
                if (retry) ...[
                  const SizedBox(height: 10),
                  OutlinedButton(key: const Key('events-retry'), onPressed: reload, child: const Text('Réessayer')),
                ],
              ],
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExploreSectionHeader(
            title: 'Événements',
            subtitle: 'Rejoignez un événement avec son code',
            onSeeAll: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyEventsPage())),
          ),
          if (_loading)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            message(_error!, retry: true)
          else ...[
            if (!hasUpcoming) message('Aucun événement à venir pour le moment'),
            if (_events.isNotEmpty) ...[
              if (!hasUpcoming) const SizedBox(height: 10),
              SizedBox(
                height: TextScaleClamp.grow(context, 196),
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: _events.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) => SpaceEventCard(event: _events[index], onTap: () => _open(_events[index])),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class SpaceEventCard extends StatelessWidget {
  final SpaceEvent event;
  final VoidCallback onTap;
  final double width;

  const SpaceEventCard({super.key, required this.event, required this.onTap, this.width = 200});

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    return Semantics(
      button: true,
      label: '${event.name}${event.ended ? ', terminé' : (event.registrationFull ? ', complet' : '')}${event.isOwn ? ', votre événement' : (event.joined ? ', inscrit·e' : '')}',
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          width: width,
          decoration: BoxDecoration(
            color: tokens.softFill,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: tokens.softBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 92,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (event.imageUrl != null)
                      CachedNetworkImage(imageUrl: event.imageUrl!, fit: BoxFit.cover, errorWidget: (_, __, ___) => Container(color: tokens.activeBlueBackground))
                    else
                      Container(color: tokens.activeBlueBackground, child: Icon(Icons.event_rounded, color: tokens.activeBlue, size: 32)),
                    Positioned(
                      top: 8,
                      left: 8,
                      right: 8,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (event.ended) EventTag(label: 'Terminé', background: tokens.textPrimary.withValues(alpha: 0.75), foreground: Theme.of(context).colorScheme.surface)
                          else if (event.status == 'ongoing') EventTag(label: 'En cours', background: tokens.positive, foreground: Colors.white),
                          if (event.registrationFull && !event.ended) EventTag(label: 'Complet', background: tokens.textPrimary, foreground: Theme.of(context).colorScheme.surface),
                          if (event.isOwn) EventTag(label: 'Votre événement', background: tokens.activeBlue, foreground: tokens.onActiveBlue)
                          else if (event.joined) EventTag(label: 'Inscrit·e', background: tokens.activeBlue, foreground: tokens.onActiveBlue),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(event.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600, color: tokens.textPrimary)),
                      const Spacer(),
                      Text(eventDatesLabel(event.startsAtDate, event.endsAt), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: KartType.label, color: tokens.textSecondary)),
                      if (event.place != null)
                        Text(event.place!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: KartType.label, color: tokens.textSecondary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Étiquette d'état (« En cours », « Complet », « Terminé »…).
class EventTag extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;

  const EventTag({super.key, required this.label, required this.background, required this.foreground});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(10)),
        child: Text(label, style: TextStyle(color: foreground, fontSize: KartType.label, fontWeight: FontWeight.w600)),
      );
}
