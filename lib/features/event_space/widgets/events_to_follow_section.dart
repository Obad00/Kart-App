import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../shared/widgets/text_scale_clamp.dart';
import '../../explore/widgets/explore_section_header.dart';
import '../models/event_space_models.dart';
import '../services/event_space_service.dart';
import '../ui/event_space_page.dart';
import '../ui/my_events_page.dart';
import '../utils/event_space_logic.dart';

/// Explorer, « Événements à suivre » : événements publiés en cours et à
/// venir (sans ceux de sa propre entreprise), plus ceux déjà rejoints même
/// dépubliés, du plus proche au plus lointain. Masquée si vide.
class EventsToFollowSection extends StatefulWidget {
  const EventsToFollowSection({super.key});

  @override
  State<EventsToFollowSection> createState() => EventsToFollowSectionState();
}

class EventsToFollowSectionState extends State<EventsToFollowSection> {
  final _service = EventSpaceService();
  List<SpaceEvent> _events = const [];

  @override
  void initState() {
    super.initState();
    reload();
  }

  /// Tirer pour actualiser (Explorer).
  Future<void> reload() async {
    try {
      final results = await Future.wait([_service.explore(), _service.mine()]);
      if (!mounted) return;
      setState(() {
        _events = mergeEventsToFollow<SpaceEvent>(
          explore: results[0],
          mine: results[1], // déjà marqués « joined » par l'API
          id: (e) => e.id,
          ended: (e) => e.ended,
          startsAt: (e) => e.startsAt,
        );
      });
    } catch (_) {
      // Section discrète : rien n'est affiché si le chargement échoue.
    }
  }

  Future<void> _open(SpaceEvent event) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EventSpacePage(eventId: event.id, preview: event)));
    if (mounted) reload();
  }

  @override
  Widget build(BuildContext context) {
    if (_events.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExploreSectionHeader(
            title: 'Événements à suivre',
            subtitle: 'Rejoignez un événement avec son code',
            onSeeAll: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyEventsPage())),
          ),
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
      label: '${event.name}${event.joined ? ', inscrit·e' : ''}',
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
                    if (event.joined)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: tokens.activeBlue, borderRadius: BorderRadius.circular(10)),
                          child: Text('Inscrit·e', style: TextStyle(color: tokens.onActiveBlue, fontSize: 11, fontWeight: FontWeight.w800)),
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
                      Text(event.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, color: tokens.textPrimary)),
                      const Spacer(),
                      Text(eventDatesLabel(event.startsAtDate, event.endsAt), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: tokens.textSecondary)),
                      if (event.place != null)
                        Text(event.place!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: tokens.textSecondary)),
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
