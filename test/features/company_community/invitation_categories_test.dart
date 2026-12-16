// Catégorie inconnue de l'organisateur (422 unknown_categories) : créée
// seulement après confirmation ; exposant décidé par les catégories de
// l'organisateur, plus par le nom. Données fictives.
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/features/company_community/services/event_invitations_service.dart';
import 'package:kart_app/features/company_community/widgets/invitation_category_field.dart';

DioException _unknown({required bool canCreate}) {
  final options = RequestOptions(path: '/events/1/invitations');
  return DioException(
    requestOptions: options,
    response: Response(requestOptions: options, statusCode: 422, data: {
      'message': 'Catégorie inconnue : Presse.',
      'unknown_categories': ['Presse'],
      'can_create_categories': canCreate,
    }),
  );
}

void main() {
  test('création seulement après confirmation', () async {
    final calls = <bool>[];
    List<String>? asked;
    final result = await EventInvitationsService.withCategoryConfirmation<String>(
      (create) async {
        calls.add(create);
        if (!create) throw _unknown(canCreate: true);
        return 'ok';
      },
      (names) async {
        asked = names;
        return true;
      },
    );
    expect(result, 'ok');
    expect(calls, [false, true]);
    expect(asked, ['Presse']);
  });

  test('refus : rien n’est créé, l’erreur remonte', () async {
    final calls = <bool>[];
    await expectLater(
      EventInvitationsService.withCategoryConfirmation<String>(
        (create) async {
          calls.add(create);
          throw _unknown(canCreate: true);
        },
        (_) async => false,
      ),
      throwsA(isA<DioException>()),
    );
    expect(calls, [false]);
  });

  test('sans droit de créer : aucune question', () async {
    var asked = false;
    await expectLater(
      EventInvitationsService.withCategoryConfirmation<String>(
        (_) async => throw _unknown(canCreate: false),
        (_) async {
          asked = true;
          return true;
        },
      ),
      throwsA(isA<DioException>()),
    );
    expect(asked, isFalse);
  });

  test('exposant selon les catégories de l’organisateur, pas le nom', () {
    expect(InvitationCategoryField.isExhibitorName('Exposant', const []), isFalse);
    expect(InvitationCategoryField.isExhibitorName('stands', const ['Stands']), isTrue);
    expect(InvitationCategoryField.isExhibitorName('', const ['Stands']), isFalse);
  });
}
