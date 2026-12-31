import 'package:flutter/material.dart';
import '../models/connection_request_item.dart';
import '../models/explore_user.dart' show ConnectionStatus;
import '../providers/connection_store.dart';
import '../widgets/connect_action_button.dart';
import '../../public_card/ui/public_card_page.dart';
import '../../../shared/widgets/app_loader.dart';
import '../../../shared/widgets/filter_pill_chip.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/sticky_header_delegate.dart';
import '../../../shared/widgets/bottom_nav_metrics.dart';
import '../../../core/theme/kart_type.dart';
import '../../../core/theme/kart_tokens.dart';

/// "Mes demandes" — accepter/refuser une demande de connexion reçue,
/// suivre celles envoyées. Anciennement un onglet de la page Explorer
/// (pilule "Découvrir"/"Mes demandes"), désormais un écran à part entière
/// ouvert depuis le bouton filtre d'Explorer — le nouveau design de cette
/// page n'a plus de place pour un onglet visible en permanence.
///
/// Lit les demandes et leur état dans [ConnectionStore], commun à toute l'app.
class MyRequestsPage extends StatefulWidget {
  const MyRequestsPage({super.key});

  @override
  State<MyRequestsPage> createState() => _MyRequestsPageState();
}

class _MyRequestsPageState extends State<MyRequestsPage> {
  final _store = ConnectionStore.instance;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    // Après la transition : refresh() prévient aussi les écrans dessous.
    WidgetsBinding.instance.addPostFrameCallback((_) => _store.refresh());
  }

  /// « Connectés » (par un scan) se range avec les demandes acceptées.
  List<ConnectionRequestItem> get _visible => [
        for (final r in _store.requests)
          if (_filter == 'all' ||
              _store.displayStatus(r) == _filter ||
              (_filter == 'accepted' && _store.displayStatus(r) == 'connected'))
            r,
      ];

  Widget _chip(String label, String status) => FilterPillChip(
        label: label,
        active: _filter == status,
        onTap: () => setState(() => _filter = status),
      );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Suit la taille du texte du téléphone : sinon les filtres sont coupés.
    final chipsHeight = FilterPillChip.heightOf(context);

    final glassAppBar = GlassAppBar(
      title: const Text('Mes demandes'),
    );
    final topPadding =
        glassAppBar.preferredSize.height + MediaQuery.of(context).padding.top;

    // Pas de Scaffold : poussée par-dessus HomeShell (qui possède déjà le
    // sien) via Navigator.push classique — même principe que PublicCardPage.
    return Scaffold(
      backgroundColor: colors.surface,
      body: Stack(
        children: [
          SafeArea(
            top: false,
            bottom: false,
            child: CustomScrollView(
              slivers: [
                SliverPersistentHeader(
                  pinned: true,
                  delegate: StickyHeaderDelegate(
                    height: topPadding + 12 + chipsHeight + 4,
                    blurBackground: true,
                    child: Column(
                      children: [
                        SizedBox(height: topPadding + 12),
                        // ListView horizontal (pas un Row figé) : sur un
                        // écran étroit, les 4 puces dépassaient la largeur
                        // disponible et "Refusées" se retrouvait coupée à
                        // droite — remonté côté produit. Même motif que les
                        // puces de catégorie d'Explorer (_buildCategoryChips).
                        //
                        // padding horizontal SEULEMENT (pas vertical) : ce
                        // ListView est déjà strictement borné à
                        // chipsHeight par le SizedBox ci-dessous —
                        // lui ajouter EN PLUS un padding vertical (12+4=16)
                        // ne laissait quasiment plus de place aux puces
                        // elles-mêmes (padding interne 10+10) pour leur
                        // propre texte, qui se retrouvait rogné à
                        // l'invisible — remonté côté produit avec capture
                        // à l'appui ("je ne vois plus le contenu des puces").
                        SizedBox(
                          height: chipsHeight,
                          child: ListView(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 16),
                            scrollDirection: Axis.horizontal,
                            children: [
                              _chip('Toutes', 'all'),
                              const SizedBox(width: 8),
                              _chip('En attente', 'pending'),
                              const SizedBox(width: 8),
                              _chip('Acceptées', 'accepted'),
                              const SizedBox(width: 8),
                              _chip('Refusées', 'declined'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                ListenableBuilder(
                  listenable: _store,
                  builder: (context, _) {
                    final items = _visible;
                    if (!_store.requestsLoaded && !_store.requestsFailed) {
                      return const SliverFillRemaining(
                        hasScrollBody: false,
                        child: AppLoader(label: 'Chargement de vos demandes...'),
                      );
                    }

                    if (items.isEmpty) {
                      final failed = !_store.requestsLoaded;
                      return SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                failed
                                    ? 'Impossible de charger vos demandes.'
                                    : 'Aucune demande pour l\'instant',
                                style: TextStyle(
                                  color: colors.onSurface.withValues(alpha: 0.65),
                                ),
                              ),
                              if (failed)
                                TextButton(
                                  onPressed: _store.refresh,
                                  child: const Text('Réessayer'),
                                ),
                            ],
                          ),
                        ),
                      );
                    }

                    return SliverPadding(
                      padding: EdgeInsets.only(
                        top: 8,
                        bottom: 24 +
                            BottomNavMetrics.bottomInset(
                                MediaQuery.of(context).padding.bottom),
                      ),
                      sliver: SliverList.builder(
                        itemCount: items.length,
                        itemBuilder: (context, index) =>
                            _MyRequestRow(item: items[index]),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SizedBox(height: topPadding, child: glassAppBar),
          ),
        ],
      ),
    );
  }
}

class _MyRequestRow extends StatelessWidget {
  final ConnectionRequestItem item;

  const _MyRequestRow({required this.item});

  static const _blue = Color(0xFF3B82F6);

  Color _statusColor(String status, ColorScheme colors) => switch (status) {
        'accepted' || 'connected' => Colors.green,
        'declined' => colors.onSurface.withValues(alpha: 0.75),
        _ => _blue,
      };

  String _statusLabel(String status) => switch (status) {
        'accepted' => 'Acceptée',
        'connected' => 'Connectés',
        'declined' => 'Refusée',
        _ => 'En attente',
      };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = item.otherUser;
    final store = ConnectionStore.instance;
    final status = store.displayStatus(item);
    final pending = status == 'pending';
    final isPendingReceived =
        pending && item.direction == RequestDirection.received;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Container(
        // La marge verticale est dans la zone à toucher (plus de 44 px).
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: colors.onSurface.withValues(alpha: 0.06)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.1 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(
              item.direction == RequestDirection.sent
                  ? Icons.north_east_rounded
                  : Icons.south_west_rounded,
              size: 16,
              color: colors.onSurface.withValues(alpha: 0.35),
            ),
            const SizedBox(width: 10),
            Expanded(
              // La ligne entière ouvre la carte de la personne — pour une
              // demande reçue, on veut pouvoir juger qui c'est avant
              // d'accepter/refuser, pas seulement lire un nom.
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  final slug = user.cardSlug;
                  if (slug == null || slug.isEmpty) return;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PublicCardPage(
                        slug: slug,
                        // Une demande encore en attente doit rester
                        // "Accepter/Refuser" une fois le profil ouvert, pas
                        // redevenir "Se connecter" (cf. PublicCardPage).
                        initialConnectionStatus: !pending
                            ? null
                            : (item.direction == RequestDirection.received
                                ? ConnectionStatus.pendingReceived
                                : ConnectionStatus.pendingSent),
                        initialConnectionRequestId:
                            pending ? item.id : null,
                      ),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: TextStyle(
                          fontFamily: KartType.titles,
                          fontSize: KartType.cardTitle,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if ((user.jobTitle ?? user.company ?? '').isNotEmpty)
                      Text(
                        [user.jobTitle, user.company]
                            .where((v) => (v ?? '').isNotEmpty)
                            .join(' · '),
                        style: TextStyle(
                            fontSize: KartType.label,
                            color: colors.onSurface.withValues(alpha: 0.65)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
                ),
              ),
            ),
            if (isPendingReceived)
              // Le même bouton que partout ailleurs.
              ConnectActionButton(
                userId: user.id,
                userName: user.name,
                initialStatus: ConnectionStatus.pendingReceived,
                initialRequestId: item.id,
              )
            else
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _statusColor(status, colors).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _statusLabel(status),
                  style: TextStyle(
                      fontSize: KartType.label,
                      fontWeight: FontWeight.w600,
                      color: KartTokens.textColor(context, _statusColor(status, colors))),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
