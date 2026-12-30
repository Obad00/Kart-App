/// Affichage d'un numéro, comme sur le site (formatPhone) :
/// « +221 77 000 01 01 » pour un numéro sénégalais, tel quel sinon.
///
/// Affichage UNIQUEMENT : le numéro envoyé au backend reste celui reçu ou
/// saisi, c'est le backend qui le normalise (PhoneNumber::normalize).
///
/// [addCountryCode] à false : « 77 000 01 01 » quand l'indicatif n'est pas
/// enregistré.
String formatPhoneForDisplay(String phone, {bool addCountryCode = true}) {
  // Séparateurs courants ignorés, pour qu'un numéro du carnet d'adresses
  // (« 77 000-01.01 », « 00221… ») s'affiche comme celui de la liste.
  final compact = phone.trim().replaceAll(RegExp(r'[\s.\-()]'), '');
  final match = RegExp(r'^(\+221|00221)?([37]\d)(\d{3})(\d{2})(\d{2})$').firstMatch(compact);
  if (match == null) return phone.trim();
  final code = addCountryCode || match[1] != null ? '+221 ' : '';
  return '$code${match[2]} ${match[3]} ${match[4]} ${match[5]}';
}
