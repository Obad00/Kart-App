// Option « stands » lue dans la liste des invitations : absente d'une
// ancienne réponse, le formulaire garde le champ Stand. Données fictives.
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/features/company_community/models/event_invitation.dart';

void main() {
  test('has_stands lu, absent : comportement précédent', () {
    expect(InvitationPage.fromJson({'data': [], 'has_stands': false}).hasStands, isFalse);
    expect(InvitationPage.fromJson({'data': [], 'has_stands': true}).hasStands, isTrue);
    expect(InvitationPage.fromJson({'data': []}).hasStands, isTrue);
  });
}
