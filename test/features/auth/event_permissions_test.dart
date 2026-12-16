// Accès aux événements de l'entreprise selon les permissions de /me, avec
// repli sur la règle précédente quand le backend ne les renvoie pas encore.
// Données fictives.
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/features/auth/models/user.dart';

User user({String? role, List<String>? permissions, bool delegate = false, bool company = true}) {
  return User.fromJson({
    'id': 1,
    'firstname': 'Awa',
    'lastname': 'Exemple',
    'email': 'awa@example.com',
    'company_role': role,
    'can_manage_community': delegate,
    if (company) 'company': {'id': 7, 'name': 'Salons Exemple'},
    if (permissions != null) 'permissions': permissions,
  });
}

void main() {
  test('agent d\'accueil : voir et scanner, sans gérer ni coordonnées', () {
    final staff = user(role: 'member', permissions: ['company.events.view', 'company.events.checkin']);

    expect(staff.canViewCompanyEvents, isTrue);
    expect(staff.canScanCompanyEvents, isTrue);
    expect(staff.canManageCompanyEvents, isFalse);
    expect(staff.canSeeParticipantContacts, isFalse);
  });

  test('gestionnaire d\'événements : tout sauf rien de plus', () {
    final manager = user(role: 'member', permissions: [
      'company.events.view',
      'company.events.manage',
      'company.events.checkin',
      'company.events.participants.contact',
    ]);

    expect(manager.canManageCompanyEvents, isTrue);
    expect(manager.canSeeParticipantContacts, isTrue);
  });

  test('sans entreprise : aucun accès, même avec des permissions', () {
    final none = user(company: false, permissions: ['company.events.view']);

    expect(none.canViewCompanyEvents, isFalse);
    expect(none.canScanCompanyEvents, isFalse);
  });

  test('backend plus ancien (pas de permissions) : règle précédente', () {
    expect(user(role: 'admin').canViewCompanyEvents, isTrue);
    expect(user(role: 'admin').canManageCompanyEvents, isTrue);
    expect(user(role: 'member').canViewCompanyEvents, isFalse);
    expect(user(role: 'member', delegate: true).canManageCompanyEvents, isTrue);
    // Le scan de carte restait ouvert à tout membre de l'entreprise.
    expect(user(role: 'member').canScanCompanyEvents, isTrue);
  });
}
