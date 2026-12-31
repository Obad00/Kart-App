import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../core/theme/kart_type.dart';
import '../../explore/widgets/community_member_views.dart' show OverlappingFaces;
import '../models/event_space_models.dart';
import '../utils/event_space_logic.dart';
import 'events_to_follow_section.dart' show EventTag;

/// Identité de l'événement : nom, édition, organisateur, date et lieu.
class EventHeader extends StatelessWidget {
  final EventSpaceDetail detail;

  /// Posée sur le nom : la barre du haut l'affiche quand il est passé dessous.
  final Key? nameKey;
  final VoidCallback? onPlace;
  final VoidCallback? onWebsite;

  /// Thème de l'événement, sous son nom.
  final String? theme;

  const EventHeader({super.key, required this.detail, this.nameKey, this.onPlace, this.onWebsite, this.theme});

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    final event = detail.event;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final starts = event.startsAtDate, ends = event.endsAt;
    final hours = eventHoursLabel(starts, ends);
    final place = detail.place;
    final blocks = [
      if (starts != null)
        _Block(
          icon: Icons.event_rounded,
          label: 'Date',
          value: eventDatesLabel(_asEntered(starts), ends == null ? null : _asEntered(ends)),
          detail: hours.isEmpty ? null : hours,
        ),
      if (place.isNotEmpty)
        _Block(
          icon: Icons.place_outlined,
          label: 'Lieu',
          value: place,
          detail: onPlace == null ? null : 'Itinéraire',
          onTap: onPlace,
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(event.name,
            key: nameKey,
            style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.tabTitle, height: 1.2, fontWeight: KartType.bold, color: tokens.textPrimary)),
        if (theme != null) ...[
          const SizedBox(height: 6),
          Text(theme!, style: TextStyle(fontSize: KartType.body, height: 1.4, color: tokens.textSecondary)),
        ],
        if (event.editionLabel != null || (event.registrationFull && !detail.ended)) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (event.editionLabel != null)
                Text(event.editionLabel!, style: TextStyle(fontSize: KartType.body, fontWeight: FontWeight.w500, color: tokens.textPrimary)),
              if (event.registrationFull && !detail.ended)
                EventTag(label: 'Complet', background: dark ? Colors.white : KartTokens.night, foreground: dark ? KartTokens.night : Colors.white),
            ],
          ),
        ],
        if (event.organizerName != null) ...[const SizedBox(height: 12), _organizer(tokens, event)],
        if (blocks.isNotEmpty) ...[
          const SizedBox(height: 16),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, block) in blocks.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: block),
                ],
              ],
            ),
          ),
        ],
        if (onWebsite != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onWebsite,
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: const Text("Site de l'événement"),
          ),
        ],
      ],
    );
  }

  /// Date telle que saisie, comme l'heure : pas de changement de fuseau.
  static DateTime _asEntered(DateTime date) {
    final d = date.toUtc();
    return DateTime(d.year, d.month, d.day);
  }

  Widget _organizer(KartTokens tokens, SpaceEvent event) => Row(
        children: [
          Container(
            width: 36,
            height: 36,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: tokens.softBorder)),
            child: event.organizerLogoUrl == null
                ? const Icon(Icons.business_rounded, size: 20, color: KartTokens.night)
                : CachedNetworkImage(
                    imageUrl: event.organizerLogoUrl!,
                    fit: BoxFit.contain,
                    errorWidget: (_, __, ___) => const Icon(Icons.business_rounded, size: 20, color: KartTokens.night),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Organisé par ${event.organizerName}',
                style: TextStyle(fontSize: KartType.body, height: 1.35, color: tokens.textSecondary)),
          ),
        ],
      );
}

/// Petit bloc : icône, valeur, puis une ligne de détail.
class _Block extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? detail;
  final VoidCallback? onTap;

  const _Block({required this.icon, required this.label, required this.value, this.detail, this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    final radius = BorderRadius.circular(16);
    return Semantics(
      button: onTap != null,
      container: true,
      child: Material(
        color: KartTokens.sheetBlock(context),
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 18, color: tokens.textPrimary),
                    const SizedBox(width: 6),
                    Expanded(child: Text(label, maxLines: 1, style: TextStyle(fontSize: KartType.label, color: tokens.textSecondary))),
                  ],
                ),
                const SizedBox(height: 6),
                Text(value,
                    style: TextStyle(fontSize: KartType.body, height: 1.3, fontWeight: KartType.bold, color: tokens.textPrimary)),
                if (detail != null) ...[
                  const SizedBox(height: 4),
                  Text(detail!,
                      style: TextStyle(
                          fontSize: KartType.secondary,
                          height: 1.3,
                          fontWeight: onTap == null ? FontWeight.w400 : KartType.bold,
                          color: onTap == null ? tokens.textSecondary : KartTokens.readableBlue(context))),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Visages superposés et nombre de participants.
class EventFaces extends StatelessWidget {
  static const _max = 5;

  final List<SpacePerson> people;
  final int total;

  /// Équipe qui organise : tous les inscrits, visibles ou non.
  final bool team;
  final Color background;

  const EventFaces({super.key, required this.people, required this.total, required this.team, required this.background});

  @override
  Widget build(BuildContext context) {
    // Les photos d'abord ; des initiales s'il en manque.
    final shown = [...people.where((p) => p.avatar != null), ...people.where((p) => p.avatar == null)].take(_max);
    final plural = total > 1 ? 's' : '';
    return Row(
      children: [
        OverlappingFaces(people: [for (final p in shown) (avatar: p.avatar, name: p.name)], ring: background),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            team ? '$total inscrit$plural' : '$total participant$plural visible$plural',
            style: TextStyle(fontSize: KartType.body, fontWeight: KartType.bold, color: KartTokens.of(context).textPrimary),
          ),
        ),
      ],
    );
  }
}
