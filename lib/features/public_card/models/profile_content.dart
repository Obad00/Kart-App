import '../../../shared/utils/filled_text.dart';
import '../../../shared/widgets/social_row.dart';

/// Rubriques d'une carte publique, sans les valeurs vides.
class ProfileContent {
  /// Jusqu'à ce nombre de rubriques, le profil a la grande photo ; au-delà,
  /// la page complète.
  static const maxSectionsWithLargePhoto = 3;

  final String bio;

  /// WhatsApp n'y est pas : il vient du téléphone, pas d'un réseau.
  final List<SocialLink> networks;
  final List<Map<dynamic, dynamic>> experiences;
  final List<Map<dynamic, dynamic>> educations;
  final List<String> skills;
  final List<String> interests;
  final List<Map<dynamic, dynamic>> products;

  ProfileContent.fromCard(Map<String, dynamic>? card)
      : bio = filledText(card?['bio']?.toString()) ?? '',
        networks = _networks(card?['fields']),
        experiences = _rows(card?['experiences'], const ['title', 'company']),
        educations = _rows(card?['educations'], const ['degree', 'school']),
        skills = _texts(card?['skills']),
        interests = _texts(card?['interests']),
        products = card?['catalog_preview'] is List ? (card!['catalog_preview'] as List).whereType<Map>().toList() : const [];

  int get sectionCount => [
        bio.isNotEmpty,
        networks.isNotEmpty,
        experiences.isNotEmpty,
        educations.isNotEmpty,
        skills.isNotEmpty,
        interests.isNotEmpty,
        products.isNotEmpty,
      ].where((filled) => filled).length;

  /// La règle unique qui choisit entre les deux designs de profil.
  bool get usesLargePhoto => sectionCount <= maxSectionsWithLargePhoto;

  static List<SocialLink> _networks(dynamic fields) =>
      fields is Map ? socialLinks(fields).where((link) => link.network != SocialNetwork.whatsapp).toList() : const [];

  static List<String> _texts(dynamic raw) =>
      raw is List ? raw.map((item) => filledText(item?.toString())).whereType<String>().toList() : const [];

  static List<Map<dynamic, dynamic>> _rows(dynamic raw, List<String> keys) => raw is List
      ? raw.whereType<Map>().where((row) => keys.any((key) => filledText(row[key]?.toString()) != null)).toList()
      : const [];
}
