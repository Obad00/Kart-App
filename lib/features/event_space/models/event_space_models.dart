import '../../explore/models/explore_user.dart';
import '../utils/event_space_logic.dart';

String? _str(dynamic value) {
  final s = value?.toString();
  return (s == null || s.isEmpty) ? null : s;
}

List<Map<String, dynamic>> _list(dynamic value) =>
    (value as List? ?? const []).whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();

/// En-tête d'un événement de l'espace (Explorer, mes événements, espace).
class SpaceEvent {
  final int id;
  final String name;
  final String? editionLabel;
  final String? imageUrl;
  final String startsAt;
  final DateTime? startsAtDate;
  final DateTime? endsAt;
  final String? city;
  final String? location;
  final String? description;
  final String? websiteUrl;
  final String? organizerName;
  final String? organizerLogoUrl;
  final bool joined;
  final bool ended;
  final bool isPublished;
  // Événement de l'entreprise du compte (« Votre événement »).
  final bool isOwn;
  // ongoing | upcoming | ended (Explorer) ; null pour les anciennes réponses.
  final String? status;
  // Inscriptions terminées (« Complet ») ; jamais de nombre de places.
  final bool registrationFull;

  const SpaceEvent({
    required this.id,
    required this.name,
    required this.startsAt,
    this.editionLabel,
    this.imageUrl,
    this.startsAtDate,
    this.endsAt,
    this.city,
    this.location,
    this.description,
    this.websiteUrl,
    this.organizerName,
    this.organizerLogoUrl,
    this.joined = false,
    this.ended = false,
    this.isPublished = true,
    this.isOwn = false,
    this.status,
    this.registrationFull = false,
  });

  /// « Lieu, Ville », sans répéter la ville si le lieu la contient déjà.
  String get fullPlace {
    if (location != null && city != null && location!.toLowerCase().contains(city!.toLowerCase())) return location!;
    return [location, city].whereType<String>().join(', ');
  }

  factory SpaceEvent.fromJson(Map<String, dynamic> json) {
    final organizer = (json['organizer'] as Map?)?.cast<String, dynamic>() ?? const {};
    final starts = json['starts_at']?.toString() ?? '';
    return SpaceEvent(
      id: (json['id'] as num).toInt(),
      name: json['name']?.toString() ?? 'Événement',
      // « 3ᵉ » : ce signe manque dans Archivo.
      editionLabel: _str(json['edition_label'])?.replaceAll('ᵉ', 'e'),
      imageUrl: _str(json['image_url']),
      startsAt: starts,
      startsAtDate: DateTime.tryParse(starts),
      endsAt: DateTime.tryParse(json['ends_at']?.toString() ?? ''),
      city: _str(json['city']),
      location: _str(json['location']),
      description: _str(json['description']),
      websiteUrl: _str(json['website_url']),
      organizerName: _str(organizer['name']),
      organizerLogoUrl: _str(organizer['logo_url']),
      joined: json['joined'] == true,
      ended: json['ended'] == true,
      isPublished: json['is_published'] != false,
      isOwn: json['is_own'] == true,
      status: _str(json['status']),
      registrationFull: json['registration_full'] == true,
    );
  }

  String? get place => city ?? location;
}

class SpaceFile {
  final int id;
  final String title;
  final String kind; // pdf | image
  final String url;
  final int sizeBytes;

  const SpaceFile({required this.id, required this.title, required this.kind, required this.url, this.sizeBytes = 0});

  factory SpaceFile.fromJson(Map<String, dynamic> json) => SpaceFile(
        id: (json['id'] as num).toInt(),
        title: json['title']?.toString() ?? 'Programme',
        kind: json['kind']?.toString() ?? 'pdf',
        url: json['url']?.toString() ?? '',
        sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? 0,
      );

  bool get isPdf => kind == 'pdf';
}

class SessionSpeaker {
  final int id;
  final String name;
  final String? roleLabel;

  const SessionSpeaker({required this.id, required this.name, this.roleLabel});
}

class SpaceSession {
  final int id;
  final String typeLabel;
  final String title;
  final String? description;
  final String startsAt;
  final String? endsAt;
  final String? room;
  final List<SessionSpeaker> speakers;

  const SpaceSession({
    required this.id,
    required this.typeLabel,
    required this.title,
    required this.startsAt,
    this.description,
    this.endsAt,
    this.room,
    this.speakers = const [],
  });

  factory SpaceSession.fromJson(Map<String, dynamic> json) => SpaceSession(
        id: (json['id'] as num).toInt(),
        typeLabel: json['type_label']?.toString() ?? 'Session',
        title: json['title']?.toString() ?? '',
        description: _str(json['description']),
        startsAt: json['starts_at']?.toString() ?? '',
        endsAt: _str(json['ends_at']),
        room: _str(json['room']),
        speakers: _list(json['speakers'])
            .map((s) => SessionSpeaker(id: (s['id'] as num).toInt(), name: s['name']?.toString() ?? '', roleLabel: _str(s['role_label'])))
            .toList(),
      );
}

class SpaceSpeaker {
  final int id;
  final String name;
  final String? jobTitle;
  final String? organization;
  final String? bio;
  final String? photoUrl;

  const SpaceSpeaker({required this.id, required this.name, this.jobTitle, this.organization, this.bio, this.photoUrl});

  factory SpaceSpeaker.fromJson(Map<String, dynamic> json) => SpaceSpeaker(
        id: (json['id'] as num).toInt(),
        name: json['name']?.toString() ?? '',
        jobTitle: _str(json['job_title']),
        organization: _str(json['organization']),
        bio: _str(json['bio']),
        photoUrl: _str(json['photo_url']),
      );

  String get subtitle => [jobTitle, organization].whereType<String>().join(' · ');
}

class SpacePartner {
  final int id;
  final String name;
  final String? websiteUrl;
  final String? tier;
  final String? logoUrl;

  const SpacePartner({required this.id, required this.name, this.websiteUrl, this.tier, this.logoUrl});

  factory SpacePartner.fromJson(Map<String, dynamic> json) => SpacePartner(
        id: (json['id'] as num).toInt(),
        name: json['name']?.toString() ?? '',
        websiteUrl: _str(json['website_url']),
        tier: _str(json['tier']),
        logoUrl: _str(json['logo_url']),
      );
}

class SpacePractical {
  final String? websiteUrl;
  final String? address;
  final String? access;
  final String? info;
  final String? contactName;
  final String? contactEmail;
  final String? contactPhone;

  const SpacePractical({this.websiteUrl, this.address, this.access, this.info, this.contactName, this.contactEmail, this.contactPhone});

  factory SpacePractical.fromJson(Map<String, dynamic>? json) {
    final contact = (json?['contact'] as Map?)?.cast<String, dynamic>() ?? const {};
    return SpacePractical(
      websiteUrl: _str(json?['website_url']),
      address: _str(json?['address']),
      access: _str(json?['access']),
      info: _str(json?['info']),
      contactName: _str(contact['name']),
      contactEmail: _str(contact['email']),
      contactPhone: _str(contact['phone']),
    );
  }

  /// Sans l'adresse et le site déjà affichés en haut de la page.
  SpacePractical withoutRepeats(SpaceEvent event) => SpacePractical(
        websiteUrl: sameWebsite(websiteUrl, event.websiteUrl) ? null : websiteUrl,
        address: sameAddress(address, event.fullPlace) ? null : address,
        access: access,
        info: info,
        contactName: contactName,
        contactEmail: contactEmail,
        contactPhone: contactPhone,
      );

  bool get hasContact => contactName != null || contactEmail != null || contactPhone != null;
  bool get isEmpty => address == null && access == null && info == null && !hasContact && websiteUrl == null;
}

class SpaceContent {
  final List<SpaceFile> files;
  final List<SpaceSession> sessions;
  final List<SpaceSpeaker> speakers;
  final List<SpacePartner> partners;
  final SpacePractical practical;

  /// Sans l'adresse ni le site déjà en haut de la page.
  SpaceContent withoutRepeats(SpaceEvent event) => SpaceContent(
      files: files, sessions: sessions, speakers: speakers, partners: partners, practical: practical.withoutRepeats(event));

  const SpaceContent({
    this.files = const [],
    this.sessions = const [],
    this.speakers = const [],
    this.partners = const [],
    this.practical = const SpacePractical(),
  });

  factory SpaceContent.fromJson(Map<String, dynamic>? json) => SpaceContent(
        files: _list(json?['files']).map(SpaceFile.fromJson).toList(),
        sessions: _list(json?['sessions']).map(SpaceSession.fromJson).toList(),
        speakers: _list(json?['speakers']).map(SpaceSpeaker.fromJson).toList(),
        partners: _list(json?['partners']).map(SpacePartner.fromJson).toList(),
        practical: SpacePractical.fromJson((json?['practical'] as Map?)?.cast<String, dynamic>()),
      );

  bool get hasInfos => speakers.isNotEmpty || partners.isNotEmpty || !practical.isEmpty;

  bool get hasProgram => files.isNotEmpty || sessions.isNotEmpty;
}

class SpaceParticipation {
  final bool networkingOptIn;
  final bool showVisibilityReminder;
  final String? entrySource;

  const SpaceParticipation({this.networkingOptIn = false, this.showVisibilityReminder = false, this.entrySource});
}

/// Réponse de GET /event-space/{id} : verrouillé (aperçu seul) ou ouvert.
class EventSpaceDetail {
  final bool locked;
  final SpaceEvent event;
  final bool ended;
  final String? registrationUrl;
  final bool registrationIsExternal;
  final bool isTeam;
  final bool isPublished;
  final bool networkingEnabled;
  final SpaceParticipation? participation;
  final bool participantsListOpen;
  final SpaceContent content;

  const EventSpaceDetail({
    required this.locked,
    required this.event,
    this.ended = false,
    this.registrationUrl,
    this.registrationIsExternal = false,
    this.isTeam = false,
    this.isPublished = true,
    this.networkingEnabled = false,
    this.participation,
    this.participantsListOpen = false,
    this.content = const SpaceContent(),
  });

  /// Lieu, dans son écriture la plus complète.
  String get place {
    final here = event.fullPlace, address = content.practical.address;
    return address != null && sameAddress(address, here) ? fullerAddress(here, address) : here;
  }

  factory EventSpaceDetail.fromJson(Map<String, dynamic> json) {
    final participation = (json['participation'] as Map?)?.cast<String, dynamic>();
    return EventSpaceDetail(
      locked: json['locked'] == true,
      event: SpaceEvent.fromJson((json['event'] as Map).cast<String, dynamic>()),
      ended: json['ended'] == true,
      registrationUrl: _str(json['registration_url']),
      registrationIsExternal: json['registration_is_external'] == true,
      isTeam: json['is_team'] == true,
      isPublished: json['is_published'] != false,
      networkingEnabled: json['networking_enabled'] == true,
      participation: participation == null
          ? null
          : SpaceParticipation(
              networkingOptIn: participation['networking_opt_in'] == true,
              showVisibilityReminder: participation['show_visibility_reminder'] == true,
              entrySource: _str(participation['entry_source']),
            ),
      participantsListOpen: json['participants_access'] == 'list',
      content: SpaceContent.fromJson((json['content'] as Map?)?.cast<String, dynamic>()),
    );
  }
}

/// Participant vu dans l'espace (filtré côté serveur).
class SpacePerson {
  final int id;
  final String name;
  final String? avatar;
  final String? jobTitle;
  final String? company;
  final String? category;
  final String? cardSlug;
  final bool cardIsPublic;
  final Map<String, String> fields;
  final ConnectionStatus connectionStatus;
  final int? connectionRequestId;
  // Équipe de l'organisateur seulement.
  final bool? networkingVisible;
  final String? entrySourceLabel;

  const SpacePerson({
    required this.id,
    required this.name,
    this.avatar,
    this.jobTitle,
    this.company,
    this.category,
    this.cardSlug,
    this.cardIsPublic = false,
    this.fields = const {},
    this.connectionStatus = ConnectionStatus.none,
    this.connectionRequestId,
    this.networkingVisible,
    this.entrySourceLabel,
  });

  static const cardFields = ['phone', 'email', 'linkedin', 'x', 'instagram', 'tiktok', 'facebook', 'youtube', 'github', 'website'];

  factory SpacePerson.fromJson(Map<String, dynamic> json) {
    final fields = <String, String>{};
    for (final key in cardFields) {
      final value = _str(json[key]);
      if (value != null) fields[key] = value;
    }
    return SpacePerson(
      id: (json['id'] as num).toInt(),
      name: json['name']?.toString() ?? 'Participant',
      avatar: _str(json['avatar']),
      jobTitle: _str(json['job_title']),
      company: _str(json['company']),
      category: _str(json['category']),
      cardSlug: _str(json['card_slug']),
      cardIsPublic: json['card_is_public'] == true,
      fields: fields,
      connectionStatus: connectionStatusFromApi(json['connection_status']),
      connectionRequestId: (json['connection_request_id'] as num?)?.toInt(),
      networkingVisible: json['networking_visible'] as bool?,
      entrySourceLabel: _str(json['entry_source_label']),
    );
  }

  String get subtitle => [jobTitle, company].whereType<String>().join(' · ');

  bool get hasPublicCard => cardIsPublic && cardSlug != null;
}

class ParticipantsPage {
  final List<SpacePerson> people;
  final bool optInRequired;
  final String? message;
  final bool teamView;
  final int currentPage;
  final int lastPage;

  /// Personnes de la liste demandée ; null si le serveur ne le dit pas.
  final int? total;
  final List<String> categories;

  const ParticipantsPage({
    this.people = const [],
    this.optInRequired = false,
    this.message,
    this.teamView = false,
    this.currentPage = 1,
    this.lastPage = 1,
    this.total,
    this.categories = const [],
  });
}
