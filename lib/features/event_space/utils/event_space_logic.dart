/// Règles pures de l'espace événement (sans Flutter), testées dans
/// test/features/event_space/event_space_logic_test.dart.
library;

const kartDownloadUrl = 'https://kart.business/telecharger';

/// Garde les chiffres d'une saisie ou d'un collage (« 004 217 », « 004-217 »),
/// au plus 6 : les zéros de tête sont conservés.
String sanitizeEventCode(String input) {
  final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  return digits.length > 6 ? digits.substring(0, 6) : digits;
}

bool isCompleteEventCode(String code) => RegExp(r'^\d{6}$').hasMatch(code);

/// Jour d'une session (date de début telle qu'enregistrée par l'organisateur).
String sessionDay(String startsAt) {
  final match = RegExp(r'^(\d{4}-\d{2}-\d{2})').firstMatch(startsAt);
  return match?.group(1) ?? startsAt;
}

/// « 09:30 » depuis une date ISO, sans conversion de fuseau : l'heure
/// affichée est celle saisie par l'organisateur.
String sessionTime(String? iso) {
  if (iso == null) return '';
  final match = RegExp(r'[T ](\d{2}):(\d{2})').firstMatch(iso);
  return match == null ? '' : '${match.group(1)}:${match.group(2)}';
}

/// Sessions groupées par jour, dans l'ordre (passage de minuit compris :
/// une session qui commence à 23 h reste sur son jour de début).
List<MapEntry<String, List<T>>> groupByDay<T>(
  List<T> items,
  String Function(T) startsAt,
) {
  final sorted = [...items]..sort((a, b) => startsAt(a).compareTo(startsAt(b)));
  final groups = <String, List<T>>{};
  for (final item in sorted) {
    groups.putIfAbsent(sessionDay(startsAt(item)), () => []).add(item);
  }
  return groups.entries.toList();
}

/// Libellé d'un jour : « samedi 20 décembre ».
String dayLabel(String day) {
  const weekdays = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
  const months = [
    'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
    'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
  ];
  final date = DateTime.tryParse(day);
  if (date == null) return day;
  return '${weekdays[date.weekday - 1]} ${date.day} ${months[date.month - 1]}';
}

/// Dates d'un événement : « 20 déc. 2026 » ou « 20 – 22 déc. 2026 ».
String eventDatesLabel(DateTime? start, DateTime? end) {
  const months = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
  if (start == null) return '';
  final s = start.toLocal();
  final e = end?.toLocal();
  String full(DateTime d) => '${d.day} ${months[d.month - 1]} ${d.year}';
  if (e == null || (e.year == s.year && e.month == s.month && e.day == s.day)) return full(s);
  if (e.year == s.year && e.month == s.month) return '${s.day} – ${full(e)}';
  return '${full(s)} – ${full(e)}';
}

/// Message à partager par l'organisateur (même texte que le CRM).
String buildShareMessage({
  required String eventName,
  required String code,
  String? registrationUrl,
  String downloadUrl = kartDownloadUrl,
}) {
  final name = eventName.isEmpty ? 'notre événement' : eventName;
  final lines = [
    'Bonjour,',
    '',
    "Merci pour votre inscription à $name. Retrouvez le programme, les intervenants et les autres participants dans l'application KART :",
    '',
    '1. Téléchargez KART : $downloadUrl',
    '2. Créez votre compte (ou connectez-vous).',
    "3. Ouvrez l'onglet Explorer, section « Événements à suivre ».",
    '4. Choisissez « $name ».',
    "5. Saisissez le code de l'événement : ${code.isEmpty ? '______' : code}",
    '6. Activez votre visibilité pour échanger avec les autres participants.',
  ];
  if (registrationUrl != null && registrationUrl.isNotEmpty) {
    lines..add('')..add('Pas encore inscrit·e ? $registrationUrl');
  }
  lines..add('')..add('À très bientôt !');
  return lines.join('\n');
}

/// « Événements » d'Explorer : événements publiés, plus ceux que la personne
/// a rejoints et qui ne sont pas terminés (même dépubliés), sans doublon. En
/// cours et à venir du plus proche au plus lointain, terminés en dernier.
List<T> mergeEventsToFollow<T>({
  required List<T> explore,
  required List<T> mine,
  required int Function(T) id,
  required bool Function(T) ended,
  required String Function(T) startsAt,
}) {
  final seen = <int>{};
  final merged = <T>[];
  for (final event in [...explore, ...mine.where((e) => !ended(e))]) {
    if (seen.add(id(event))) merged.add(event);
  }
  // En cours et à venir du plus proche au plus lointain, puis les terminés
  // en dernier, du plus récent au plus ancien.
  final open = merged.where((e) => !ended(e)).toList()..sort((a, b) => startsAt(a).compareTo(startsAt(b)));
  final past = merged.where(ended).toList()..sort((a, b) => startsAt(b).compareTo(startsAt(a)));
  return [...open, ...past];
}

/// Seules les URL https sont ouvertes (lien du promoteur, site, partenaire).
bool isHttpsUrl(String? value) {
  if (value == null || value.trim().isEmpty) return false;
  final uri = Uri.tryParse(value.trim());
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
}

String _plain(String? value) => (value ?? '')
    .toLowerCase()
    .replaceAll(RegExp(r'[\s,.;·–-]+'), ' ')
    .trim();

/// Même adresse, à la ponctuation et aux majuscules près.
bool sameAddress(String? a, String? b) => _plain(a).isNotEmpty && _plain(a) == _plain(b);

/// Même site : majuscules du domaine, « www. » et « / » final ignorés.
bool sameWebsite(String? a, String? b) {
  String key(String? value) {
    final uri = Uri.tryParse((value ?? '').trim());
    if (uri == null || uri.host.isEmpty) return '';
    final path = uri.path.replaceAll(RegExp(r'/+$'), '');
    return '${uri.host.toLowerCase().replaceFirst('www.', '')}$path?${uri.query}';
  }

  return key(a).isNotEmpty && key(a) == key(b);
}
