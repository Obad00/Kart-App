import 'package:flutter/material.dart';

import '../../../core/theme/kart_type.dart';
import '../../../shared/utils/filled_text.dart';
import '../../../shared/widgets/fit_words_text.dart';
import '../models/community.dart';
import '../models/community_palette.dart';
import '../models/explore_user.dart';
import 'community_member_views.dart';

/// Haut de la page d'une communauté : couleur de la
/// communauté, nom, description,
/// membres et adhésion. Les boutons ronds sont posés par la page, pour
/// rester en place au défilement.
class CommunityHeader extends StatelessWidget {
  final String name;

  /// Null pendant le chargement : seul le nom est connu.
  final Community? community;
  final List<ExploreUser> members;
  final bool busy;
  final VoidCallback onJoin;
  final CommunityPalette palette;

  const CommunityHeader({
    super.key,
    required this.name,
    required this.community,
    required this.members,
    required this.busy,
    required this.onJoin,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final community = this.community;
    final description = filledText(community?.description);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: FitWordsText(
            name,
            maxLines: 3,
            shrinkToMaxLines: true,
            style: TextStyle(
                fontFamily: KartType.titles,
                fontSize: KartType.tabTitle,
                fontWeight: KartType.bold,
                height: 1.2,
                color: palette.text),
          ),
        ),
        if (description != null) ...[
          const SizedBox(height: 6),
          Text(description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: KartType.body, height: 1.4, color: palette.muted)),
        ],
        if (community != null) ...[
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 12,
              spacing: 12,
              children: [_people(community), _membership(community)],
            ),
          ),
        ],
      ],
    );
  }

  Widget _people(Community community) {
    final photos = members.where((m) => m.avatar?.isNotEmpty == true).take(community.isJoined ? 4 : 5).toList();
    const size = 36.0;
    const step = 22.0;
    final count = community.membersCount;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (photos.isNotEmpty) ...[
          ExcludeSemantics(
            child: SizedBox(
              height: size,
              width: size + (photos.length - 1) * step,
              child: Stack(children: [
                for (final (i, member) in photos.indexed)
                  Positioned(
                    left: i * step,
                    child: Container(
                      width: size,
                      height: size,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(color: palette.background, shape: BoxShape.circle),
                      child: ClipOval(
                        child: MemberPhoto(
                            avatar: member.avatar,
                            name: member.name,
                            color: const Color(0xFF6B7280),
                            initialsSize: 12),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text('$count ${count > 1 ? 'membres' : 'membre'}${community.isJoined && count > 1 ? ', dont vous' : ''}',
            style: TextStyle(fontSize: KartType.body, fontWeight: KartType.bold, color: palette.text)),
        ),
      ],
    );
  }

  Widget _membership(Community community) {
    if (community.isJoined) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_rounded, size: 16, color: palette.muted),
          const SizedBox(width: 5),
          Text('Membre', style: TextStyle(fontSize: KartType.secondary, color: palette.muted)),
        ],
      );
    }
    return FilledButton(
      onPressed: busy ? null : onJoin,
      style: FilledButton.styleFrom(
        backgroundColor: palette.button,
        foregroundColor: palette.onButton,
        disabledBackgroundColor: palette.button,
        disabledForegroundColor: palette.onButton,
        elevation: 0,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        shape: const StadiumBorder(),
      ),
      child: busy
          ? SizedBox.square(
              dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: palette.onButton))
          : const Text('Rejoindre', style: TextStyle(fontSize: KartType.body, fontWeight: KartType.bold)),
    );
  }
}
