import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../shared/utils/initials.dart';
import '../../public_card/ui/public_card_page.dart';
import '../models/explore_user.dart';
import 'connect_action_button.dart';
import '../../../core/theme/kart_type.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../shared/widgets/text_scale_clamp.dart';
import '../../../core/theme/kart_buttons.dart';

const _cardWidth = 156.0;

/// Carte "portrait" d'un profil — photo en tête, nom (+ badge "profil
/// complet"), poste, entreprise (ou ville pour "Professionnels près de
/// vous"), bouton "Se connecter" pleine largeur. Utilisée par tous les
/// carrousels horizontaux de la page Explorer (refonte) : Recommandés,
/// Certifiés, Votre secteur, Nouveaux profils, Près de vous, Cette
/// semaine — cf. maquette fournie. Distincte de [ExploreUserRow] (rangée
/// compacte de la liste "Voir tout"/AllProfilesPage).
class ExploreProfileCard extends StatelessWidget {
  final ExploreUser user;

  /// Remplace la ligne "entreprise" par la ville (avec une icône de
  /// localisation) — utilisé par "Professionnels près de vous", où le
  /// poste reste affiché normalement (2e ligne) mais la ville partagée
  /// prend la place de l'entreprise (3e ligne), plus pertinente ici.
  final bool showCityInsteadOfCompany;

  const ExploreProfileCard({
    super.key,
    required this.user,
    this.showCityInsteadOfCompany = false,
  });

  static const _nameStyle = TextStyle(
    fontFamily: KartType.titles,
    fontSize: KartType.body,
    fontWeight: KartType.bold,
    height: 1.25,
  );

  /// Hauteur commune d'un carrousel : une seconde ligne de nom n'est prévue
  /// que si un des noms en a besoin. Les boutons restent alignés en bas.
  static double heightFor(BuildContext context, Iterable<ExploreUser> users) {
    final scaler = MediaQuery.textScalerOf(context);
    var lines = 1;
    for (final user in users) {
      final painter = TextPainter(
        text: TextSpan(text: user.name, style: _nameStyle),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 2,
        // Marges de la carte et badge « profil complet ».
      )..layout(maxWidth: _cardWidth - 22 - (user.hasCompleteProfile ? 16 : 0));
      if (painter.computeLineMetrics().length > 1) lines = 2;
      painter.dispose();
      if (lines == 2) break;
    }
    // 150 : photo et marges ; puis bouton, nom, métier et entreprise.
    final text = scaler.scale(KartType.body) * 1.25 * lines + scaler.scale(KartType.label) * 1.4 * 2;
    return (150 + TextScaleClamp.grow(context, KartButtons.compactHeight) + text + 6).ceilToDouble();
  }

  String? get _avatarUrl {
    final avatar = user.avatar;
    if (avatar == null || avatar.isEmpty) return null;
    return avatar.startsWith('http')
        ? avatar
        : '${ApiEndpoints.storageUrl}/$avatar';
  }

  void _openCard(BuildContext context) {
    final slug = user.cardSlug;
    if (slug == null || slug.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PublicCardPage(
          slug: slug,
          // Ce que cette liste vient de charger fait foi si la carte, elle,
          // est resservie par le cache hors-ligne (cf. PublicCardPage).
          initialConnectionStatus: user.connectionStatus,
          initialConnectionRequestId: user.connectionRequestId,
        ),
      ),
    );
  }

  Widget _avatarFallback(BuildContext context) {
    return Container(
      color: KartTokens.initialsBackground(context),
      child: Center(
        child: Text(
          getInitials(user.name),
          style: const TextStyle(
            fontFamily: KartType.titles,
            fontSize: KartType.tabTitle,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final avatarUrl = _avatarUrl;
    final subtitle = user.jobTitle ?? '';
    final thirdLine =
        showCityInsteadOfCompany ? (user.city ?? '') : (user.company ?? '');

    return SizedBox(
      width: _cardWidth,
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openCard(context),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border:
                  Border.all(color: colors.onSurface.withValues(alpha: 0.06)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.12 : 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(20)),
                      child: SizedBox(
                        height: 110,
                        width: double.infinity,
                        child: avatarUrl != null
                            ? CachedNetworkImage(
                                imageUrl: avatarUrl,
                                fit: BoxFit.cover,
                                // topCenter plutôt que le centre par défaut :
                                // ce cadre est bien plus large que haut
                                // (110px), alors qu'une photo de profil est
                                // généralement plus haute que large — center
                                // coupait trop souvent le haut du visage.
                                alignment: Alignment.topCenter,
                                filterQuality: FilterQuality.high,
                                fadeInDuration:
                                    const Duration(milliseconds: 200),
                                placeholder: (context, url) =>
                                    _avatarFallback(context),
                                errorWidget: (context, url, error) =>
                                    _avatarFallback(context),
                              )
                            : _avatarFallback(context),
                      ),
                    ),
                    if (user.isNew)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3B82F6),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'Nouveau',
                            style: TextStyle(
                              fontSize: KartType.smallest,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                user.name,
                                style: _nameStyle.copyWith(color: colors.onSurface),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (user.hasCompleteProfile) ...[
                              const SizedBox(width: 3),
                              const Icon(Icons.verified_rounded,
                                  size: 13, color: Color(0xFF3B82F6)),
                            ],
                          ],
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: KartType.label,
                              fontWeight: FontWeight.w500,
                              color: colors.onSurface.withValues(alpha: 0.7),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        if (thirdLine.isNotEmpty) ...[
                          const SizedBox(height: 1),
                          Row(
                            children: [
                              if (showCityInsteadOfCompany) ...[
                                Icon(Icons.location_on_rounded,
                                    size: 11,
                                    color: colors.onSurface
                                        .withValues(alpha: 0.4)),
                                const SizedBox(width: 2),
                              ],
                              Flexible(
                                child: Text(
                                  thirdLine,
                                  style: TextStyle(
                                    fontSize: KartType.label,
                                    color: colors.onSurface
                                        .withValues(alpha: 0.65),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                        const Spacer(),
                        // width: double.infinity — sans lui, le bouton
                        // compact (SizedBox sans largeur imposée) ne prend
                        // que la largeur de son texte au lieu de remplir la
                        // carte, comme sur la maquette.
                        SizedBox(
                          width: double.infinity,
                          child: ConnectActionButton(
                            userId: user.id,
                            userName: user.name,
                            initialStatus: user.connectionStatus,
                            initialRequestId: user.connectionRequestId,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
