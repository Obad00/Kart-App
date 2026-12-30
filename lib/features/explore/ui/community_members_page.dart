import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/kart_tokens.dart';
import '../../../core/theme/kart_type.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../../../shared/utils/search_key.dart';
import '../../../shared/widgets/app_search_bar.dart';
import '../../../shared/widgets/bottom_nav_metrics.dart';
import '../../../shared/widgets/filter_pill_chip.dart';
import '../../../shared/widgets/glass_dialog.dart';
import '../../../shared/widgets/glass_menu.dart';
import '../../public_card/widgets/sparse_profile_view.dart' show RoundWhiteButton;
import '../models/community.dart';
import '../models/community_palette.dart';
import '../models/explore_user.dart';
import '../providers/connection_store.dart';
import '../services/community_service.dart';
import '../widgets/community_header.dart';
import '../widgets/community_member_views.dart';

enum _Filter {
  all('Tous'),
  discover('À découvrir'),
  contacts('Mes contacts');

  final String label;
  const _Filter(this.label);
}

/// Page d'une communauté, ouverte depuis Explorer, y compris avant de
/// l'avoir rejointe : bloc à la couleur de la communauté, puis feuille avec les membres.
class CommunityMembersPage extends StatefulWidget {
  final int communityId;
  final String communityName;

  /// Couleur déjà connue d'Explorer : la bonne dès l'ouverture.
  final Color? communityColor;
  final CommunityLook look;

  /// Adhésion ou départ enregistré : la carte d'Explorer se met à jour.
  final ValueChanged<Community>? onMembershipChanged;

  const CommunityMembersPage({
    super.key,
    required this.communityId,
    required this.communityName,
    this.communityColor,
    this.look = CommunityLook.full,
    this.onMembershipChanged,
  });

  @override
  State<CommunityMembersPage> createState() => _CommunityMembersPageState();
}

class _CommunityMembersPageState extends State<CommunityMembersPage> {
  static const double _barHeight = 60;

  final _service = CommunityService();
  final _scroll = ScrollController();
  final _search = TextEditingController();
  Community? _community;
  List<ExploreUser> _members = [];
  _Filter _filter = _Filter.all;
  bool _isLoading = true;
  bool _failed = false;
  bool _joining = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _failed = false;
    });
    try {
      final result = await _service.fetchMembers(widget.communityId);
      if (!mounted) return;
      setState(() {
        _community = result.community;
        _members = result.members;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _isLoading = false;
      });
    }
  }

  Future<void> _setJoined(bool joined) async {
    final community = _community;
    if (community == null || _joining) return;
    HapticFeedback.selectionClick();
    setState(() => _joining = true);
    try {
      final count = joined ? await _service.join(community.id) : await _service.leave(community.id);
      final updated = community.copyWith(isJoined: joined, membersCount: count);
      widget.onMembershipChanged?.call(updated);
      if (mounted) setState(() => _community = updated);
    } catch (_) {
      if (mounted) {
        FeedbackOverlay.showError(context,
            title: 'Action impossible', subtitle: 'Une erreur est survenue, réessayez.');
      }
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  Future<void> _confirmLeave() async {
    final confirmed = await GlassDialog.confirm(
      context,
      title: 'Quitter la communauté ?',
      message: 'Vous ne ferez plus partie de « ${_community?.name ?? widget.communityName} ». '
          'Vos contacts restent dans vos contacts.',
      confirmLabel: 'Quitter',
    );
    if (confirmed && mounted) await _setJoined(false);
  }

  ConnectionStatus _statusOf(ExploreUser user) => ConnectionStore.instance
      .linkOf(user.id, fallback: user.connectionStatus, fallbackRequestId: user.connectionRequestId)
      .status;

  List<ExploreUser> _visibleMembers() {
    final query = searchKey(_search.text);
    return _members.where((user) {
      final isContact = _statusOf(user) == ConnectionStatus.contact;
      if (_filter == _Filter.contacts && !isContact) return false;
      if (_filter == _Filter.discover && isContact) return false;
      return query.isEmpty ||
          [user.name, user.jobTitle, user.company].any((text) => searchKey(text ?? '').contains(query));
    }).toList();
  }

  void _clearSearch() => setState(() {
        _search.clear();
        _filter = _Filter.all;
      });

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  /// Feuille des membres : blanche, ou le fond de page en thème sombre.
  Color get _sheet {
    final tokens = KartTokens.of(context);
    return _isDark ? tokens.pageBackground : tokens.sheetBackground;
  }

  CommunityPalette get _palette => CommunityPalette.of(
        _community?.color ?? widget.communityColor ?? KartTokens.night,
        widget.look,
        sheet: _sheet,
        tokens: KartTokens.of(context),
      );

  /// Rond blanc à icône bleu nuit, ou sombre à icône blanche.
  Widget _roundButton(Widget child) => RoundWhiteButton(
        color: _isDark ? KartTokens.of(context).pageBackground : Colors.white,
        iconColor: _isDark ? Colors.white : KartTokens.night,
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    final top = MediaQuery.paddingOf(context).top;
    final palette = _palette;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: palette.lightStatusBar ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _sheet,
        body: Stack(
          children: [
            // Rebond d'iOS en haut de page : la couleur continue au-dessus.
            AnimatedBuilder(
              animation: _scroll,
              builder: (_, __) => Container(
                color: palette.background,
                height: _scroll.hasClients ? math.max(0, -_scroll.offset) + 1 : 1,
              ),
            ),
            CustomScrollView(
              controller: _scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(child: _top(top, palette)),
                ListenableBuilder(
                  listenable: ConnectionStore.instance,
                  builder: (context, _) => _content(tokens),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                      height: 24 + BottomNavMetrics.bottomInset(MediaQuery.paddingOf(context).bottom)),
                ),
              ],
            ),
            _bar(top, palette),
          ],
        ),
      ),
    );
  }

  /// Bloc de couleur, puis le haut arrondi de la feuille par-dessus.
  Widget _top(double topInset, CommunityPalette palette) {
    return ColoredBox(
      color: palette.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, topInset + _barHeight + 8, 20, 24),
            child: CommunityHeader(
              name: _community?.name ?? widget.communityName,
              community: _community,
              members: _members,
              busy: _joining,
              onJoin: () => _setJoined(true),
              palette: palette,
            ),
          ),
          Container(
            padding: const EdgeInsets.only(top: 20),
            decoration: BoxDecoration(
              color: _sheet,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: _members.isEmpty ? const SizedBox(height: 8) : _tools(),
          ),
        ],
      ),
    );
  }

  Widget _tools() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AppSearchBar(
              controller: _search,
              hintText: 'Rechercher un membre',
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                for (final filter in _Filter.values) ...[
                  if (filter != _Filter.all) const SizedBox(width: 8),
                  FilterPillChip(
                    label: filter.label,
                    active: _filter == filter,
                    onTap: () => setState(() => _filter = filter),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      );

  Widget _content(KartTokens tokens) {
    if (_isLoading) {
      return const SliverToBoxAdapter(
        child: Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
      );
    }
    if (_failed) {
      return _message(tokens, 'Impossible de charger cette communauté.', action: 'Réessayer', onAction: _load);
    }
    if (_members.isEmpty) return _message(tokens, 'Aucun autre membre à afficher pour le moment.');

    final visible = _visibleMembers();
    if (visible.isNotEmpty) {
      return CommunityMembersGrid(members: visible);
    }
    final query = _search.text.trim();
    if (query.isNotEmpty) {
      return _message(tokens, 'Aucun membre trouvé pour « $query ».',
          action: 'Voir tous les membres', onAction: _clearSearch);
    }
    return _message(
        tokens,
        _filter == _Filter.contacts
            ? 'Aucun de vos contacts dans cette communauté pour le moment.'
            : 'Tous les membres sont déjà dans vos contacts.');
  }

  Widget _message(KartTokens tokens, String text, {String? action, VoidCallback? onAction}) => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 36, 32, 0),
          child: Column(
            children: [
              Text(text,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: KartType.body, height: 1.4, color: tokens.textSecondary)),
              if (action != null) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                      minimumSize: const Size(0, 44), foregroundColor: KartTokens.textColor(context, tokens.activeBlue)),
                  child: Text(action,
                      style: const TextStyle(fontSize: KartType.body, fontWeight: KartType.bold)),
                ),
              ],
            ],
          ),
        ),
      );

  /// Boutons toujours en place. Quand le grand nom est passé dessous, une
  /// barre de la même couleur apparaît derrière eux avec le nom.
  Widget _bar(double topInset, CommunityPalette palette) {
    return AnimatedBuilder(
      animation: _scroll,
      builder: (context, _) {
        final collapsed = _scroll.hasClients && _scroll.offset > 40;
        final menu = _community?.isJoined == true;
        return Container(
          height: topInset + _barHeight,
          padding: EdgeInsets.fromLTRB(16, topInset + 8, 16, 8),
          color: collapsed ? palette.background : null,
          child: Row(
            children: [
              _roundButton(
                IconButton(
                  tooltip: 'Retour',
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.arrow_back_rounded, size: 22),
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: AnimatedOpacity(
                    opacity: collapsed ? 1 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: ExcludeSemantics(
                      excluding: !collapsed,
                      child: Text(
                        _community?.name ?? widget.communityName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontFamily: KartType.titles,
                            fontSize: KartType.barTitle,
                            fontWeight: KartType.bold,
                            color: palette.text),
                      ),
                    ),
                  ),
                ),
              ),
              if (menu)
                _roundButton(
                  GlassMenuButton<void Function()>(
                    tooltip: "Plus d'options",
                    itemBuilder: (_) => [
                      GlassMenuItem(
                          value: _confirmLeave,
                          icon: Icons.logout_rounded,
                          title: 'Quitter la communauté',
                          destructive: true),
                    ],
                    onSelected: (action) => action(),
                    child: const Center(child: Icon(Icons.more_horiz_rounded, size: 22)),
                  ),
                )
              else
                const SizedBox(width: 44),
            ],
          ),
        );
      },
    );
  }
}
