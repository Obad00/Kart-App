import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';
import '../../auth/providers/auth_provider.dart';
import '../../company_community/ui/event_participant_scan_page.dart';
import '../../company_community/services/company_community_service.dart';
import '../../company_community/widgets/participant_list_widgets.dart';
import '../../../shared/utils/file_share.dart';
import '../../explore/models/explore_user.dart';
import '../../../shared/services/card_service.dart';
import '../../../shared/widgets/app_loader.dart';
import '../../../shared/widgets/expandable_text.dart';
import '../models/highlight_model.dart';
import '../providers/highlight_provider.dart';
import '../../../core/theme/kart_tokens.dart';
import '../../../core/theme/kart_type.dart';
import '../../event_space/models/event_space_models.dart';
import '../../event_space/utils/event_space_logic.dart';
import '../../event_space/widgets/event_header.dart';
import '../../event_space/widgets/event_page_frame.dart';

/// Ouverte en tapant sur un highlight d'événement (voir highlight_bar.dart) :
/// affiche les infos de l'événement (thème, lieu, date, description) ainsi
/// que les autres participants déjà inscrits, avec la possibilité de se
/// connecter à eux directement — même bouton "glisser pour se connecter"
/// que dans Explorer.
class EventHighlightDetailPage extends StatefulWidget {
  final int eventId;
  final String fallbackName;

  /// Highlight de la personne pour cet événement : interrupteur « Afficher
  /// sur ma carte » (retirer puis remettre). Absent : pas d'interrupteur.
  final HighlightModel? highlight;

  const EventHighlightDetailPage({
    super.key,
    required this.eventId,
    required this.fallbackName,
    this.highlight,
  });

  @override
  State<EventHighlightDetailPage> createState() =>
      _EventHighlightDetailPageState();
}

class _EventHighlightDetailPageState extends State<EventHighlightDetailPage> {
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _event;
  List<ExploreUser> _attendees = [];
  late bool _onCard = widget.highlight?.isActive ?? false;
  bool _togglingCard = false;
  bool _togglingBroadcast = false;
  final _scroll = ScrollController();
  final _nameKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Retire le highlight de la carte ou l'y remet (le serveur désactive
  /// alors les autres highlights, comme pour un highlight personnel).
  ///
  /// Enregistrement et rechargement séparés : seul un échec de
  /// l'enregistrement est annoncé, et l'interrupteur reste alors à sa
  /// position d'avant. Un rechargement de la liste qui échoue n'annule rien.
  Future<void> _setOnCard(bool value) async {
    final highlight = widget.highlight;
    if (highlight == null || _togglingCard) return;
    setState(() => _togglingCard = true);
    try {
      if (value) {
        await CardService.activateHighlight(highlight.id);
      } else {
        await CardService.deactivateHighlight(highlight.id);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _togglingCard = false);
        FeedbackOverlay.showError(context, title: 'Changement non enregistré', subtitle: saveErrorMessage(e));
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _onCard = value;
      _togglingCard = false;
    });
    try {
      await context.read<HighlightProvider>().loadHighlights();
    } catch (_) {
      // La liste se rechargera plus tard ; l'enregistrement a réussi.
    }
  }

  /// Diffusion du highlight à tous les inscrits (équipe organisatrice).
  /// L'interrupteur reste à sa position si l'enregistrement échoue.
  Future<void> _setBroadcast(bool value) async {
    final event = _event;
    if (event == null || _togglingBroadcast) return;
    setState(() => _togglingBroadcast = true);
    try {
      final saved = await CardService.setEventHighlightBroadcast(widget.eventId, value);
      if (!mounted) return;
      setState(() => _event = {...event, 'highlight_broadcast_enabled': saved});
      FeedbackOverlay.showSuccess(
        context,
        title: saved ? 'Highlight affiché pour tous les inscrits' : 'Visible par votre équipe uniquement',
        subtitle: 'L\'événement n\'est ni publié ni dépublié pour autant.',
      );
      // Rechargement de la liste : un échec ici n'annule pas l'enregistrement.
      try {
        await context.read<HighlightProvider>().loadHighlights();
      } catch (_) {}
    } catch (e) {
      if (!mounted) return;
      final data = e is DioException ? e.response?.data : null;
      final message = data is Map ? data['message']?.toString() : null;
      FeedbackOverlay.showError(context, title: 'Changement non enregistré', subtitle: message ?? saveErrorMessage(e));
    } finally {
      if (mounted) setState(() => _togglingBroadcast = false);
    }
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await CardService.fetchEventAttendees(widget.eventId);
      final attendees = (data['attendees'] as List? ?? [])
          .map((e) => ExploreUser.fromJson(e as Map<String, dynamic>))
          .toList();
      if (!mounted) return;
      setState(() {
        _event = data['event'] as Map<String, dynamic>?;
        _attendees = attendees;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is DioException
            ? (e.response?.data is Map
                    ? (e.response?.data as Map)['message']?.toString()
                    : null) ??
                'Impossible de charger cet événement.'
            : 'Impossible de charger cet événement.';
        _isLoading = false;
      });
    }
  }

  /// Fiche légère (identité + coordonnées si staff + connexion), pas la
  /// carte publique complète — remonté côté produit : la fiche complète
  /// (stats, réseaux sociaux, expériences) était "trop chargée" pour ce
  /// simple aperçu depuis une liste de participants d'événement, un besoin
  /// différent de "voir tout"/PublicCardPage ailleurs dans l'app.
  String _statusToString(ConnectionStatus status) {
    switch (status) {
      case ConnectionStatus.pendingSent:
        return 'pending_sent';
      case ConnectionStatus.pendingReceived:
        return 'pending_received';
      case ConnectionStatus.contact:
        return 'contact';
      case ConnectionStatus.none:
        return 'none';
    }
  }

  void _openAttendeeCard(ExploreUser user) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ParticipantDetailSheet(
        displayName: user.name,
        subtitle: [user.jobTitle, user.company]
            .where((s) => (s ?? '').isNotEmpty)
            .join(' · '),
        // Coordonnées visibles uniquement si le backend les a envoyées
        // (collaborateur/admin de l'entreprise organisatrice) — cf.
        // EventController::attendees().
        email: user.email,
        phone: user.phone,
        isPresent: user.isPresent,
        eventHasEnded: _eventHasEnded(),
        onBadge: _isCompanyStaff(context) && user.eventParticipantId != null
            ? (format) => _downloadBadge(user, format)
            : null,
        userId: user.id,
        connectionStatus: _statusToString(user.connectionStatus),
        connectionRequestId: user.connectionRequestId,
      ),
    );
  }

  /// Badge d'un participant (équipe organisatrice), disponible avant comme
  /// après l'événement.
  Future<void> _downloadBadge(ExploreUser user, String format) async {
    final participantId = user.eventParticipantId;
    if (participantId == null) return;
    try {
      final bytes = await CompanyCommunityService().fetchParticipantBadge(widget.eventId, participantId, format);
      if (!mounted) return;
      await shareDownloadedFile(
        context,
        bytes: bytes,
        fileName: 'badge-${widget.eventId}-$participantId',
        format: format,
        subject: 'Badge · ${user.name}',
        successTitle: 'Badge téléchargé',
        successSubtitle: 'Le badge de ${user.name} est prêt.',
      );
    } catch (_) {
      if (!mounted) return;
      FeedbackOverlay.showError(context,
          title: 'Badge indisponible', subtitle: "Le badge n'a pas pu être préparé. Réessayez dans un instant.");
    }
  }

  /// Bascule présent/absent — le backend refuse tant que l'événement n'est
  /// pas terminé (cf. EventController::updateParticipantPresence()), donc
  /// ce badge n'est rendu tappable que dans ce cas (voir build() plus bas).
  /// Optimiste (met à jour la ligne immédiatement) : ce n'est qu'une
  /// correction ponctuelle, pas une action qui a besoin d'être confirmée
  /// visuellement par un aller-retour réseau perceptible.
  Future<void> _toggleAttendeePresence(ExploreUser user) async {
    final participantId = user.eventParticipantId;
    if (participantId == null) return;
    final next = !(user.isPresent ?? false);

    setState(() {
      _attendees = _attendees
          .map((a) => a.id == user.id ? a.copyWith(isPresent: next) : a)
          .toList();
    });

    try {
      await CardService.setEventParticipantPresence(
        widget.eventId,
        participantId,
        next,
      );
    } catch (e) {
      if (!mounted) return;
      // Retour à l'état précédent : la mise à jour optimiste ne doit pas
      // laisser croire qu'un changement a eu lieu si le serveur l'a refusé.
      setState(() {
        _attendees = _attendees
            .map((a) => a.id == user.id ? a.copyWith(isPresent: !next) : a)
            .toList();
      });
      FeedbackOverlay.showError(
        context,
        title: 'Erreur',
        subtitle: 'Impossible de mettre à jour la présence.',
      );
    }
  }

  /// Collaborateur/admin de l'entreprise qui a créé CET événement
  /// (event.company_id === son company_id) — même calcul que le backend
  /// (EventController::attendees()), qui conditionne déjà l'envoi de
  /// isPresent/email/phone à ce même test. N'importe quel company_role
  /// (pas seulement owner/admin) : remonté côté produit, "admin OU membre
  /// de l'entreprise" doit voir la présence, pas seulement l'admin.
  bool _isCompanyStaff(BuildContext context) {
    final companyId = _event?['company_id'];
    final userCompanyId = context.read<AuthProvider>().user?.companyId;
    return companyId != null && userCompanyId != null && companyId == userCompanyId;
  }

  /// Icône "scanner les participants" — même condition que ci-dessus, plus
  /// événement pas encore terminé : c'est ce contexte-là qui lève toute
  /// ambiguïté avec le scan habituel (carte → ajout aux contacts).
  bool _canScanParticipants(BuildContext context) {
    // Permission company.events.checkin de /me (repli : tout membre de
    // l'entreprise, la règle précédente, pour un backend plus ancien).
    final canScan = context.read<AuthProvider>().user?.canScanCompanyEvents == true;
    return _isCompanyStaff(context) && canScan && !_eventHasEnded();
  }

  /// Un événement terminé n'a plus besoin d'être scanné — plus personne
  /// n'arrive à ce moment-là. Même calcul que CompanyEventSummary.hasEnded
  /// côté "Ma communauté", reproduit ici faute de date de fin dans la
  /// réponse d'attendees() sous une autre forme.
  bool _eventHasEnded() {
    final endsAt = _event?['ends_at'] as String?;
    if (endsAt == null || endsAt.isEmpty) return false;
    final date = DateTime.tryParse(endsAt);
    return date != null && date.isBefore(DateTime.now());
  }

  void _openParticipantScan(BuildContext context) {
    final event = _event;
    if (event == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EventParticipantScanPage(
          eventId: widget.eventId,
          eventName: event['name'] as String? ?? widget.fallbackName,
        ),
      ),
    ).then((_) {
      // Le scan met à jour la présence côté serveur pendant qu'on est sur
      // l'écran caméra — sans ce rechargement, il fallait quitter puis
      // revenir sur le highlight pour voir le participant scanné apparaître.
      if (mounted) _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final event = _event;
    final detail = event == null || _error != null ? null : _detailOf(event);
    return EventPageFrame(
      controller: _scroll,
      title: detail?.event.name ?? widget.fallbackName,
      event: detail?.event,
      placeholder: _isLoading ? const AppLoader(label: "Chargement de l'événement...") : _buildError(),
      nameKey: _nameKey,
      onRefresh: _load,
      action: detail != null && _canScanParticipants(context)
          ? EventBarButton(
              child: IconButton(
                tooltip: 'Scanner les participants',
                padding: EdgeInsets.zero,
                color: KartTokens.night,
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 22),
                onPressed: () => _openParticipantScan(context),
              ),
            )
          : null,
      header: detail == null ? const SizedBox.shrink() : _buildHeader(event!, detail),
      slivers: detail == null ? const [] : [_buildAttendees()],
    );
  }

  /// Même en-tête que l'espace événement. Le serveur ne donne ici ni
  /// l'organisateur ni l'édition.
  EventSpaceDetail _detailOf(Map<String, dynamic> event) => EventSpaceDetail(
        locked: false,
        event: SpaceEvent.fromJson({'id': widget.eventId, 'name': widget.fallbackName, ...event}),
        ended: _eventHasEnded(),
      );

  Widget _buildHeader(Map<String, dynamic> event, EventSpaceDetail detail) {
    final tokens = KartTokens.of(context);
    final theme = (event['theme'] as String?)?.trim() ?? '';
    final description = detail.event.description;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EventHeader(
          detail: detail,
          nameKey: _nameKey,
          theme: theme.isEmpty ? null : theme,
          onPlace: detail.place.isEmpty
              ? null
              : () => EventPageFrame.launch(context, itineraryUri(detail.place, apple: defaultTargetPlatform == TargetPlatform.iOS)),
        ),
        if (description != null) ...[
          const SizedBox(height: 16),
          ExpandableText(
            description,
            style: TextStyle(fontSize: KartType.body, height: 1.4, color: tokens.textSecondary),
            accentColor: KartTokens.readableBlue(context),
          ),
        ],
        if (_isCompanyStaff(context)) ...[const SizedBox(height: 16), _buildBroadcastSwitch(event)],
        if (widget.highlight != null) ...[
          const SizedBox(height: 12),
          _switchBlock(
            key: const Key('event-highlight-on-card'),
            title: 'Afficher cet événement sur ma carte',
            subtitle: _onCard
                ? 'Votre carte montre cet événement. Vous pouvez le retirer à tout moment.'
                : 'Retiré de votre carte. Vous pouvez le remettre à tout moment.',
            value: _onCard,
            onChanged: _togglingCard ? null : _setOnCard,
          ),
        ],
      ],
    );
  }

  Widget _switchBlock({
    required Key key,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    final tokens = KartTokens.of(context);
    return Material(
      color: KartTokens.sheetBlock(context),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        key: key,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        title: Text(title, style: TextStyle(fontSize: KartType.body, fontWeight: KartType.bold, color: tokens.textPrimary)),
        subtitle: Text(subtitle, style: TextStyle(fontSize: KartType.secondary, height: 1.35, color: tokens.textSecondary)),
        value: value,
        onChanged: onChanged,
      ),
    );
  }

  /// Mêmes ParticipantListTile et ParticipantDetailSheet que « Ma communauté ».
  /// Présence, email et téléphone : le serveur ne les envoie qu'à l'équipe de
  /// l'entreprise organisatrice (EventController::attendees()).
  Widget _buildAttendees() {
    final ended = _eventHasEnded();
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 32 + MediaQuery.paddingOf(context).bottom),
      sliver: SliverList.list(
        children: [
          Text(
            _attendees.isEmpty ? 'Aucun autre participant pour le moment' : 'Participants (${_attendees.length})',
            style: TextStyle(
              fontFamily: KartType.titles,
              fontSize: KartType.sectionTitle,
              fontWeight: FontWeight.w600,
              color: KartTokens.of(context).textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          for (final user in _attendees)
            ParticipantListTile(
              displayName: user.name,
              subtitle: [user.jobTitle, user.company].where((s) => (s ?? '').isNotEmpty).join(' · '),
              isPresent: user.isPresent,
              eventHasEnded: ended,
              onTap: () => _openAttendeeCard(user),
              // Correction manuelle seulement une fois l'événement terminé :
              // avant, le backend la refuse (422) et le scan fait foi.
              onTogglePresence: user.isPresent != null && user.eventParticipantId != null && ended
                  ? () => _toggleAttendeePresence(user)
                  : null,
            ),
        ],
      ),
    );
  }

  /// Interrupteur « Afficher pour tous les inscrits » : même donnée et même
  /// route que le CRM. Sans la permission (agent d'accueil), l'état est
  /// visible mais l'interrupteur est grisé.
  Widget _buildBroadcastSwitch(Map<String, dynamic> event) {
    final enabled = event['highlight_broadcast_enabled'] == true;
    final canChange = event['can_feature_highlight'] == true;
    return _switchBlock(
      key: const Key('event-highlight-broadcast'),
      title: 'Afficher pour tous les inscrits',
      subtitle: [
        enabled ? 'Tous les inscrits voient ce highlight dans l\'app.' : 'Visible par votre équipe uniquement.',
        'Ne publie pas l\'événement.',
        if (!canChange) 'Seul un responsable de l\'événement peut changer ce réglage.',
      ].join(' '),
      value: enabled,
      onChanged: canChange && !_togglingBroadcast ? _setBroadcast : null,
    );
  }

  Widget _buildError() => ListView(
        padding: const EdgeInsets.all(32),
        children: [
          Text(_error ?? 'Impossible de charger cet événement.',
              textAlign: TextAlign.center, style: TextStyle(color: KartTokens.of(context).textPrimary)),
          const SizedBox(height: 16),
          FilledButton(onPressed: _load, child: const Text('Réessayer')),
        ],
      );
}
