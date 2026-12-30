/// Texte réduit à ses lettres et chiffres, sans accent ni majuscule : ce que
/// l'on compare dans une recherche locale (« aissatou » trouve « Aïssatou »).
String searchKey(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'[éèêë]'), 'e')
    .replaceAll(RegExp(r'[àáâãä]'), 'a')
    .replaceAll(RegExp(r'[îïíì]'), 'i')
    .replaceAll(RegExp(r'[ôöòó]'), 'o')
    .replaceAll(RegExp(r'[ùúûü]'), 'u')
    .replaceAll('ç', 'c')
    .replaceAll('ñ', 'n')
    .replaceAll(RegExp(r'[^a-z0-9]'), '');
