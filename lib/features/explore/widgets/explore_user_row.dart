import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../shared/utils/initials.dart';
import '../../public_card/ui/public_card_page.dart';
import '../models/explore_user.dart';
import 'connect_action_button.dart';
import '../../../core/theme/kart_type.dart';
import '../../../core/theme/kart_tokens.dart';

/// Rangée compacte d'un profil dans l'annuaire — avatar rond, nom (+
/// badge "profil complet"), poste, entreprise, bouton "Se connecter"
/// compact. Utilisée à la fois par l'aperçu "Profils suggérés pour vous"
/// d'ExplorePage et par la liste complète d'AllProfilesPage ("Voir tout"),
/// pour garantir un rendu identique entre les deux. Pas de note/tags/
/// ville/pastille "en ligne" affichés : ces données n'existent pas dans
/// [ExploreUser] ni côté backend.
class ExploreUserRow extends StatelessWidget {
  final ExploreUser user;

  const ExploreUserRow({super.key, required this.user});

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
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  /// Largeur de l'avatar et de sa marge.
  static const double _textInset = 64;

  Widget _identity(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final avatarUrl = _avatarUrl;
    final jobTitle = user.jobTitle ?? '';
    final company = user.company ?? '';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ClipOval(
          child: SizedBox(
            width: 52,
            height: 52,
            child: avatarUrl != null
                ? CachedNetworkImage(
                    imageUrl: avatarUrl,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                    fadeInDuration: const Duration(milliseconds: 200),
                    placeholder: (context, url) => _avatarFallback(context),
                    errorWidget: (context, url, error) => _avatarFallback(context),
                  )
                : _avatarFallback(context),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      user.name,
                      style: TextStyle(
                        fontFamily: KartType.titles,
                        fontSize: KartType.cardTitle,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // Le backend trie déjà l'annuaire par complétion
                  // décroissante — ce badge la rend visible ici.
                  if (user.hasCompleteProfile) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.verified_rounded,
                        size: 15, color: Color(0xFF3B82F6)),
                  ],
                ],
              ),
              if (jobTitle.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  jobTitle,
                  style: TextStyle(
                    fontSize: KartType.secondary,
                    fontWeight: FontWeight.w500,
                    color: colors.onSurface.withValues(alpha: 0.7),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (company.isNotEmpty) ...[
                const SizedBox(height: 1),
                Text(
                  company,
                  style: TextStyle(
                    fontSize: KartType.label,
                    color: colors.onSurface.withValues(alpha: 0.65),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openCard(context),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border:
                  Border.all(color: colors.onSurface.withValues(alpha: 0.06)),
              // Ombre discrète — juste de quoi détacher la carte du fond.
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.1 : 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                // compact:true — un simple bouton tap, le geste "glisser
                // pour se connecter" n'a pas la place de fonctionner dans
                // une rangée aussi étroite (cf. ConnectActionButton).
                final button = ConnectActionButton(
                  // Cf. ExploreProfileCard : nécessaire pour que
                  // ExploreProvider.updateUserConnection() (déclenché
                  // depuis cette rangée OU depuis la fiche détail ouverte
                  // via _openCard) force bien ce bouton à se réinitialiser
                  // avec le statut à jour.
                  key: ValueKey(
                      '${user.id}-${user.connectionStatus}-${user.connectionRequestId}'),
                  userId: user.id,
                  userName: user.name,
                  initialStatus: user.connectionStatus,
                  initialRequestId: user.connectionRequestId,
                  compact: true,
                );
                final identity = _identity(context);
                // Petit écran et texte agrandi : le bouton passe sous le nom,
                // qui serait sinon coupé en plein mot.
                final scale = MediaQuery.textScalerOf(context).scale(100) / 100;
                final textWidth =
                    constraints.maxWidth - _textInset - 10 - 102 * scale;
                if (textWidth < 100 * scale) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      identity,
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.only(left: _textInset),
                        child: button,
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: identity),
                    const SizedBox(width: 10),
                    button,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
