import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../../../shared/widgets/app_loader.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/glass_sheet.dart';
import '../../../shared/widgets/photo_viewer.dart';
import '../models/event_space_models.dart';
import '../services/event_space_service.dart';
import '../utils/event_space_logic.dart';
import '../widgets/event_code_input.dart';
import '../widgets/events_to_follow_section.dart' show EventTag;
import '../widgets/report_sheet.dart';
import '../widgets/space_image.dart';
import 'event_participants_page.dart';
import 'event_program_viewer.dart';
import 'event_visibility_sheet.dart';
import '../../../core/theme/kart_type.dart';

/// Espace d'un événement. Sans accès : aperçu (affiche, nom, dates, ville,
/// organisateur, description) et demande du code tout de suite. Avec accès :
/// programme, intervenants, partenaires, infos pratiques (si remplis) et
/// participants (toujours).
class EventSpacePage extends StatefulWidget {
  final int eventId;

  /// Carte déjà connue (Explorer) : affichée pendant le chargement.
  final SpaceEvent? preview;

  const EventSpacePage({super.key, required this.eventId, this.preview, this.service});

  /// Pour les tests.
  final EventSpaceService? service;

  @override
  State<EventSpacePage> createState() => _EventSpacePageState();
}

class _EventSpacePageState extends State<EventSpacePage> {
  late final EventSpaceService _service = widget.service ?? EventSpaceService();
  final _codeController = TextEditingController();
  EventSpaceDetail? _detail;
  String? _loadError;
  bool _loading = true;
  bool _submitting = false;
  String? _codeError;
  bool _reminderHandled = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _codeController.dispose();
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
      });
      _maybeRemind(detail);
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

  Future<void> _openUrl(String? url) async {
    if (!isHttpsUrl(url)) return;
    final ok = await launchUrl(Uri.parse(url!.trim()), mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      FeedbackOverlay.showError(context, title: 'Lien indisponible', subtitle: "Impossible d'ouvrir ce lien.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    final detail = _detail;
    final appBar = GlassAppBar(
      title: Text(detail?.event.name ?? widget.preview?.name ?? 'Événement'),
      actions: [
        if (detail != null)
          PopupMenuButton<String>(
            tooltip: 'Plus',
            onSelected: (value) {
              if (value == 'report') {
                showReportSheet(context, targetType: 'event', targetId: widget.eventId, targetName: detail.event.name);
              }
            },
            itemBuilder: (_) => const [PopupMenuItem(value: 'report', child: Text("Signaler l'événement"))],
          ),
      ],
    );
    final top = appBar.preferredSize.height + MediaQuery.of(context).padding.top;

    Widget body;
    if (_loading && detail == null) {
      body = Padding(padding: EdgeInsets.only(top: top), child: const AppLoader(label: "Chargement de l'événement..."));
    } else if (detail == null) {
      body = Padding(
        padding: EdgeInsets.fromLTRB(32, top + 32, 32, 32),
        child: Column(
          children: [
            Text(_loadError ?? "Cet événement n'est pas disponible.", textAlign: TextAlign.center, style: TextStyle(color: tokens.textPrimary)),
            const SizedBox(height: 16),
            FilledButton(onPressed: () { setState(() => _loading = true); _load(); }, child: const Text('Réessayer')),
          ],
        ),
      );
    } else {
      body = RefreshIndicator(
        edgeOffset: top,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16, top + 12, 16, 32 + MediaQuery.of(context).padding.bottom),
          children: [
            _Header(event: detail.event, onWebsite: _openUrl),
            const SizedBox(height: 16),
            if (detail.locked) ..._lockedSection(detail, tokens) else ..._openSections(detail, tokens),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      extendBodyBehindAppBar: true,
      appBar: appBar,
      body: body,
    );
  }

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
                child: const Text('Pas encore inscrit·e ? S’inscrire'),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  List<Widget> _openSections(EventSpaceDetail detail, KartTokens tokens) {
    final content = detail.content;
    // Adresse et site : une seule fois s'ils sont déjà dans l'en-tête.
    final practical = content.practical.withoutRepeats(detail.event);
    final p = detail.participation;
    return [
      if (p != null && detail.networkingEnabled) ...[
        _VisibilityCard(
          eventId: widget.eventId,
          visible: p.networkingOptIn,
          onChanged: _load,
        ),
        const SizedBox(height: 16),
      ],
      if (content.hasProgram) ...[
        const _SectionTitle('Programme'),
        if (content.files.isNotEmpty)
          FilledButton.tonalIcon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => EventProgramViewer(files: content.files),
            )),
            icon: const Icon(Icons.menu_book_rounded),
            label: const Text('Voir le programme'),
          ),
        for (final group in groupByDay<SpaceSession>(content.sessions, (s) => s.startsAt)) ...[
          const SizedBox(height: 12),
          Text(dayLabel(group.key), style: TextStyle(fontSize: KartType.body, fontWeight: FontWeight.w600, color: tokens.textPrimary)),
          const SizedBox(height: 6),
          for (final s in group.value) _SessionTile(session: s, onTap: () => _openSession(s)),
        ],
        const SizedBox(height: 16),
      ],
      if (content.speakers.isNotEmpty) ...[
        const _SectionTitle('Intervenants'),
        for (final sp in content.speakers)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: sp.photoUrl != null
                ? SpaceImage(url: sp.photoUrl!, width: 44, height: 44, borderRadius: BorderRadius.circular(22), placeholderIcon: Icons.person_outline)
                : CircleAvatar(radius: 22, child: Text(sp.name.isEmpty ? '?' : sp.name[0].toUpperCase())),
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
                    color: tokens.softFill,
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
      if (!practical.isEmpty) ...[
        const _SectionTitle('Infos pratiques'),
        _PracticalInfo(practical: practical, onUrl: _openUrl),
        const SizedBox(height: 16),
      ],
      const _SectionTitle('Participants'),
      _Card(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.groups_rounded, color: tokens.activeBlue),
          title: Text(detail.isTeam ? 'Tous les inscrits' : 'Voir les participants', style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.cardTitle, fontWeight: FontWeight.w600, color: tokens.textPrimary)),
          subtitle: Text(
            detail.isTeam
                ? "En tant qu'organisateur, vous voyez tous les inscrits, visibles ou non."
                : detail.participantsListOpen
                    ? 'Les participants qui ont activé leur visibilité.'
                    : 'Activez votre visibilité pour voir les participants et être vu·e.',
            style: TextStyle(fontSize: KartType.body, color: tokens.textSecondary),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => EventParticipantsPage(eventId: widget.eventId, eventName: detail.event.name),
            ));
            if (mounted) _load();
          },
        ),
      ),
    ];
  }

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

/// En-tête : affiche nette sur son propre flou, puis titre, date et lieu, et
/// l'organisateur sur verre dépoli. Texte blanc sur un voile assez sombre
/// pour rester lisible sur une affiche claire.
class _Header extends StatelessWidget {
  final SpaceEvent event;
  final Future<void> Function(String?) onWebsite;

  const _Header({required this.event, required this.onWebsite});

  static const _night = Color(0xFF002842);

  @override
  Widget build(BuildContext context) {
    final image = event.imageUrl;
    final muted = Colors.white.withValues(alpha: 0.85);
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: _night)),
          if (image != null)
            Positioned.fill(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28, tileMode: TileMode.clamp),
                child: CachedNetworkImage(imageUrl: image, fit: BoxFit.cover, errorWidget: (_, __, ___) => const SizedBox.shrink()),
              ),
            ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black.withValues(alpha: 0.25), Colors.black.withValues(alpha: 0.7)],
                  stops: const [0, 0.5],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (image != null) ...[
                  Semantics(
                    button: true,
                    label: "Voir l'affiche en plein écran",
                    child: GestureDetector(
                      onTap: () => PhotoViewer.show(context, image),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 260),
                        child: Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: CachedNetworkImage(
                              imageUrl: image,
                              fit: BoxFit.contain,
                              placeholder: (_, __) => const SizedBox(height: 180),
                              errorWidget: (_, __, ___) => const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Text(event.name, textAlign: TextAlign.center, style: const TextStyle(fontFamily: KartType.titles, fontSize: KartType.tabTitle, height: 1.2, fontWeight: FontWeight.w600, color: Colors.white)),
                if (event.editionLabel != null)
                  Text(event.editionLabel!, textAlign: TextAlign.center, style: TextStyle(fontSize: KartType.body, fontWeight: FontWeight.w600, color: muted)),
                if (event.registrationFull && !event.ended) ...[
                  const SizedBox(height: 8),
                  const Center(child: EventTag(label: 'Complet', background: Colors.white, foreground: Colors.black)),
                ],
                const SizedBox(height: 8),
                _line(Icons.event_rounded, eventDatesLabel(event.startsAtDate, event.endsAt), muted),
                _line(Icons.place_outlined, event.fullPlace, muted),
                if (event.organizerName != null || isHttpsUrl(event.websiteUrl)) ...[
                  const SizedBox(height: 14),
                  _glass(context),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(IconData icon, String text, Color color) {
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: KartType.body, color: color, fontFeatures: const [FontFeature.liningFigures()])),
          ),
        ],
      ),
    );
  }

  Widget _glass(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18, tileMode: TileMode.clamp),
          child: Container(
            padding: EdgeInsets.fromLTRB(14, 12, 14, isHttpsUrl(event.websiteUrl) ? 4 : 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            child: Column(
              children: [
                if (event.organizerName != null)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (event.organizerLogoUrl != null) ...[
                        ClipOval(
                          child: Container(
                            color: Colors.white,
                            padding: const EdgeInsets.all(4),
                            child: CachedNetworkImage(imageUrl: event.organizerLogoUrl!, width: 26, height: 26, fit: BoxFit.contain, errorWidget: (_, __, ___) => const Icon(Icons.business_rounded, size: 22, color: _night)),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Flexible(child: Text('Organisé par ${event.organizerName}', style: const TextStyle(fontSize: KartType.body, fontWeight: FontWeight.w600, color: Colors.white))),
                    ],
                  ),
                if (isHttpsUrl(event.websiteUrl))
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size.fromHeight(44)),
                    onPressed: () => onWebsite(event.websiteUrl),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text("Site de l'événement", style: TextStyle(fontSize: KartType.body, fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
          ),
        ),
      );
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
        color: tokens.softFill,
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
            color: tokens.softFill,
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

class _VisibilityCard extends StatefulWidget {
  final int eventId;
  final bool visible;
  final Future<void> Function() onChanged;

  const _VisibilityCard({required this.eventId, required this.visible, required this.onChanged});

  @override
  State<_VisibilityCard> createState() => _VisibilityCardState();
}

class _VisibilityCardState extends State<_VisibilityCard> {
  bool _busy = false;

  // Enregistrement puis rechargement, séparés : un rechargement qui échoue
  // n'est pas annoncé comme un échec d'enregistrement.
  Future<void> _toggle(bool value) async {
    setState(() => _busy = true);
    try {
      await EventSpaceService().setVisibility(widget.eventId, value);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        FeedbackOverlay.showError(context, title: 'Réglage non enregistré', subtitle: saveErrorMessage(e));
      }
      return;
    }
    try {
      await widget.onChanged();
    } catch (_) {
      // Rechargé au prochain affichage ; le réglage est enregistré.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    return _Card(
      child: SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        value: widget.visible,
        onChanged: _busy ? null : _toggle,
        title: Text('Me rendre visible dans les participants', style: TextStyle(fontFamily: KartType.titles, fontSize: KartType.sectionTitle, fontWeight: FontWeight.w600, color: tokens.textPrimary)),
        subtitle: Text(
          widget.visible
              ? 'Les participants visibles vous voient et peuvent vous proposer une connexion.'
              : 'Vous ne voyez pas les autres participants et ils ne vous voient pas.',
          style: TextStyle(fontSize: KartType.body, color: tokens.textSecondary),
        ),
      ),
    );
  }
}
