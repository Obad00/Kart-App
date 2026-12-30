import 'search_key.dart';

const _placeholders = {'', 'neant', 'aucun', 'aucune', 'rien', 'na', 'nc', 'null', 'none'};

/// La valeur saisie, ou null si elle ne dit rien (« néant », « aucun »,
/// « - », « N/A »…) : rien ne s'affiche alors à sa place.
String? filledText(String? value) {
  final text = value?.trim() ?? '';
  // Sans aucune lettre latine ni chiffre, mais avec des lettres (autre
  // alphabet) : c'est une vraie valeur.
  if (RegExp(r'\p{L}', unicode: true).hasMatch(text) && searchKey(text).isEmpty) return text;
  return _placeholders.contains(searchKey(text)) ? null : text;
}
