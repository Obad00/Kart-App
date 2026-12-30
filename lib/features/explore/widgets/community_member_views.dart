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

/// Fonds unis des membres sans photo : jamais deux voisins de la même
/// couleur, à côté comme au-dessus, dans la grille comme dans la liste.
const _flatColors = [KartTokens.night, Color(0xFF3B82F6), Color(0xFF6B7280)];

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

/// Variante 1 : deux colonnes, grande photo carrée.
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
                    color: _flatColors[index % _flatColors.length],
                    initialsSize: 44,
                  ),
                ),
                Positioned(right: 6, bottom: 6, child: MemberConnectButton(user: user)),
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

/// Variante 2 : lignes blanches séparées par de l'espace.
class CommunityMembersList extends StatelessWidget {
  final List<ExploreUser> members;

  const CommunityMembersList({super.key, required this.members});

  @override
  Widget build(BuildContext context) => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverList.separated(
          itemCount: members.length,
          separatorBuilder: (_, __) => const SizedBox(height: 18),
          itemBuilder: _line,
        ),
      );

  Widget _line(BuildContext context, int index) {
    final user = members[index];
    final tokens = KartTokens.of(context);
    final work = [filledText(user.jobTitle), filledText(user.company)].nonNulls.join(' · ');
    return GestureDetector(
      key: ValueKey('member-${user.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _openProfile(context, user),
      child: LayoutBuilder(builder: (context, constraints) {
        // Petit écran ou texte agrandi : le rond remplace « Se connecter »,
        // sinon il ne resterait pas assez de place pour le nom.
        final scale = MediaQuery.textScalerOf(context).scale(100) / 100;
        final roomy = constraints.maxWidth - 56 - 14 - 12 - 114 * scale >= 120 * scale;
        return Row(
          children: [
            ClipOval(
              child: SizedBox.square(
                dimension: 56,
                child: MemberPhoto(
                  avatar: user.avatar,
                  name: user.name,
                  color: _flatColors[index % _flatColors.length],
                  initialsSize: 19,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                  if (work.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(work,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: KartType.secondary, color: tokens.textSecondary)),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            MemberConnectButton(user: user, showLabel: roomy),
          ],
        );
      }),
    );
  }
}
