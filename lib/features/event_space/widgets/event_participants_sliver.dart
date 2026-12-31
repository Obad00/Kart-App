import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/kart_buttons.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../core/theme/kart_type.dart';
import '../../../shared/widgets/app_search_bar.dart';
import '../../../shared/widgets/filter_pill_chip.dart';
import '../../../shared/widgets/social_row.dart';
import '../../explore/providers/connection_store.dart';
import '../../explore/widgets/connect_action_button.dart';
import '../../explore/widgets/member_connect_button.dart';
import '../../public_card/ui/public_card_page.dart';
import '../models/event_space_models.dart';
import '../providers/event_participants_controller.dart';
import 'report_sheet.dart';

/// Participants d'un événement, dans la page : recherche, catégories, puis une
/// ligne par personne. Seule liste de l'espace événement.
class EventParticipantsSliver extends StatelessWidget {
  final EventParticipantsController controller;

  const EventParticipantsSliver({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) => SliverMainAxisGroup(slivers: _slivers(context)),
      );

  List<Widget> _slivers(BuildContext context) {
    final tokens = KartTokens.of(context);
    final people = controller.people;
    final style = TextStyle(fontSize: KartType.secondary, height: 1.4, color: tokens.textSecondary);
    if (controller.loading || (controller.last == null && controller.error == null)) {
      return const [
        SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))),
      ];
    }
    if (controller.error != null) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(32, 28, 32, 0),
            child: Column(children: [
              Text(controller.error!, textAlign: TextAlign.center, style: TextStyle(color: tokens.textPrimary)),
              const SizedBox(height: 12),
              FilledButton(onPressed: controller.load, child: const Text('Réessayer')),
            ]),
          ),
        ),
      ];
    }
    // Personne du tout : rien à chercher.
    final nobody = people.isEmpty && !controller.isFiltered;
    return [
      if (controller.teamView)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tous les inscrits',
                    style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.sectionTitle, fontWeight: KartType.bold, color: tokens.textPrimary)),
                const SizedBox(height: 2),
                Text("En tant qu'organisateur, vous voyez tous les inscrits, visibles ou non.", style: style),
              ],
            ),
          ),
        ),
      if (!nobody) SliverToBoxAdapter(child: _tools(context)),
      if (people.isEmpty)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 0),
          sliver: SliverToBoxAdapter(
            child: Text(
              controller.search.text.trim().isNotEmpty
                  ? 'Aucun participant ne correspond à votre recherche.'
                  : controller.category != null
                      ? 'Aucun participant dans cette catégorie.'
                      : controller.teamView
                          ? "Aucun inscrit pour l'instant."
                          : "Aucun participant visible pour l'instant.",
              textAlign: TextAlign.center,
              style: style.copyWith(fontSize: KartType.body),
            ),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 4, 12, 0),
          sliver: SliverList.builder(itemCount: people.length, itemBuilder: (context, i) => _row(context, people[i])),
        ),
      if (controller.loadingMore)
        const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))),
    ];
  }

  Widget _tools(BuildContext context) {
    final categories = controller.last?.categories ?? const <String>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: AppSearchBar(fillColor: KartTokens.sheetBlock(context), controller: controller.search, hintText: 'Rechercher un participant', onChanged: controller.onSearch),
        ),
        if (categories.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                for (final c in [null, ...categories]) ...[
                  if (c != null) const SizedBox(width: 8),
                  FilterPillChip(label: c ?? 'Tous', active: controller.category == c, onTap: () => controller.setCategory(c)),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _row(BuildContext context, SpacePerson person) {
    final tokens = KartTokens.of(context);
    return InkWell(
      key: ValueKey('participant-${person.id}'),
      onTap: () => _openPerson(context, person),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            _Avatar(person: person, radius: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Même taille et même graisse que dans « Mes demandes ».
                  Text(person.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.cardTitle, height: 1.3, fontWeight: KartType.bold, color: tokens.textPrimary)),
                  if (person.subtitle.isNotEmpty)
                    Text(person.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: KartType.label, height: 1.4, color: tokens.textSecondary)),
                ],
              ),
            ),
            const SizedBox(width: 4),
            MemberConnectButton(
              userId: person.id,
              userName: person.name,
              initialStatus: person.connectionStatus,
              initialRequestId: person.connectionRequestId,
              onPhoto: false,
            ),
          ],
        ),
      ),
    );
  }

  /// Profil complet si la carte est publique ; sinon, et pour l'équipe qui
  /// organise, la petite fiche. Le profil ne reçoit aucune coordonnée d'ici.
  void _openPerson(BuildContext context, SpacePerson person) {
    // Sinon le clavier revient avec la liste.
    FocusManager.instance.primaryFocus?.unfocus();
    if (person.hasPublicCard && !controller.teamView) {
      _openCard(context, person);
    } else {
      _openSheet(context, person);
    }
  }

  Future<void> _openCard(BuildContext context, SpacePerson person) async {
    final link = ConnectionStore.instance.linkOf(person.id, fallback: person.connectionStatus, fallbackRequestId: person.connectionRequestId);
    final result = await Navigator.of(context).push<Object?>(MaterialPageRoute(
      builder: (_) => PublicCardPage(
        slug: person.cardSlug!,
        initialConnectionStatus: link.status,
        initialConnectionRequestId: link.requestId,
        eventCategory: person.category,
      ),
    ));
    if (result == PublicCardPage.blocked) controller.remove(person.id);
  }

  void _openSheet(BuildContext context, SpacePerson person) {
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
              if (controller.teamView && person.networkingVisible != null) ...[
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
                    _openCard(context, person);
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
                        if (blocked) controller.remove(person.id);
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
