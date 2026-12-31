import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../core/theme/kart_type.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../../../shared/widgets/app_loader.dart';
import '../../../shared/widgets/glass_menu.dart';
import '../../../shared/widgets/glass_sheet.dart';
import '../../../shared/widgets/sticky_header_delegate.dart';
import '../../../shared/widgets/text_scale_clamp.dart';
import '../../public_card/widgets/sparse_profile_view.dart' show RoundWhiteButton;
import '../models/event_space_models.dart';
import '../providers/event_participants_controller.dart';
import '../services/event_space_service.dart';
import '../utils/event_space_logic.dart';
import '../widgets/event_code_input.dart';
import '../widgets/event_header.dart';
import '../widgets/event_participants_sliver.dart';
import '../widgets/event_poster.dart';
import '../widgets/event_visibility_row.dart';
import '../widgets/report_sheet.dart';
import '../widgets/space_image.dart';
import 'event_program_viewer.dart';
import 'event_visibility_sheet.dart';

enum _Tab {
  participants('Participants'),
  program('Programme'),
  infos('Infos');

  final String label;
  const _Tab(this.label);
}

/// Espace d'un événement : affiche entière, puis une feuille avec son
/// identité. Sans accès : description et demande du code. Avec accès : onglets
/// Participants, Programme et Infos (les deux derniers s'ils sont remplis).
///
/// Tout défile ensemble ; la barre du haut et les onglets restent en place.
class EventSpacePage extends StatefulWidget {
  final int eventId;

  /// Carte déjà connue (Explorer) : son nom est affiché pendant le chargement.
  final SpaceEvent? preview;

  const EventSpacePage({super.key, required this.eventId, this.preview, this.service});

  /// Pour les tests.
  final EventSpaceService? service;

  @override
  State<EventSpacePage> createState() => _EventSpacePageState();
}

class _EventSpacePageState extends State<EventSpacePage> {
  static const double _barHeight = 60;

  late final EventSpaceService _service = widget.service ?? EventSpaceService();
  late final _participants = EventParticipantsController(_service, widget.eventId);
  final _codeController = TextEditingController();
  final _scroll = ScrollController();
  final _nameKey = GlobalKey();
  final _nameHidden = ValueNotifier(false);
  EventSpaceDetail? _detail;
  String? _loadError;
  bool _loading = true;
  bool _submitting = false;
  String? _codeError;
  bool _reminderHandled = false;

  _Tab _tab = _Tab.participants;
  final _offsets = <_Tab, double>{};

  /// Place des onglets dans la page, relevée à la mise en page.
  double _tabsOffset = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_watchName);
    _scroll.addListener(() {
      if (_tab == _Tab.participants && _scroll.position.extentAfter < 600) _participants.loadMore();
    });
    _load();
  }

  @override
  void dispose() {
    _codeController.dispose();
    _scroll.dispose();
    _nameHidden.dispose();
    _participants.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final detail = await _service.show(widget.eventId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loadError = null;
        _loading = false;
        if (!_tabsOf(detail).contains(_tab)) _tab = _Tab.participants;
      });
      _maybeRemind(detail);
      if (!detail.locked && detail.participantsListOpen) {
        await _participants.load();
      } else {
        _participants.clear();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = getErrorMessage(e, fallback: "Cet événement n'est pas disponible.");
        _loading = false;
      });
    }
  }

  /// Rappel du jour J, une seule fois, sans notification push.
  void _maybeRemind(EventSpaceDetail detail) {
    final p = detail.participation;
    if (_reminderHandled || detail.locked || p == null || !detail.networkingEnabled) return;
    if (!p.showVisibilityReminder || p.networkingOptIn) return;
    _reminderHandled = true;
    _service.markReminderShown(widget.eventId).ignore();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final activated = await showVisibilitySheet(context, eventId: widget.eventId, reminder: true);
      if (activated && mounted) _load();
    });
  }

  Future<void> _submitCode(String code) async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _codeError = null;
    });
    try {
      final result = await _service.enterCode(widget.eventId, code);
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      if (result.networkingEnabled && !result.networkingOptIn && !result.isTeam) {
        _reminderHandled = true;
        final activated = await showVisibilitySheet(context, eventId: widget.eventId);
        if (activated && mounted) _load();
      }
    } on DioException catch (e) {
      if (!mounted) return;
      _codeController.clear();
      setState(() => _codeError = getErrorMessage(e, fallback: "Code de l'événement incorrect."));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _activateVisibility() async {
    final activated = await showVisibilitySheet(context, eventId: widget.eventId);
    if (activated && mounted) await _load();
  }

  Future<void> _openUrl(String? url) async {
    if (isHttpsUrl(url)) await _launch(Uri.parse(url!.trim()));
  }

  Future<void> _openItinerary(EventSpaceDetail detail) {
    // Une adresse différente du lieu le précise.
    final address = detail.content.withoutRepeats(detail.event).practical.address;
    return _launch(itineraryUri([detail.place, if (address != null) address].join(', '), apple: defaultTargetPlatform == TargetPlatform.iOS));
  }

  Future<void> _launch(Uri uri) async {
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on PlatformException {
      // Aucune application ne sait l'ouvrir.
    }
    if (!ok && mounted) {
      FeedbackOverlay.showError(context, title: 'Lien indisponible', subtitle: "Impossible d'ouvrir ce lien.");
    }
  }

  List<_Tab> _tabsOf(EventSpaceDetail detail) => [
        _Tab.participants,
        if (detail.content.hasProgram) _Tab.program,
        if (detail.content.withoutRepeats(detail.event).hasInfos) _Tab.infos,
      ];

  /// Chaque onglet garde sa position. En haut de page, rien ne bouge.
  void _select(_Tab tab) {
    if (tab == _tab) return;
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    final pinned = _tabsOffset - _barExtent;
    _offsets[_tab] = _scroll.offset;
    if (_scroll.offset > pinned - 1) _scroll.jumpTo(math.max(pinned, _offsets[tab] ?? pinned));
    setState(() => _tab = tab);
  }

  double get _barExtent => MediaQuery.paddingOf(context).top + _barHeight;

  /// Feuille : blanche, ou le fond de page en thème sombre.
  Color get _sheet {
    final tokens = KartTokens.of(context);
    return Theme.of(context).brightness == Brightness.dark ? tokens.pageBackground : tokens.sheetBackground;
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(backgroundColor: _sheet, body: _body()),
      );

  Widget _body() {
    final tokens = KartTokens.of(context);
    final detail = _detail;
    if (detail == null) {
      return Column(
        children: [
          SizedBox(height: _barExtent, child: _bar(null)),
          Expanded(
            child: _loading
                ? const AppLoader(label: "Chargement de l'événement...")
                : ListView(
                    padding: const EdgeInsets.all(32),
                    children: [
                      Text(_loadError ?? "Cet événement n'est pas disponible.", textAlign: TextAlign.center, style: TextStyle(color: tokens.textPrimary)),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () {
                          setState(() => _loading = true);
                          _load();
                        },
                        child: const Text('Réessayer'),
                      ),
                    ],
                  ),
          ),
        ],
      );
    }
    final content = detail.content.withoutRepeats(detail.event);
    final tabs = _tabsOf(detail);
    return Stack(
      children: [
        // Rebond d'iOS en haut de page : le bleu nuit continue.
        AnimatedBuilder(
          animation: _scroll,
          builder: (_, __) => Container(
            color: KartTokens.night,
            height: _barExtent + (_scroll.hasClients ? math.max(0, -_scroll.offset) : 0) + 1,
          ),
        ),
        RefreshIndicator(
          edgeOffset: _barExtent,
          onRefresh: _load,
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPersistentHeader(pinned: true, delegate: _FixedHeader(height: _barExtent, child: _bar(detail))),
              SliverToBoxAdapter(child: _top(detail)),
              if (detail.locked)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                  sliver: SliverList.list(children: _lockedSection(detail, tokens)),
                )
              else ...[
                SliverLayoutBuilder(
                  builder: (context, constraints) {
                    _tabsOffset = constraints.precedingScrollExtent;
                    return SliverPersistentHeader(
                      pinned: true,
                      delegate: _FixedHeader(height: TextScaleClamp.grow(context, 48), child: _tabBar(tabs)),
                    );
                  },
                ),
                KeyedSubtree(
                  key: ValueKey(_tab),
                  child: switch (_tab) {
                    _Tab.participants => detail.participantsListOpen
                        ? EventParticipantsSliver(controller: _participants)
                        : SliverToBoxAdapter(child: _hiddenList(tokens)),
                    _Tab.program => _padded(_programSection(content, tokens)),
                    _Tab.infos => _padded(_infosSection(content, tokens)),
                  },
                ),
                SliverToBoxAdapter(child: SizedBox(height: 32 + MediaQuery.paddingOf(context).bottom)),
                // Un onglet court laisse la place de garder les onglets en
                // haut : changer d'onglet ne fait pas sauter la page.
                SliverLayoutBuilder(
                  builder: (context, constraints) => SliverToBoxAdapter(
                    child: SizedBox(
                      height: math.max(0, _tabsOffset - _barExtent + constraints.viewportMainAxisExtent - constraints.precedingScrollExtent),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _padded(List<Widget> children) => SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        sliver: SliverList.list(children: children),
      );

  /// Boutons toujours en place sur leur bande bleu nuit, jamais sur l'affiche.
  /// Le nom y apparaît quand il est passé dessous.
  Widget _bar(EventSpaceDetail? detail) {
    return Container(
      color: KartTokens.night,
      padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 8, 16, 8),
      child: Row(
        children: [
          if (Navigator.of(context).canPop())
            RoundWhiteButton(
              child: IconButton(
                tooltip: 'Retour',
                padding: EdgeInsets.zero,
                color: KartTokens.night,
                icon: const Icon(Icons.arrow_back_rounded, size: 22),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            )
          else
            const SizedBox(width: 44),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: AnimatedBuilder(
                animation: _nameHidden,
                builder: (context, _) {
                  final shown = detail == null || _nameHidden.value;
                  return AnimatedOpacity(
                    opacity: shown ? 1 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: ExcludeSemantics(
                      excluding: !shown,
                      child: Text(
                        detail?.event.name ?? widget.preview?.name ?? 'Événement',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontFamily: KartType.titles, fontSize: KartType.barTitle, fontWeight: KartType.bold, color: Colors.white),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          if (detail == null)
            const SizedBox(width: 44)
          else
            RoundWhiteButton(
              child: GlassMenuButton<String>(
                tooltip: 'Plus',
                onSelected: (_) => showReportSheet(context, targetType: 'event', targetId: widget.eventId, targetName: detail.event.name),
                itemBuilder: (_) => const [
                  GlassMenuItem(value: 'report', icon: Icons.flag_outlined, title: "Signaler l'événement", subtitle: reportHint),
                ],
                child: const Center(child: Icon(Icons.more_horiz_rounded, size: 22)),
              ),
            ),
        ],
      ),
    );
  }

  /// Relevé une fois la page dessinée : pendant le défilement, la position lue
  /// est celle d'avant, et un saut d'onglet n'est suivi d'aucun autre relevé.
  void _watchName() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _nameHidden.value = _nameIsHidden();
    });
  }

  bool _nameIsHidden() {
    final box = _nameKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return _scroll.hasClients && _scroll.offset > 200;
    return box.localToGlobal(Offset(0, box.size.height)).dy < _barExtent;
  }

  Widget _top(EventSpaceDetail detail) {
    final p = detail.participation;
    // Le bleu nuit s'arrête sous la feuille : jusqu'en bas, il dépassait d'un
    // liseré quand la hauteur ne tombe pas sur un pixel entier.
    return Stack(
      children: [
        const Positioned.fill(bottom: 40, child: ColoredBox(color: KartTokens.night)),
        Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EventPoster(event: detail.event),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            decoration: BoxDecoration(color: _sheet, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                EventHeader(
                  detail: detail,
                  nameKey: _nameKey,
                  onPlace: detail.place.isEmpty ? null : () => _openItinerary(detail),
                  onWebsite: isHttpsUrl(detail.event.websiteUrl) ? () => _openUrl(detail.event.websiteUrl) : null,
                ),
                if (!detail.locked && detail.participantsListOpen)
                  ListenableBuilder(
                    listenable: _participants,
                    builder: (context, _) {
                      final total = _participants.total ?? 0;
                      if (total == 0 || _participants.overview.isEmpty) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: EventFaces(people: _participants.overview, total: total, team: _participants.teamView, background: _sheet),
                      );
                    },
                  ),
                if (!detail.locked && p != null && detail.networkingEnabled) ...[
                  const SizedBox(height: 12),
                  EventVisibilityRow(service: _service, eventId: widget.eventId, visible: p.networkingOptIn, onChanged: _load),
                ],
              ],
            ),
          ),
        ],
        ),
      ],
    );
  }

  Widget _tabBar(List<_Tab> tabs) {
    final tokens = KartTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: _sheet, border: Border(bottom: BorderSide(color: tokens.softBorder))),
      child: Row(
        children: [
          for (final tab in tabs)
            Expanded(
              child: Semantics(
                button: true,
                selected: tab == _tab,
                child: InkWell(
                  key: ValueKey('tab-${tab.name}'),
                  onTap: () => _select(tab),
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(width: 3, color: tab == _tab ? KartTokens.fillBlue : Colors.transparent)),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(tab.label,
                          maxLines: 1,
                          style: TextStyle(
                              fontSize: KartType.body,
                              fontWeight: KartType.bold,
                              color: tab == _tab ? tokens.textPrimary : tokens.textSecondary)),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _hiddenList(KartTokens tokens) => Padding(
        padding: const EdgeInsets.fromLTRB(28, 28, 28, 0),
        child: Column(
          children: [
            Text('Activez votre visibilité pour voir les participants. Ils vous verront aussi.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: KartType.body, height: 1.4, color: tokens.textPrimary)),
            const SizedBox(height: 16),
            FilledButton(onPressed: _activateVisibility, child: const Text('Activer ma visibilité')),
          ],
        ),
      );

  List<Widget> _lockedSection(EventSpaceDetail detail, KartTokens tokens) {
    if (detail.ended) {
      return [
        _Card(child: Text("Cet événement est terminé : il n'est plus possible de le rejoindre.", style: TextStyle(color: tokens.textPrimary))),
      ];
    }
    return [
      if (detail.event.description != null) ...[
        Text(detail.event.description!, style: TextStyle(color: tokens.textSecondary, height: 1.4)),
        const SizedBox(height: 20),
      ],
      _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text("Code de l'événement", style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.sectionTitle, fontWeight: FontWeight.w600, color: tokens.textPrimary)),
            const SizedBox(height: 6),
            Text("Saisissez le code reçu par mail de l'organisateur", style: TextStyle(color: tokens.textSecondary)),
            const SizedBox(height: 16),
            EventCodeInput(
              controller: _codeController,
              enabled: !_submitting,
              errorText: _codeError,
              onChanged: (_) { if (_codeError != null) setState(() => _codeError = null); },
              onCompleted: _submitCode,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _submitting
                  ? null
                  : () {
                      final code = sanitizeEventCode(_codeController.text);
                      if (!isCompleteEventCode(code)) {
                        setState(() => _codeError = 'Le code comporte 6 chiffres.');
                        return;
                      }
                      _submitCode(code);
                    },
              child: Text(_submitting ? 'Vérification…' : 'Accéder à l’événement'),
            ),
            // Complet : plus d'inscription, même sur le site de l'organisateur.
            // Le code reste utilisable.
            if (detail.event.registrationFull) ...[
              const SizedBox(height: 8),
              const OutlinedButton(key: Key('registration-full'), onPressed: null, child: Text('Inscriptions terminées')),
              const SizedBox(height: 6),
              Text("J'ai déjà un code : saisissez-le ci-dessus, il reste valable.", textAlign: TextAlign.center, style: TextStyle(fontSize: KartType.label, color: tokens.textSecondary)),
            ] else if (detail.registrationUrl != null) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => _openUrl(detail.registrationUrl),
                child: const Text('Pas encore inscrit·e ? S’inscrire', textAlign: TextAlign.center),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  List<Widget> _programSection(SpaceContent content, KartTokens tokens) => [
        if (content.files.isNotEmpty)
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => EventProgramViewer(files: content.files),
            )),
            icon: const Icon(Icons.menu_book_rounded),
            label: const Text('Voir le programme'),
          ),
        for (final (i, group) in groupByDay<SpaceSession>(content.sessions, (s) => s.startsAt).indexed) ...[
          if (i > 0 || content.files.isNotEmpty) const SizedBox(height: 20),
          _SectionTitle(_capitalized(dayLabel(group.key))),
          for (final s in group.value) _SessionTile(session: s, onTap: () => _openSession(s)),
        ],
      ];

  static String _capitalized(String text) => text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

  List<Widget> _infosSection(SpaceContent content, KartTokens tokens) => [
      if (!content.practical.isEmpty) ...[
        const _SectionTitle('Infos pratiques'),
        _PracticalInfo(practical: content.practical, onUrl: _openUrl),
        const SizedBox(height: 20),
      ],
      if (content.speakers.isNotEmpty) ...[
        const _SectionTitle('Intervenants'),
        for (final sp in content.speakers)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: sp.photoUrl != null
                ? SpaceImage(url: sp.photoUrl!, width: 44, height: 44, borderRadius: BorderRadius.circular(22), placeholderIcon: Icons.person_outline)
                : CircleAvatar(
                    radius: 22,
                    backgroundColor: KartTokens.initialsBackground(context),
                    child: Text(sp.name.isEmpty ? '?' : sp.name[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  ),
            title: Text(sp.name, style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.cardTitle, fontWeight: FontWeight.w600, color: tokens.textPrimary)),
            subtitle: sp.subtitle.isEmpty ? null : Text(sp.subtitle, style: TextStyle(fontSize: KartType.body, color: tokens.textSecondary)),
            onTap: sp.bio == null ? null : () => _openSpeaker(sp),
          ),
        const SizedBox(height: 16),
      ],
      if (content.partners.isNotEmpty) ...[
        const _SectionTitle('Partenaires'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final partner in content.partners)
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: isHttpsUrl(partner.websiteUrl) ? () => _openUrl(partner.websiteUrl) : null,
                child: Container(
                  width: 104,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: KartTokens.sheetBlock(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: tokens.softBorder),
                  ),
                  child: Column(
                    children: [
                      if (partner.logoUrl != null)
                        SpaceImage(url: partner.logoUrl!, height: 48, width: 88, fit: BoxFit.contain)
                      else
                        SizedBox(height: 48, child: Icon(Icons.business_rounded, color: tokens.textSecondary)),
                      const SizedBox(height: 6),
                      Text(partner.name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: KartType.label, color: tokens.textPrimary)),
                      if (partner.tier != null)
                        Text(partner.tier!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: KartType.label, color: tokens.textSecondary)),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
      ],
    ];

  void _openSession(SpaceSession s) {
    final tokens = KartTokens.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => GlassSheet(
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    dayLabel(sessionDay(s.startsAt)),
                    '${sessionTime(s.startsAt)}${s.endsAt != null ? ' – ${sessionTime(s.endsAt)}' : ''}',
                    s.typeLabel,
                    if (s.room != null) s.room!,
                  ].join(' · '),
                  style: TextStyle(color: tokens.textSecondary, fontSize: KartType.secondary),
                ),
                const SizedBox(height: 8),
                Text(s.title, style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.sectionTitle, fontWeight: FontWeight.w600, color: tokens.textPrimary)),
                if (s.speakers.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  for (final sp in s.speakers)
                    Text('${sp.name}${sp.roleLabel != null ? ' — ${sp.roleLabel}' : ''}', style: TextStyle(color: tokens.textPrimary)),
                ],
                if (s.description != null) ...[
                  const SizedBox(height: 12),
                  Text(s.description!, style: TextStyle(color: tokens.textSecondary, height: 1.4)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openSpeaker(SpaceSpeaker sp) {
    final tokens = KartTokens.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => GlassSheet(
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sp.name, style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.sectionTitle, fontWeight: FontWeight.w600, color: tokens.textPrimary)),
                if (sp.subtitle.isNotEmpty) Text(sp.subtitle, style: TextStyle(color: tokens.textSecondary)),
                const SizedBox(height: 12),
                Text(sp.bio ?? '', style: TextStyle(color: tokens.textPrimary, height: 1.4)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bloc fixe en haut du défilement, de hauteur constante.
class _FixedHeader extends StickyHeaderDelegate {
  _FixedHeader({required super.height, required super.child});
}

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: tokens.textSecondary),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(fontSize: KartType.body, color: tokens.textSecondary))),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.sectionTitle, fontWeight: FontWeight.w600, color: KartTokens.of(context).textPrimary)),
      );
}

class _Card extends StatelessWidget {
  final Widget child;

  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: KartTokens.sheetBlock(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tokens.softBorder),
      ),
      child: child,
    );
  }
}

class _SessionTile extends StatelessWidget {
  final SpaceSession session;
  final VoidCallback onTap;

  const _SessionTile({required this.session, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    final time = '${sessionTime(session.startsAt)}${session.endsAt != null ? ' – ${sessionTime(session.endsAt)}' : ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: KartTokens.sheetBlock(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: tokens.softBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text([time, session.typeLabel, if (session.room != null) session.room!].join(' · '), style: TextStyle(fontSize: KartType.label, color: tokens.textSecondary)),
              const SizedBox(height: 2),
              Text(session.title, style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.cardTitle, fontWeight: FontWeight.w600, color: tokens.textPrimary)),
              if (session.speakers.isNotEmpty)
                Text(session.speakers.map((s) => s.name).join(', '), style: TextStyle(fontSize: KartType.body, color: tokens.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PracticalInfo extends StatelessWidget {
  final SpacePractical practical;
  final Future<void> Function(String?) onUrl;

  const _PracticalInfo({required this.practical, required this.onUrl});

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    final style = TextStyle(fontSize: KartType.body, color: tokens.textPrimary, height: 1.4);
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (practical.address != null) _InfoLine(icon: Icons.place_outlined, text: practical.address!),
          if (practical.access != null) ...[const SizedBox(height: 8), Text(practical.access!, style: style)],
          if (practical.info != null) ...[const SizedBox(height: 8), Text(practical.info!, style: style)],
          if (practical.hasContact) ...[
            const SizedBox(height: 8),
            Text(
              'Contact : ${[practical.contactName, practical.contactEmail, practical.contactPhone].whereType<String>().join(' · ')}',
              style: TextStyle(fontSize: KartType.body, color: tokens.textSecondary),
            ),
          ],
          if (isHttpsUrl(practical.websiteUrl))
            TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => onUrl(practical.websiteUrl),
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('Site'),
            ),
        ],
      ),
    );
  }
}
