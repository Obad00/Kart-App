import '../../public_card_settings/models/public_card_settings.dart'
    show EffectiveAccent;
import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../shared/widgets/avatar_initials.dart';
import '../../../shared/widgets/card_header_image.dart';
import '../../../shared/utils/company_color_helper.dart'
    show readableForegroundOn;
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/kart_tokens.dart';
import '../data/public_card_service.dart';
import '../../../shared/services/card_service.dart';
import '../widgets/compact_profile_card.dart';
import '../widgets/lead_capture_sheet.dart';
import '../../../shared/widgets/photo_viewer.dart';
import '../../../shared/widgets/skill_chip.dart';
import '../../../shared/utils/initials.dart';
import '../../../shared/widgets/bottom_nav_metrics.dart';
import '../../contacts/providers/contacts_provider.dart';
import '../../contacts/providers/highlight_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../explore/models/explore_user.dart';
import '../../../shared/utils/status_bar_style.dart';
import '../../explore/providers/connection_store.dart';
import '../../explore/widgets/connect_action_button.dart';
import '../../event_space/widgets/report_sheet.dart';
import '../../../shared/widgets/expandable_text.dart';
import '../../../shared/widgets/glass_sheet.dart';
import '../../../core/ui/feedback/feedback_overlay.dart';

// Même bleu (indigo) que CompletionSections._interestsAccentColor côté
// profil — cohérence entre l'affichage lecture seule ici et l'éditeur.
const _interestsAccentColor = Color(0xFF6366F1);

class PublicCardPage extends StatefulWidget {
  final String slug;

  /// Renseigné uniquement quand cette page affiche un contact déjà
  /// enregistré (ouverte depuis la liste des contacts) — permet de proposer
  /// des actions propres à un contact (ex: le déplacer vers un highlight).
  /// Reste `null` pour une carte publique consultée par un visiteur.
  final int? contactId;

  /// État de la mise en relation déjà connu par l'écran qui ouvre cette
  /// page (Explorer, Mes demandes...). Sert de repli quand la réponse de
  /// /cards/{slug} est moins à jour — typiquement resservie par le cache
  /// hors-ligne après un échec réseau : le profil affichait alors
  /// "Se connecter" alors que la liste, elle, montrait bien Accepter/
  /// Refuser pour la même personne (remonté côté produit).
  final ConnectionStatus? initialConnectionStatus;
  final int? initialConnectionRequestId;

  /// Coordonnées visibles UNIQUEMENT parce que le viewer est
  /// collaborateur/admin de l'entreprise organisatrice d'un événement où
  /// cette personne est inscrite (cf. EventController::attendees(), qui ne
  /// les envoie que dans ce cas précis) — jamais celles, publiques ou non,
  /// de la carte elle-même. `null` : rien à ajouter, la carte se comporte
  /// exactement comme partout ailleurs dans l'app (Explorer, "voir tout"...).
  final String? organizerContactEmail;
  final String? organizerContactPhone;

  const PublicCardPage({
    super.key,
    required this.slug,
    this.contactId,
    this.initialConnectionStatus,
    this.initialConnectionRequestId,
    this.organizerContactEmail,
    this.organizerContactPhone,
  });

  @override
  State<PublicCardPage> createState() => _PublicCardPageState();
}

class _PublicCardPageState extends State<PublicCardPage>
    with TickerProviderStateMixin {
  final _service = PublicCardService();
  Map<String, dynamic>? card;
  bool isLoading = true;
  // "Voir plus" pour Compétences/Centres d'intérêt au-delà de _chipsPreviewCount
  // puces — sans ça, un profil bien rempli étalait des dizaines de puces
  // d'un coup.
  bool _skillsExpanded = false;
  bool _interestsExpanded = false;
  // Une photo dont les octets sont invalides/corrompus (ex: upload
  // interrompu côté propriétaire de la carte) faisait planter le décodage
  // à chaque repaint (erreur "source image cannot be decoded" répétée en
  // boucle) au lieu de simplement retomber sur les initiales.
  static const _chipsPreviewCount = 8;

  int? get _ownerId => int.tryParse('${card?['user_id']}');

  /// Sa propre carte : parties vides gardées, avec une invitation à les remplir.
  bool get _isOwner {
    final viewerId = context.read<AuthProvider>().user?.id;
    return viewerId != null && viewerId == _ownerId;
  }

  /// Relation avec cette personne, commune à tous les écrans.
  ConnectionLink get _link {
    final fallback = widget.initialConnectionStatus ?? ConnectionStatus.none;
    final id = _ownerId;
    if (id == null) return ConnectionLink(fallback, widget.initialConnectionRequestId);
    return ConnectionStore.instance
        .linkOf(id, fallback: fallback, fallbackRequestId: widget.initialConnectionRequestId);
  }

  // Déjà un contact : page ouverte depuis les contacts, ou relation établie
  // (demande acceptée, scan) même en arrivant par un lien ou un QR.
  bool get _isConnected =>
      widget.contactId != null || _link.status == ConnectionStatus.contact;

  void _onConnectionChanged() {
    if (mounted) setState(() {});
  }

  Color get _accentColor {
    // Couleur choisie par l'API (entreprise, sinon carte, sinon défaut),
    // pour le thème affiché : la même que sur la page web. Absente d'une
    // ancienne API (ou d'une réponse en cache) : repli sur accent_color
    // ci-dessous, comme avant.
    final effective = EffectiveAccent.tryParse(card?['effective_accent']);
    if (effective != null) {
      final light = Theme.of(context).brightness == Brightness.light;
      return effective.forTheme(light ? 'light' : 'dark').color;
    }

    // Thème clair : variante assombrie si le serveur en a calculé une
    // (couleur du propriétaire trop pâle sur fond blanc).
    if (Theme.of(context).brightness == Brightness.light) {
      final light = _parseHexColor(card?['accent_color_light'] as String?);
      if (light != null) return light;
    }
    return _parseHexColor(card?['accent_color'] as String?) ??
        const Color(0xFF2563EB);
  }

  Color? _parseHexColor(String? hex) {
    if (hex == null || hex.isEmpty) return null;
    try {
      final cleaned = hex.replaceAll('#', '');
      if (cleaned.length == 6) {
        return Color(int.parse('FF$cleaned', radix: 16));
      }
    } catch (_) {}
    return null;
  }

  // Même animation d'entrée (fondu + léger glissement) que ProfilePage —
  // remplace l'ancien fondu+zoom avec flottement perpétuel, propre à
  // l'ancien design "carte de visite" de cette page.
  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    ConnectionStore.instance.addListener(_onConnectionChanged);
    _load();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    ));

    _animController.forward();
  }

  @override
  void dispose() {
    ConnectionStore.instance.removeListener(_onConnectionChanged);
    _animController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await _service.fetchCard(widget.slug);
      if (!mounted) return;
      setState(() {
        card = data;
        isLoading = false;
      });

      // Enregistrer automatiquement la vue
      _registerView();
    } catch (e) {
      // Carte introuvable (404 — profil sans carte publique valide) ou
      // erreur réseau : sans ce catch, l'exception n'était jamais
      // rattrapée (isLoading restait bloqué à true — écran quasi noir en
      // thème sombre, juste un spinner) et si l'utilisateur revenait en
      // arrière avant la résolution de la requête, le setState arrivait
      // après dispose() et plantait. On bascule sur l'état "Carte non
      // trouvée" déjà géré par build() (card == null).
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  Future<void> _registerView() async {
    // Le propriétaire qui consulte sa propre carte (aperçu, ou après avoir
    // été redirigé ici par erreur) ne doit jamais compter comme un scan.
    final viewerId = context.read<AuthProvider>().user?.id;
    final ownerId = int.tryParse(card?['user_id']?.toString() ?? '');
    if (viewerId != null && ownerId != null && viewerId == ownerId) return;

    try {
      await CardService.registerCardView(
        slug: widget.slug,
        source: 'qr_scan',
        // Permet au backend de dédupliquer : sans ça, un même visiteur
        // connecté qui rouvre plusieurs fois la carte (ex: navigue plusieurs
        // fois vers un même contact/profil) faisait remonter le compteur de
        // scans à chaque réouverture, au lieu d'une fois par visiteur.
        userId: viewerId,
      );
    } catch (_) {
      // Ignorer les erreurs silencieusement
    }
  }

  /// Signaler ou bloquer la personne (jamais sur sa propre carte).
  Widget _buildSafetyMenu(String fullName) {
    final viewerId = context.read<AuthProvider>().user?.id;
    final ownerId = int.tryParse(card?['user_id']?.toString() ?? '');
    if (ownerId == null || viewerId == null || viewerId == ownerId) {
      return const SizedBox.shrink();
    }
    final name = fullName.isEmpty ? 'cette personne' : fullName;
    return PopupMenuButton<String>(
      tooltip: 'Plus',
      onSelected: (value) async {
        if (value == 'report') {
          showReportSheet(context, targetType: 'user', targetId: ownerId, targetName: name);
        } else if (value == 'block') {
          final blocked = await confirmAndBlock(context, userId: ownerId, name: name);
          if (blocked && mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'report', child: Text('Signaler')),
        PopupMenuItem(value: 'block', child: Text('Bloquer')),
      ],
    );
  }

  Future<void> _showContactForm() async {
    await LeadCaptureSheet.show(
      context,
      slug: widget.slug,
      ownerName: card!['fullname'] ?? 'le proprietaire',
    );
  }

  /// Logo de la carte : celui de l'entreprise si elle impose son
  /// habillage, sinon le logo personnel (même choix que la page web).
  String get _headerLogoUrl {
    final branding = card?['branding'];
    final source = branding is Map ? branding : card;
    final raw = (source?['logo_full'] ?? source?['logo'])?.toString() ?? '';
    if (raw.isEmpty) return '';
    return raw.startsWith('http') ? raw : '${ApiEndpoints.storageUrl}/$raw';
  }

  /// Image du haut de la carte : la photo ; à défaut (absente ou qui ne se
  /// charge pas) le logo de l'entreprise ; à défaut les initiales
  /// (cf. [CardHeaderImage]). La photo, quand il y en a une, s'ouvre en
  /// plein écran au toucher.
  Widget _buildAvatarCircle({
    required String avatarUrl,
    required double radius,
    required Color backgroundColor,
    bool withLogo = true,
    Widget? child,
  }) {
    final circle = CardHeaderImage(
      size: radius * 2,
      avatarUrl: avatarUrl,
      logoUrl: withLogo ? _headerLogoUrl : '',
      backgroundColor: backgroundColor,
      initials: child ??
          Text(getInitials(card?['fullname']?.toString() ?? '', fallback: '?')),
    );

    if (avatarUrl.isEmpty) return circle;

    return GestureDetector(
      onTap: () => PhotoViewer.show(context, avatarUrl),
      child: Hero(tag: avatarUrl, child: circle),
    );
  }

  String _getFirstName() {
    final fullName = card?['fullname']?.toString().trim() ?? '';
    if (fullName.isEmpty) return '';
    return fullName.split(' ').first;
  }

  String _getFieldValue(String key) {
    final rawFields = card?['fields'];
    if (rawFields == null) return '';

    if (rawFields is Map<String, dynamic>) {
      final value = rawFields[key];
      if (value is String && value.isNotEmpty) return value.trim();
      if (value != null && value.toString().isNotEmpty) {
        return value.toString().trim();
      }
      return '';
    }

    if (rawFields is Map) {
      final value = rawFields[key];
      if (value != null && value.toString().isNotEmpty) {
        return value.toString().trim();
      }
      return '';
    }

    debugPrint(
        '_getFieldValue($key) fields is not a Map: ${rawFields.runtimeType}');
    return '';
  }

  /// Ajoute la fiche de cette personne au répertoire du téléphone : la
  /// fiche .vcf générée par le backend (GET /cards/{slug}/vcard, mêmes
  /// champs que sa carte publique) est ouverte dans la feuille de partage,
  /// d'où "Contacts" l'importe en un geste.
  Future<void> _saveToPhoneContacts() async {
    HapticFeedback.lightImpact();
    try {
      final res = await ApiClient.dio.get<String>(
        '/cards/${widget.slug}/vcard',
        options: Options(responseType: ResponseType.plain),
      );
      final file =
          File('${(await getTemporaryDirectory()).path}/${widget.slug}.vcf');
      await file.writeAsString(res.data ?? '');
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: 'text/vcard')]),
      );
    } catch (e) {
      if (!mounted) return;
      debugPrint('❌ Enregistrement du contact impossible : $e');
      FeedbackOverlay.showError(context,
          title: 'Fiche indisponible',
          subtitle: e is DioException
              ? getErrorMessage(e,
                  fallback: "Impossible de récupérer la fiche de ce contact.")
              : "Impossible de récupérer la fiche de ce contact.");
    }
  }

  Future<void> _openUrl(String url) async {
    if (url.isEmpty) return;
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      }
    } catch (_) {
      // Ignorer les erreurs de lancement URL.
    }
  }

  Future<void> _openEmail(String email) async {
    if (email.isEmpty) return;
    final uri = Uri(scheme: 'mailto', path: email);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _openPhone(String phone) async {
    if (phone.isEmpty) return;
    final sanitizedPhone = phone.replaceAll(RegExp(r'\s+'), '');
    final uri = Uri(scheme: 'tel', path: sanitizedPhone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;
    final backgroundColor = colors.surface;
    final email = _getFieldValue('email');
    final phone = _getFieldValue('phone').isNotEmpty
        ? _getFieldValue('phone')
        : _getFieldValue('telephone').isNotEmpty
            ? _getFieldValue('telephone')
            : _getFieldValue('mobile');
    // Ville (digital_cards.city) — champ à plat comme job_title/company,
    // pas soumis à activated_fields (jamais géré via _getFieldValue, qui
    // ne lit que 'fields', un objet construit uniquement à partir des
    // réseaux sociaux/téléphone — 'location' n'y a jamais existé).
    final location = card?['city']?.toString() ?? '';
    final firstName = _getFirstName();
    final skills = _skillsList();
    final experiences = _getExperiences();
    final educations = _getEducations();
    final interests = _getInterests();
    final bio = card?['bio']?.toString().trim() ?? '';
    final socialProfiles = _socialProfiles();
    // Le backend renvoie 'avatar' (chemin relatif, ex. "avatars/foo.jpg"),
    // pas 'avatar_url' — il faut le préfixer avec le domaine de stockage,
    // sauf s'il s'agit déjà d'une URL complète (ex. photo Google OAuth).
    final rawAvatar = card?['avatar']?.toString() ?? '';
    final portraitUrl = rawAvatar.isEmpty
        ? ''
        : (rawAvatar.startsWith('http')
            ? rawAvatar
            : '${ApiEndpoints.storageUrl}/$rawAvatar');
    final fullName = card?['fullname']?.toString() ?? '';
    final jobTitle = card?['job_title']?.toString() ?? '';
    final company = card?['company']?.toString() ?? '';

    if (isLoading) {
      return Scaffold(
        backgroundColor: backgroundColor,
        // Sans AppBar/bouton retour ici, un chargement bloqué (ou une
        // carte introuvable ci-dessous) laissait l'utilisateur bloqué sur
        // le web, sans geste natif "retour" comme sur mobile.
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          systemOverlayStyle: statusBarStyleFor(context),
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        body: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation(
              isDark ? Colors.white : _accentColor,
            ),
          ),
        ),
      );
    }

    if (card == null) {
      return Scaffold(
        backgroundColor: backgroundColor,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          systemOverlayStyle: statusBarStyleFor(context),
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        body: Center(
          child: Text(
            'Carte non trouvée',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      );
    }

    final infoSection = _buildInfoSection(
      colors,
      email: email,
      phone: phone,
      location: location,
    );
    final catalogSection = _buildCatalogSection(colors);

    // Rien d'autre que l'identité à montrer : une seule carte centrée.
    // WhatsApp ne compte pas, il vient du téléphone et non d'un réseau.
    final compact = !_isOwner &&
        bio.isEmpty &&
        experiences.isEmpty &&
        educations.isEmpty &&
        skills.isEmpty &&
        interests.isEmpty &&
        catalogSection == null &&
        socialProfiles.every((p) => p['label'] == 'WhatsApp');

    // Même chrome que ProfilePage (AppBar en verre dépoli + carte d'en-tête
    // + sections en cartes arrondies) — plutôt que l'ancien design "carte
    // de visite" propre à cette page, pour que le détail d'un profil
    // consulté depuis Explorer ait le même en-tête et le même contenu que
    // Mon profil. Pas de Scaffold.appBar : le SliverAppBar (flottant,
    // épinglé) est géré directement dans ce CustomScrollView.
    return Scaffold(
      backgroundColor: backgroundColor,
      // Cette page est parfois ouverte via un PageRouteBuilder à transition
      // personnalisée (depuis la liste des contacts), qui — contrairement à
      // MaterialPageRoute sur iOS — n'active pas le geste natif de retour
      // par glissement. On le réimplémente ici : glisser vers la droite
      // referme la page et revient à la liste des contacts.
      body: GestureDetector(
        onHorizontalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) > 250 &&
              Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          }
        },
        child: Stack(children: [
          if (compact) const Positioned.fill(child: CompactProfileBackground()),
          CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 0,
              floating: true,
              pinned: true,
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              systemOverlayStyle: statusBarStyleFor(context),
              elevation: 0,
              scrolledUnderElevation: 0,
              flexibleSpace: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.surface.withValues(
                        alpha: isDark ? 0.32 : 0.5,
                      ),
                      border: Border(
                        bottom: BorderSide(
                          color: colors.onSurface.withValues(alpha: 0.06),
                          width: 0.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Carte compacte : le nom est déjà au centre de la page.
              title: compact ? null : Text(
                fullName.isEmpty ? 'Profil' : fullName,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: colors.onSurface,
                ),
              ),
              centerTitle: true,
              actions: [_buildSafetyMenu(fullName)],
            ),
            if (compact)
              SliverFillRemaining(
                hasScrollBody: false,
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                      child: Center(
                        child: _buildCompactCard(
                          colors: colors,
                          fullName: fullName,
                          jobTitle: jobTitle,
                          company: company,
                          city: location,
                          avatarUrl: portraitUrl,
                          email: email,
                          phone: phone,
                        ),
                      ),
                    ),
                  ),
                ),
              )
            else
            SliverToBoxAdapter(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        const SizedBox(height: 8),
                        _buildHeaderCard(
                          colors: colors,
                          fullName: fullName,
                          jobTitle: jobTitle,
                          company: company,
                          bio: bio,
                          avatarUrl: portraitUrl,
                          experiences: experiences,
                          connectionsCount:
                              card?['connections_count'] as int? ?? 0,
                          email: email,
                          firstName: firstName,
                        ),
                        const SizedBox(height: 16),
                        if (socialProfiles.isNotEmpty) ...[
                          _buildSocialNetworks(colors, socialProfiles),
                          const SizedBox(height: 16),
                        ],
                        if (infoSection != null) ...[
                          infoSection,
                          const SizedBox(height: 16),
                        ],
                        if (catalogSection != null) ...[
                          catalogSection,
                          const SizedBox(height: 16),
                        ],
                        if (experiences.isNotEmpty || _isOwner) ...[
                          _buildExperiencesSection(colors, experiences),
                          const SizedBox(height: 8),
                        ],
                        if (educations.isNotEmpty || _isOwner) ...[
                          _buildEducationsSection(colors, educations),
                          const SizedBox(height: 8),
                        ],
                        if (skills.isNotEmpty || _isOwner) ...[
                          _buildSkillsSection(colors, skills),
                          const SizedBox(height: 8),
                        ],
                        if (interests.isNotEmpty || _isOwner) ...[
                          _buildInterestsSection(colors, interests),
                          const SizedBox(height: 8),
                        ],
                        const SizedBox(
                            height: 40 + BottomNavMetrics.reservedHeight),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        ]),
      ),
    );
  }

  /// Profil d'une autre personne sans rien d'autre que son identité.
  Widget _buildCompactCard({
    required ColorScheme colors,
    required String fullName,
    required String jobTitle,
    required String company,
    required String city,
    required String avatarUrl,
    required String email,
    required String phone,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final blue = KartTokens.of(context).activeBlue;
    final background = isDark ? const Color(0xFF1E293B) : const Color(0xFFEFF6FF);
    final connections = int.tryParse('${card?['connections_count']}') ?? 0;
    final viewerId = context.watch<AuthProvider>().user?.id;
    final ownerId = _ownerId;
    final connected = _isConnected;

    return CompactProfileCard(
      avatar: _buildAvatarCircle(
        avatarUrl: avatarUrl,
        radius: CompactProfileCard.avatarSize / 2,
        backgroundColor: background,
        // Photo ou initiales, comme demandé : jamais le logo ici.
        withLogo: false,
        child: AvatarInitials(
          initials: getInitials(fullName, fallback: '?'),
          accent: blue,
          background: background,
          fontSize: 36,
        ),
      ),
      name: fullName.isEmpty ? 'Utilisateur' : fullName,
      jobTitle: jobTitle,
      company: company,
      facts: [
        if (city.isNotEmpty) city,
        if (connections > 0) '$connections connexion${connections > 1 ? 's' : ''}',
      ],
      action: connected
          ? _compactContactActions(email)
          : ownerId == null || ownerId == viewerId
              ? null
              : ConnectActionButton(
                  userId: ownerId,
                  userName: fullName.isEmpty ? 'ce profil' : fullName,
                  initialStatus: _link.status,
                  initialRequestId: _link.requestId,
                  fullWidth: true,
                ),
      hint: _link.status == ConnectionStatus.none ? CompactProfileCard.connectHint : null,
      details: !connected && widget.organizerContactEmail == null && widget.organizerContactPhone == null
          ? null
          : [
              if (connected && email.isNotEmpty)
                _compactContactRow(Icons.email_outlined, email, () => _openEmail(email)),
              if (connected && phone.isNotEmpty)
                _compactContactRow(Icons.phone_outlined, phone, () => _openPhone(phone)),
              if (widget.contactId != null)
                TextButton.icon(
                  onPressed: _showHighlightPicker,
                  icon: const Icon(Icons.bookmark_outline_rounded, size: 18),
                  label: Text(_currentHighlightName(), maxLines: 1, overflow: TextOverflow.ellipsis),
                  style: TextButton.styleFrom(foregroundColor: colors.onSurface.withValues(alpha: 0.7)),
                ),
              if (widget.organizerContactEmail != null || widget.organizerContactPhone != null) ...[
                const SizedBox(height: 8),
                _buildOrganizerContactBlock(colors),
              ],
            ],
    );
  }

  Widget _compactContactActions(String email) {
    final colors = Theme.of(context).colorScheme;
    final tokens = KartTokens.of(context);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    const padding = EdgeInsets.symmetric(horizontal: 8);
    final saved = widget.contactId != null;
    Widget label(String text) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, maxLines: 1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ElevatedButton(
            onPressed: () => email.isNotEmpty ? _openEmail(email) : _showContactForm(),
            style: ElevatedButton.styleFrom(
              backgroundColor: tokens.activeBlue,
              foregroundColor: tokens.onActiveBlue,
              elevation: 0,
              padding: padding,
              shape: shape,
            ),
            child: label('Contacter'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton(
            // Mêmes règles que _buildSecondaryActions.
            onPressed: saved ? _saveToPhoneContacts : _showContactForm,
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.onSurface,
              side: BorderSide(color: colors.onSurface.withValues(alpha: 0.2)),
              padding: padding,
              shape: shape,
            ),
            child: label(saved ? 'Enregistrer' : 'Partager'),
          ),
        ),
      ],
    );
  }

  Widget _compactContactRow(IconData icon, String value, VoidCallback onTap) {
    final tokens = KartTokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: tokens.activeBlue),
            const SizedBox(width: 10),
            Flexible(
              child: Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: tokens.textPrimary, fontFeatures: const [FontFeature.liningFigures()])),
            ),
          ],
        ),
      ),
    );
  }

  // Carte d'en-tête — même structure que ProfilePage._buildProfileHeader
  // (avatar, nom, poste/entreprise, bio, stats, actions), sans les
  // affordances d'édition (pas de badge appareil photo, pas de bouton
  // Modifier) puisqu'il ne s'agit jamais de son propre profil ici. Le
  // "Kart score" n'a pas d'équivalent (calculé côté profil à partir de son
  // propre modèle de complétion, non exposé publiquement) : la rangée de
  // stats se limite donc à Expérience/Connexions.
  Widget _buildHeaderCard({
    required ColorScheme colors,
    required String fullName,
    required String jobTitle,
    required String company,
    required String bio,
    required String avatarUrl,
    required List<dynamic> experiences,
    required int connectionsCount,
    required String email,
    required String firstName,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final avatarBackground =
        isDark ? const Color(0xFF1E293B) : const Color(0xFFEFF6FF);
    final experienceYears = _computeExperienceYears(experiences);

    // Plus de carte (fond dégradé + bordure) autour de l'en-tête — même
    // traitement que ProfilePage._buildProfileHeader : avatar/nom/stats/
    // actions respirent directement sur le fond de la page.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [_accentColor, _accentColor.withValues(alpha: 0.7)],
                  ),
                ),
                child: _buildAvatarCircle(
                    avatarUrl: avatarUrl,
                    radius: 32,
                    backgroundColor: avatarBackground,
                    child: AvatarInitials(
                      initials: getInitials(fullName),
                      // Couleur d'accent du PROPRIÉTAIRE de la carte :
                      // on ne la choisit pas, elle peut être sombre.
                      accent: _accentColor,
                      background: avatarBackground,
                      fontSize: 20,
                    )),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName.isEmpty ? 'Utilisateur' : fullName,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                      // 2 lignes plutôt que la troncature à 1 ligne — un nom
                      // long passe à la ligne au lieu d'être coupé par "...".
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (jobTitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        jobTitle,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: _accentColor,
                        ),
                        // 2 lignes plutôt que la troncature à 1 ligne — même
                        // correctif que pour le nom juste au-dessus, un
                        // intitulé de poste un peu long était coupé par "...".
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (company.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        company,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: colors.onSurface.withValues(alpha: 0.6),
                        ),
                        // 2 lignes, comme le nom et le poste au-dessus : un
                        // nom d'entreprise long (« Entreprise Exemple Santé
                        // Conseil (EEX) ») était coupé par "...".
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (bio.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      ExpandableText(
                        bio,
                        maxLines: 3,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.5,
                          color: colors.onSurface.withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          ..._buildStats(colors, experienceYears, connectionsCount),
          if (widget.organizerContactEmail != null ||
              widget.organizerContactPhone != null) ...[
            const SizedBox(height: 18),
            _buildOrganizerContactBlock(colors),
          ],
          const SizedBox(height: 18),
          // Contacter/Partager directement depuis la carte publique n'est
          // proposé que si ce profil est déjà un contact (scanné, ou
          // demande de mise en relation acceptée) — pas depuis une simple
          // consultation via Explorer, où le bon chemin est "Se connecter"
          // (avec l'accord de l'autre).
          if (_isConnected) ...[
            _buildCallToActions(email: email, firstName: firstName),
            const SizedBox(height: 18),
            _buildSecondaryActions(),
          ] else ...[
            _buildConnectSection(fullName),
          ],
        ],
      ),
    );
  }

  /// Compteurs : seulement ceux qui ont une valeur (tous sur sa propre carte).
  List<Widget> _buildStats(ColorScheme colors, int years, int connections) {
    final stats = [
      if (years > 0 || _isOwner)
        _buildProfileStat(colors,
            icon: Icons.work_outline_rounded,
            label: 'Expérience',
            value: years > 0 ? '$years an${years > 1 ? 's' : ''}' : '—'),
      if (connections > 0 || _isOwner)
        _buildProfileStat(colors,
            icon: Icons.people_alt_outlined,
            label: 'Connexions',
            value: connections > 0 ? '$connections' : '—'),
    ];
    if (stats.isEmpty) return const [];
    return [
      const SizedBox(height: 18),
      IntrinsicHeight(
        child: Row(
          children: [
            for (final (i, stat) in stats.indexed) ...[
              if (i > 0)
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  indent: 2,
                  endIndent: 2,
                  color: colors.onSurface.withValues(alpha: 0.08),
                ),
              Expanded(child: stat),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _buildProfileStat(
    ColorScheme colors, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    // Padding horizontal : sans lui, le texte (aligné à gauche) touchait
    // directement la ligne verticale de séparation — même fix que
    // ProfilePage._buildProfileStat.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: _accentColor),
          const SizedBox(height: 8),
          Text(
            label.toUpperCase(),
            style: TextStyle(
              // 8 plutôt que 9.5, letterSpacing resserré : "COMPÉTENCES"
              // tient sur une ligne sans être tronqué — même correctif que
              // ProfilePage._buildProfileStat.
              fontSize: 8,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              color: colors.onSurface.withValues(alpha: 0.45),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
              // Syne dessine sinon des chiffres bas : un « 1 » semble coupé.
              fontFeatures: const [FontFeature.liningFigures()],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  /// Ancienneté depuis le début de la première expérience (start_date la
  /// plus ancienne → aujourd'hui), arrondie à l'année — même calcul que
  /// ProfilePage._computeExperienceYears, appliqué ici aux expériences de
  /// la carte consultée plutôt qu'aux siennes. Pas la somme des durées de
  /// chaque expérience : deux postes qui se chevauchent comptaient sinon
  /// chacun leur durée, doublant artificiellement le total.
  int _computeExperienceYears(List<dynamic> experiences) {
    DateTime? earliestStart;
    for (final exp in experiences) {
      if (exp is! Map) continue;
      final start = DateTime.tryParse(exp['start_date']?.toString() ?? '');
      if (start == null) continue;
      if (earliestStart == null || start.isBefore(earliestStart)) {
        earliestStart = start;
      }
    }
    if (earliestStart == null) return 0;
    final days = DateTime.now().difference(earliestStart).inDays;
    return days <= 0 ? 0 : (days / 365).round();
  }

  /// Bloc "coordonnées organisateur" — n'apparaît que pour un
  /// collaborateur/admin consultant la carte d'un inscrit à SON événement
  /// (cf. organizerContactEmail/Phone). Distinct des champs publics de la
  /// carte (activated_fields, gérés par le propriétaire) : ces coordonnées
  /// viennent de son compte, pas de ce qu'il a choisi de rendre public.
  Widget _buildOrganizerContactBlock(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _accentColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _accentColor.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.badge_outlined, size: 15, color: _accentColor),
              const SizedBox(width: 6),
              Text(
                'Visible en tant qu\'organisateur',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _accentColor,
                ),
              ),
            ],
          ),
          if (widget.organizerContactEmail != null) ...[
            const SizedBox(height: 8),
            _organizerContactLine(
                Icons.mail_outline_rounded, widget.organizerContactEmail!),
          ],
          if (widget.organizerContactPhone != null) ...[
            const SizedBox(height: 6),
            _organizerContactLine(
                Icons.phone_outlined, widget.organizerContactPhone!),
          ],
        ],
      ),
    );
  }

  Widget _organizerContactLine(IconData icon, String value) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 15, color: colors.onSurface.withValues(alpha: 0.5)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCallToActions({
    required String email,
    required String firstName,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton.icon(
          onPressed: () {
            if (email.isNotEmpty) {
              _openEmail(
                  email); // Ouvre directement l'app mail, comme l'icône email
            } else {
              _showContactForm();
            }
          },
          icon: const Icon(Icons.mail_outline, size: 18),
          label: Text(
            'Contacter${firstName.isNotEmpty ? ' $firstName' : ''}',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _accentColor,
            foregroundColor: readableForegroundOn(_accentColor),
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSecondaryActions() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB);
    final foregroundColor = isDark ? Colors.white : const Color(0xFF111827);

    return Row(
      children: [
        Expanded(
          // Personne déjà dans mes contacts : lui renvoyer mes coordonnées
          // ("Partager") n'a plus de sens — on propose plutôt d'enregistrer
          // SA fiche dans le répertoire du téléphone. Sinon, "Partager" reste.
          child: OutlinedButton.icon(
            onPressed: widget.contactId != null
                ? _saveToPhoneContacts
                : _showContactForm,
            icon: Icon(
                widget.contactId != null
                    ? Icons.person_add_alt_1_outlined
                    : Icons.send_outlined,
                size: 18),
            label: Text(
              widget.contactId != null ? 'Enregistrer' : 'Partager',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: foregroundColor,
              side: BorderSide(color: borderColor),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        if (widget.contactId != null) ...[
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _showHighlightPicker,
              icon: const Icon(Icons.bookmark_outline_rounded, size: 18),
              label: Text(
                _currentHighlightName(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFF59E0B),
                side: BorderSide(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// Bouton "Se connecter" — même widget que dans la liste Explorer,
  /// affiché à la place de Contacter/Partager tant que ce profil n'est pas
  /// encore un contact établi (mise en relation avec consentement mutuel).
  Widget _buildConnectSection(String fullName) {
    final targetUserId = card?['user_id'];
    final currentUserId = context.watch<AuthProvider>().user?.id;

    if (targetUserId == null) return const SizedBox.shrink();

    final id = int.tryParse(targetUserId.toString());
    if (id == null || id == currentUserId) return const SizedBox.shrink();

    return Center(
      child: ConnectActionButton(
        userId: id,
        userName: fullName.isNotEmpty ? fullName : 'ce profil',
        initialStatus: _link.status,
        initialRequestId: _link.requestId,
      ),
    );
  }

  /// Nom du highlight actuellement assigné à ce contact, ou "Highlight" (le
  /// bouton fait alors office d'invitation à en choisir un) si aucun.
  String _currentHighlightName() {
    final contactId = widget.contactId;
    if (contactId == null) return 'Highlight';

    // watch() pour que le libellé se mette à jour immédiatement après un
    // changement de highlight (sans watch, le texte resterait figé jusqu'au
    // prochain rebuild déclenché par autre chose).
    final groups = context.watch<ContactsProvider>().groups;
    for (final group in groups) {
      for (final c in group.contacts) {
        if (c.id == contactId && c.highlightId != null) {
          return group.highlight.name;
        }
      }
    }
    return 'Highlight';
  }

  // Contrairement à la version "checklist" de ProfilePage (LinkedIn/
  // Instagram/... rempli ou non, cf. CompletionSections), ce profil n'est
  // pas le sien : le contenu utile ici est une liste de liens cliquables,
  // pas un statut de complétion — seul le chrome de carte (icône + titre)
  // reprend celui de Profil.
  Widget _buildSocialNetworks(
      ColorScheme colors, List<Map<String, dynamic>> socialProfiles) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? Colors.white : const Color(0xFF111827);
    final borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB);

    return _buildSection(
      colors: colors,
      icon: Icons.share_outlined,
      title: 'Réseaux sociaux',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
          // Icône/texte réduits + espacements resserrés : au format
          // d'avant, seuls 2 réseaux tenaient sur la première ligne avant
          // de passer à la ligne — 3 tiennent maintenant confortablement.
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: socialProfiles.map((profile) {
              return OutlinedButton.icon(
                onPressed: () => _openUrl(profile['value'] as String),
                icon: profile['icon'] is IconData
                    ? Icon(
                        profile['icon'] as IconData,
                        color: profile['iconColor'] as Color,
                        size: 14,
                      )
                    : FaIcon(
                        profile['icon'],
                        color: profile['iconColor'] as Color,
                        size: 14,
                      ),
                label: Text(
                  profile['label'] as String,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: titleColor,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: titleColor,
                  side: BorderSide(color: borderColor),
                  padding:
                      const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  /// Ouvre un sélecteur permettant de déplacer ce contact vers un highlight
  /// (ou de l'en retirer). Uniquement disponible quand `widget.contactId`
  /// est renseigné (page ouverte depuis la liste des contacts).
  void _showHighlightPicker() {
    final contactId = widget.contactId;
    if (contactId == null) return;

    HapticFeedback.lightImpact();
    final highlightProvider = context.read<HighlightProvider>();
    final contactsProvider = context.read<ContactsProvider>();
    final colors = Theme.of(context).colorScheme;

    // Highlight actuellement assigné à ce contact (pour cocher l'élément
    // correspondant dans la liste), retrouvé parmi les groupes déjà chargés.
    int? currentHighlightId;
    for (final group in contactsProvider.groups) {
      for (final c in group.contacts) {
        if (c.id == contactId) {
          currentHighlightId = c.highlightId;
          break;
        }
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return GlassSheet(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: colors.onSurface.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(
                    'Déplacer vers un highlight',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (highlightProvider.highlights.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'Aucun highlight créé pour le moment.',
                        style: TextStyle(
                          color: colors.onSurface.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.remove_circle_outline_rounded,
                        color: colors.onSurface.withValues(alpha: 0.5)),
                    title: const Text('Sans highlight'),
                    trailing: currentHighlightId == null
                        ? Icon(Icons.check_rounded, color: colors.primary)
                        : null,
                    onTap: () => _assignHighlight(
                        sheetContext, contactsProvider, contactId, null),
                  ),
                  for (final h in highlightProvider.highlights)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.bookmark_rounded,
                          color: Color(0xFFF59E0B)),
                      title: Text(h.name),
                      trailing: currentHighlightId == h.id
                          ? Icon(Icons.check_rounded, color: colors.primary)
                          : null,
                      onTap: () => _assignHighlight(
                          sheetContext, contactsProvider, contactId, h.id),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _assignHighlight(
    BuildContext sheetContext,
    ContactsProvider contactsProvider,
    int contactId,
    int? highlightId,
  ) async {
    final navigator = Navigator.of(sheetContext);
    try {
      await contactsProvider.moveContactToHighlight(contactId, highlightId);
      if (navigator.mounted) navigator.pop();
    } catch (e) {
      if (!sheetContext.mounted) return;
      FeedbackOverlay.showError(sheetContext,
          title: 'Contact non déplacé',
          subtitle: 'Erreur lors du déplacement du contact');
    }
  }

  // --- Chrome de carte partagé (même style que ProfilePage._buildSection/
  // _buildInfoRow), dupliqué localement plutôt qu'importé : ProfilePage ne
  // les expose pas, et CompletionSections a déjà sa propre copie du même
  // motif — cohérent avec le reste du code base.

  Widget _buildSection({
    required ColorScheme colors,
    required IconData icon,
    required String title,
    Widget? trailing,
    required List<Widget> children,
  }) {
    // Plus de carte (fond + bordure) : même traitement que ProfilePage —
    // le détail d'un profil (Explorer, ou fiche contact) respire plutôt
    // que d'empiler chaque section dans un encart.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _accentColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 16, color: _accentColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
        ),
        ...children,
        const SizedBox(height: 8),
      ],
    );
  }

  Widget? _buildCatalogSection(ColorScheme colors) {
    final rawProducts = card?['catalog_preview'];
    if (rawProducts is! List || rawProducts.isEmpty) return null;
    final products = rawProducts.whereType<Map>().toList();

    return _buildSection(
      colors: colors,
      icon: Icons.storefront_outlined,
      title: 'Catalogue',
      children: [
        SizedBox(
          height: 164,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: products.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final product = products[index];
              final name = product['name']?.toString() ?? '';
              final photoUrl = product['photo_url']?.toString();
              final isAvailable = product['is_available'] != false;

              return SizedBox(
                width: 138,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: photoUrl == null || photoUrl.isEmpty
                              ? ColoredBox(
                                  color: colors.primaryContainer,
                                  child: Center(
                                    child: Icon(
                                      Icons.inventory_2_outlined,
                                      color: colors.primary,
                                      size: 28,
                                    ),
                                  ),
                                )
                              : Image.network(
                                  photoUrl,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => ColoredBox(
                                    color: colors.primaryContainer,
                                    child: Center(
                                      child: Icon(
                                        Icons.inventory_2_outlined,
                                        color: colors.primary,
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.onSurface,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                isAvailable ? 'En stock' : 'Indisponible',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isAvailable
                                      ? colors.primary
                                      : colors.error,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () async {
            final uri =
                Uri.parse('https://kart.business/catalogue/${widget.slug}');
            if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
                mounted) {
              FeedbackOverlay.showError(
                context,
                title: 'Catalogue indisponible',
                subtitle: 'Impossible d’ouvrir le catalogue pour le moment.',
              );
            }
          },
          icon: const Icon(Icons.open_in_new, size: 16),
          label: const Text('Voir le catalogue complet'),
        ),
      ],
    );
  }

  Widget _buildInfoRow(
    ColorScheme colors, {
    required IconData icon,
    required String label,
    required String value,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Icon(icon,
                  size: 20, color: colors.onSurface.withValues(alpha: 0.4)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurface.withValues(alpha: 0.5),
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 15,
                        color: colors.onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(Icons.chevron_right,
                    size: 20, color: colors.onSurface.withValues(alpha: 0.3)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDivider(ColorScheme colors) {
    return Divider(height: 1, color: colors.onSurface.withValues(alpha: 0.06));
  }

  /// "Informations personnelles" en lecture seule — email/téléphone restent
  /// masqués tant que ce profil n'est pas un contact établi (même règle de
  /// confidentialité que le reste de la page) ; `null` si rien à montrer,
  /// pour que l'appelant puisse sauter la section (et son espacement)
  /// entièrement plutôt que d'afficher une carte vide.
  Widget? _buildInfoSection(
    ColorScheme colors, {
    required String email,
    required String phone,
    required String location,
  }) {
    final rows = <Widget>[];
    void addRow(IconData icon, String label, String value,
        {VoidCallback? onTap}) {
      if (rows.isNotEmpty) rows.add(_buildDivider(colors));
      rows.add(_buildInfoRow(colors,
          icon: icon, label: label, value: value, onTap: onTap));
    }

    if (location.isNotEmpty) {
      addRow(Icons.location_on_outlined, 'Localisation', location);
    }
    if (email.isNotEmpty && _isConnected) {
      addRow(Icons.email_outlined, 'Adresse email', email,
          onTap: () => _openEmail(email));
    }
    if (phone.isNotEmpty && _isConnected) {
      addRow(Icons.phone_outlined, 'Téléphone', phone,
          onTap: () => _openPhone(phone));
    }

    if (rows.isEmpty) return null;
    return _buildSection(
      colors: colors,
      icon: Icons.person_outline,
      title: _isOwner ? 'Mes coordonnées' : 'Coordonnées',
      children: rows,
    );
  }

  // Même widget [SkillChip] que "Compétences" dans le profil (cf.
  // CompletionSections), affiché en lecture seule (sans onDelete).
  Widget _buildSkillsSection(ColorScheme colors, List<String> skills) {
    return _buildSection(
      colors: colors,
      icon: Icons.psychology_outlined,
      title: 'Compétences',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
          child: skills.isEmpty
              ? Text(
                  'Ajoutez vos compétences depuis l’onglet Profil.',
                  style: TextStyle(
                      fontSize: 14,
                      color: colors.onSurface.withValues(alpha: 0.4)),
                )
              : _buildChipsWithToggle(
                  colors,
                  items: skills,
                  color: const Color(0xFF10B981),
                  expanded: _skillsExpanded,
                  onToggle: () =>
                      setState(() => _skillsExpanded = !_skillsExpanded),
                ),
        ),
      ],
    );
  }

  // Même widget [SkillChip] que "Centre d'intérêt" dans le profil, lecture
  // seule — cf. _buildSkillsSection.
  Widget _buildInterestsSection(ColorScheme colors, List<String> interests) {
    return _buildSection(
      colors: colors,
      icon: Icons.interests_outlined,
      title: "Centres d'intérêt",
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
          child: interests.isEmpty
              ? Text(
                  "Ajoutez vos centres d'intérêt depuis l’onglet Profil.",
                  style: TextStyle(
                      fontSize: 14,
                      color: colors.onSurface.withValues(alpha: 0.4)),
                )
              : _buildChipsWithToggle(
                  colors,
                  items: interests,
                  color: _interestsAccentColor,
                  expanded: _interestsExpanded,
                  onToggle: () =>
                      setState(() => _interestsExpanded = !_interestsExpanded),
                ),
        ),
      ],
    );
  }

  /// Puces (compétences/centres d'intérêt) limitées à _chipsPreviewCount
  /// avec un "Voir plus/Voir moins" au-delà — sans ça, un profil bien
  /// rempli étalait des dizaines de puces d'un coup.
  Widget _buildChipsWithToggle(
    ColorScheme colors, {
    required List<String> items,
    required Color color,
    required bool expanded,
    required VoidCallback onToggle,
  }) {
    final overflowing = items.length > _chipsPreviewCount;
    final visible =
        expanded || !overflowing ? items : items.take(_chipsPreviewCount);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ...visible.map((i) => SkillChip(label: i, color: color)),
        if (overflowing)
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(999),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    expanded ? 'Voir moins' : 'Voir plus',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(Icons.keyboard_arrow_down_rounded,
                        size: 18, color: color),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// "Expériences" — même présentation que la section Profil
  /// (CompletionSections._buildExperiencesSection) : aperçu des 2 plus
  /// récentes en frise, plus "Voir tout" qui ouvre la liste complète en
  /// lecture seule (pas de formulaire d'édition ici, ce n'est pas son
  /// propre profil).
  Widget _buildExperiencesSection(
      ColorScheme colors, List<dynamic> experiences) {
    final sorted = [...experiences]..sort((a, b) {
        final ma = a as Map? ?? {};
        final mb = b as Map? ?? {};
        final startA = DateTime.tryParse(ma['start_date']?.toString() ?? '');
        final startB = DateTime.tryParse(mb['start_date']?.toString() ?? '');
        if (startA == null || startB == null) return 0;
        return startB.compareTo(startA);
      });
    final preview = sorted.take(2).toList();

    return _buildSection(
      colors: colors,
      icon: Icons.work_outline_rounded,
      title: 'Expériences',
      trailing: sorted.isEmpty
          ? null
          : GestureDetector(
              onTap: () => _showAllExperiences(colors, sorted),
              child: Text(
                'Voir tout',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: _accentColor),
              ),
            ),
      children: [
        if (sorted.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
            child: Text(
              'Ajoutez votre première expérience depuis l’onglet Profil.',
              style: TextStyle(
                  fontSize: 14, color: colors.onSurface.withValues(alpha: 0.4)),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
            child: Column(
              children: preview.asMap().entries.map((entry) {
                final i = entry.key;
                final item = entry.value as Map? ?? {};
                return _PublicTimelineItem(
                  title: item['title']?.toString() ?? '',
                  company: item['company']?.toString() ?? '',
                  period: _formatExperiencePeriod(
                      item['start_date']?.toString(),
                      item['end_date']?.toString()),
                  description: item['description']?.toString() ?? '',
                  isLast: i == preview.length - 1,
                  accentColor: _accentColor,
                  colors: colors,
                );
              }).toList(),
            ),
          ),
      ],
    );
  }

  /// Bottom sheet listant toutes les expériences en lecture seule — même
  /// présentation (poignée, titre, fond `colorScheme.surface`, coins
  /// arrondis, `DraggableScrollableSheet`) que
  /// CompletionSections._showAllExperiences côté profil.
  void _showAllExperiences(ColorScheme colors, List<dynamic> sorted) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: colors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                'Expériences',
                style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: colors.onSurface),
              ),
              const SizedBox(height: 20),
              ...sorted.asMap().entries.map((entry) {
                final i = entry.key;
                final item = entry.value as Map? ?? {};
                return _PublicTimelineItem(
                  title: item['title']?.toString() ?? '',
                  company: item['company']?.toString() ?? '',
                  period: _formatExperiencePeriod(
                      item['start_date']?.toString(),
                      item['end_date']?.toString()),
                  description: item['description']?.toString() ?? '',
                  isLast: i == sorted.length - 1,
                  accentColor: _accentColor,
                  colors: colors,
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  /// "2023 – Aujourd'hui" / "2021 – 2023" — même format que
  /// CompletionSections._formatExperiencePeriod côté profil.
  String _formatExperiencePeriod(String? start, String? end) {
    final startYear = _experienceYear(start);
    final endYear =
        (end != null && end.isNotEmpty) ? _experienceYear(end) : null;
    return '$startYear – ${endYear ?? "Aujourd'hui"}';
  }

  String _experienceYear(String? date) {
    if (date == null || date.isEmpty) return '';
    final parsed = DateTime.tryParse(date);
    return parsed != null ? parsed.year.toString() : date;
  }

  /// "Formation" — même présentation que la section Profil
  /// (CompletionSections._buildEducationsSection) : aperçu des 3 plus
  /// récentes, puis "Voir tout" (lecture seule) au-delà — même principe que
  /// "Expériences" ci-dessus.
  Widget _buildEducationsSection(ColorScheme colors, List<dynamic> educations) {
    final sorted = [...educations]..sort((a, b) {
        final ma = a as Map? ?? {};
        final mb = b as Map? ?? {};
        final ya = int.tryParse(ma['start_year']?.toString() ?? '') ?? 0;
        final yb = int.tryParse(mb['start_year']?.toString() ?? '') ?? 0;
        return yb.compareTo(ya);
      });
    final preview = sorted.take(3).toList();

    return _buildSection(
      colors: colors,
      icon: Icons.school_outlined,
      title: 'Formation',
      trailing: sorted.length <= 3
          ? null
          : GestureDetector(
              onTap: () => _showAllEducations(colors, sorted),
              child: Text(
                'Voir tout',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: _accentColor),
              ),
            ),
      children: [
        if (sorted.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
            child: Text(
              'Ajoutez votre formation depuis l’onglet Profil.',
              style: TextStyle(
                  fontSize: 14, color: colors.onSurface.withValues(alpha: 0.4)),
            ),
          )
        else
          ...preview.asMap().entries.map((entry) =>
              _buildEducationRow(colors, entry.value, entry.key > 0)),
      ],
    );
  }

  /// Une ligne "Formation" — extrait pour être réutilisé à la fois dans
  /// l'aperçu et dans le "Voir tout" (_showAllEducations).
  Widget _buildEducationRow(
      ColorScheme colors, dynamic entry, bool showDivider) {
    final item = entry as Map? ?? {};
    final degree = item['degree']?.toString() ?? '';
    final school = item['school']?.toString() ?? '';
    final field = item['field']?.toString() ?? '';
    final startYear = item['start_year']?.toString() ?? '';
    final endYear = item['end_year']?.toString() ?? '';

    return Column(
      children: [
        if (showDivider) _buildDivider(colors),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.school_outlined,
                    size: 18, color: Color(0xFF8B5CF6)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      degree,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      school,
                      style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF8B5CF6),
                          fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (field.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF8B5CF6)
                                  .withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              field,
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF8B5CF6),
                                  fontWeight: FontWeight.w500),
                            ),
                          ),
                        if (field.isNotEmpty) const SizedBox(width: 8),
                        Text(
                          '$startYear - $endYear',
                          style: TextStyle(
                              fontSize: 11,
                              color: colors.onSurface.withValues(alpha: 0.45)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Bottom sheet listant toutes les formations en lecture seule — même
  /// présentation que _showAllExperiences.
  void _showAllEducations(ColorScheme colors, List<dynamic> sorted) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: colors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                'Formation',
                style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: colors.onSurface),
              ),
              const SizedBox(height: 20),
              ...sorted.asMap().entries.map((entry) =>
                  _buildEducationRow(colors, entry.value, entry.key > 0)),
            ],
          ),
        ),
      ),
    );
  }

  // 'skills' est un champ à plat renvoyé directement par le backend
  // (User::skills), pas un champ social passé par _getFieldValue (qui ne
  // lit que 'fields' — LinkedIn/téléphone/etc.) : lire par erreur via
  // _getFieldValue('skills') renvoyait toujours une liste vide, même pour
  // un profil avec de vraies compétences.
  List<String> _skillsList() {
    final raw = card?['skills'];
    if (raw is! List) return [];
    return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
  }

  List<Map<String, dynamic>> _socialProfiles() {
    final profiles = <Map<String, dynamic>>[];

    if (_getFieldValue('linkedin').isNotEmpty) {
      profiles.add({
        'label': 'LinkedIn',
        'icon': FontAwesomeIcons.linkedin,
        'value': _getFieldValue('linkedin'),
        'bgColor': const Color(0xFFE8F0FE),
        'iconColor': const Color(0xFF0A66C2),
      });
    }
    if (_getFieldValue('x').isNotEmpty) {
      profiles.add({
        'label': 'X',
        'icon': FontAwesomeIcons.xTwitter,
        'value': _getFieldValue('x'),
        'bgColor': const Color(0xFFF3F4F6),
        'iconColor': const Color(0xFF000000),
      });
    }
    if (_getFieldValue('instagram').isNotEmpty) {
      profiles.add({
        'label': 'Instagram',
        'icon': FontAwesomeIcons.instagram,
        'value': _getFieldValue('instagram'),
        'bgColor': const Color(0xFFFCE7F3),
        'iconColor': const Color(0xFFE4405F),
      });
    }
    if (_getFieldValue('tiktok').isNotEmpty) {
      profiles.add({
        'label': 'TikTok',
        'icon': FontAwesomeIcons.tiktok,
        'value': _getFieldValue('tiktok'),
        'bgColor': const Color(0xFFFFE4EA),
        // Rose TikTok : le logo noir disparaît sur le thème sombre.
        'iconColor': const Color(0xFFFE2C55),
      });
    }
    if (_getFieldValue('facebook').isNotEmpty) {
      profiles.add({
        'label': 'Facebook',
        'icon': FontAwesomeIcons.facebook,
        'value': _getFieldValue('facebook'),
        'bgColor': const Color(0xFFEAF2FF),
        'iconColor': const Color(0xFF1877F2),
      });
    }
    if (_getFieldValue('github').isNotEmpty) {
      profiles.add({
        'label': 'GitHub',
        'icon': FontAwesomeIcons.github,
        'value': _getFieldValue('github'),
        'bgColor': const Color(0xFFF3F4F6),
        'iconColor': const Color(0xFF111827),
      });
    }
    if (_getFieldValue('website').isNotEmpty) {
      profiles.add({
        'label': 'Website',
        'icon': FontAwesomeIcons.globe,
        'value': _getFieldValue('website'),
        'bgColor': const Color(0xFFEFF6FF),
        'iconColor': _accentColor,
      });
    }

    final phone = _getFieldValue('phone');
    final ownerName = card?['fullname']?.toString() ?? '';

    // Même principe que l'email/téléphone affichés dans l'en-tête : pas de
    // WhatsApp (dérivé du numéro) tant que ce profil n'est pas un contact
    // établi.
    if (phone.isNotEmpty && _isConnected) {
      final formattedPhone = phone.replaceAll(RegExp(r'\D'), '');

      profiles.add({
        'label': 'WhatsApp',
        'icon': FontAwesomeIcons.whatsapp,
        'value': 'https://wa.me/$formattedPhone?text=Bonjour%20$ownerName',
        'bgColor': const Color(0xFFE7FCEB),
        'iconColor': const Color(0xFF25D366),
      });
    }

    return profiles;
  }

  List<dynamic> _getExperiences() {
    final experiences = card?['experiences'];
    if (experiences is List) return experiences;
    return [];
  }

  List<dynamic> _getEducations() {
    final educations = card?['educations'];
    if (educations is List) return educations;
    return [];
  }

  List<String> _getInterests() {
    final interests = card?['interests'];
    if (interests is List) return interests.map((e) => e.toString()).toList();
    return [];
  }
}

/// Une ligne de la frise "Expériences", en lecture seule — même visuel que
/// CompletionSections._ExperienceTimelineItem côté profil (pastille + ligne
/// verticale, titre/entreprise/période/description), sans le chevron/tap
/// puisqu'il n'y a rien à éditer sur un profil consulté.
class _PublicTimelineItem extends StatelessWidget {
  final String title;
  final String company;
  final String period;
  final String description;
  final bool isLast;
  final Color accentColor;
  final ColorScheme colors;

  const _PublicTimelineItem({
    required this.title,
    required this.company,
    required this.period,
    required this.description,
    required this.isLast,
    required this.accentColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    // Stack plutôt que IntrinsicHeight pour étirer la ligne verticale sur
    // la hauteur du contenu : IntrinsicHeight calcule la hauteur intrinsèque
    // de TOUS ses descendants, et ExpandableText (description) en contient
    // un qui la refuse explicitement ("LayoutBuilder does not support
    // returning intrinsic dimensions") — ça plantait dès qu'une expérience
    // avait une description (mêmes coordonnées de positionnement que
    // l'ancien Column dot+ligne : pastille 10px centrée dans 10px de large,
    // donc ligne (2px) centrée à gauche:4 ; ligne démarrant à
    // 5 (marge du haut) + 10 (pastille) + 2 (marge) = 17).
    return Stack(
      children: [
        if (!isLast)
          Positioned(
            left: 4,
            top: 17,
            bottom: 2,
            child: Container(
              width: 2,
              color: accentColor.withValues(alpha: 0.2),
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(top: 5),
              decoration:
                  BoxDecoration(shape: BoxShape.circle, color: accentColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: isLast ? 4 : 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: colors.onSurface),
                    ),
                    if (company.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        company,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: accentColor),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Text(
                      period,
                      style: TextStyle(
                          fontSize: 11.5,
                          color: colors.onSurface.withValues(alpha: 0.45)),
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      ExpandableText(
                        description,
                        maxLines: 3,
                        accentColor: accentColor,
                        style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: colors.onSurface.withValues(alpha: 0.6)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
