import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/network/api_endpoints.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../core/theme/kart_type.dart';
import '../../../shared/utils/filled_text.dart';
import '../../../shared/utils/initials.dart';
import '../../../shared/widgets/fit_words_text.dart';
import '../../public_card/ui/public_card_page.dart';
import '../models/explore_user.dart';
import '../providers/connection_store.dart';
import 'member_connect_button.dart';

/// Fond uni d'un membre sans photo : jamais deux voisins de la même couleur,
/// à côté comme au-dessus.
Color _flatColor(BuildContext context, int index) =>
    [KartTokens.initialsBackground(context), const Color(0xFF3B82F6), const Color(0xFF6B7280)][index % 3];

void _openProfile(BuildContext context, ExploreUser user) {
  final slug = user.cardSlug;
  if (slug == null || slug.isEmpty) return;
  final link = ConnectionStore.instance.linkOf(user.id,
      fallback: user.connectionStatus, fallbackRequestId: user.connectionRequestId);
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PublicCardPage(
        slug: slug,
        initialConnectionStatus: link.status,
        initialConnectionRequestId: link.requestId,
      ),
    ),
  );
}

/// Photo cadrée vers le visage, ou initiales sur un fond uni.
class MemberPhoto extends StatelessWidget {
  final String? avatar;
  final String name;
  final Color color;
  final double initialsSize;

  const MemberPhoto(
      {super.key, required this.avatar, required this.name, required this.color, required this.initialsSize});

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: color,
      child: Center(
        child: ExcludeSemantics(
          child: Text(
            getInitials(name),
            textScaler: TextScaler.noScaling,
            style: TextStyle(
                fontFamily: KartType.titles,
                fontSize: initialsSize,
                fontWeight: KartType.bold,
                color: Colors.white),
          ),
        ),
      ),
    );
    final path = avatar;
    if (path == null || path.isEmpty) return fallback;
    return CachedNetworkImage(
      imageUrl: path.startsWith('http') ? path : '${ApiEndpoints.storageUrl}/$path',
      fit: BoxFit.cover,
      alignment: const Alignment(0, -0.6),
      // Une communauté peut compter des centaines de photos.
      memCacheWidth: 600,
      fadeInDuration: const Duration(milliseconds: 200),
      placeholder: (_, __) => fallback,
      errorWidget: (_, __, ___) => fallback,
    );
  }
}

/// Visages superposés, cerclés de la couleur du fond.
class OverlappingFaces extends StatelessWidget {
  static const double size = 36;
  static const double step = 22;

  final List<({String? avatar, String name})> people;
  final Color ring;

  const OverlappingFaces({super.key, required this.people, required this.ring});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          height: size,
          width: size + (people.length - 1) * step,
          child: Stack(children: [
            for (final (i, person) in people.indexed)
              Positioned(
                left: i * step,
                child: Container(
                  width: size,
                  height: size,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
                  child: ClipOval(
                    child: MemberPhoto(
                        avatar: person.avatar, name: person.name, color: const Color(0xFF6B7280), initialsSize: KartType.label),
                  ),
                ),
              ),
          ]),
        ),
      );
}

/// Membres sur deux colonnes, grande photo carrée.
class CommunityMembersGrid extends StatelessWidget {
  final List<ExploreUser> members;

  const CommunityMembersGrid({super.key, required this.members});

  @override
  Widget build(BuildContext context) => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverList.separated(
          itemCount: (members.length / 2).ceil(),
          separatorBuilder: (_, __) => const SizedBox(height: 20),
          // Des rangées, pas une grille à hauteur fixe : un nom long prend la
          // place qu'il lui faut.
          itemBuilder: (context, row) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = row * 2; i < row * 2 + 2; i++) ...[
                if (i.isOdd) const SizedBox(width: 14),
                Expanded(child: i < members.length ? _cell(context, i) : const SizedBox()),
              ],
            ],
          ),
        ),
      );

  Widget _cell(BuildContext context, int index) {
    final user = members[index];
    final tokens = KartTokens.of(context);
    final job = filledText(user.jobTitle);
    final company = filledText(user.company);
    return GestureDetector(
      key: ValueKey('member-${user.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _openProfile(context, user),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: MemberPhoto(
                    avatar: user.avatar,
                    name: user.name,
                    color: _flatColor(context, index),
                    initialsSize: 44,
                  ),
                ),
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: MemberConnectButton(
                    userId: user.id,
                    userName: user.name,
                    initialStatus: user.connectionStatus,
                    initialRequestId: user.connectionRequestId,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          FitWordsText(
            user.name,
            maxLines: 2,
            minFontSize: KartType.label,
            style: TextStyle(
                fontFamily: KartType.titles,
                fontSize: KartType.cardTitle,
                fontWeight: KartType.bold,
                height: 1.25,
                color: tokens.textPrimary),
          ),
          if (job != null) ...[
            const SizedBox(height: 3),
            Text(job,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: KartType.secondary, color: tokens.textPrimary)),
          ],
          if (company != null) ...[
            const SizedBox(height: 1),
            Text(company,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: KartType.secondary, color: tokens.textSecondary)),
          ],
        ],
      ),
    );
  }
}
