import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/network/api_error.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/features/nfc_card/models/nfc_order_failure.dart';
import 'package:kart_app/features/nfc_card/widgets/nfc_order_sheet.dart';

Widget _wrap(Future<NfcOrderFailure?> Function(String phone) onSubmit) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: NfcOrderSheet(
          onSubmit: ({required phone, required address, notes}) =>
              onSubmit(phone),
        ),
      ),
    );

Finder _phoneInput() => find.descendant(
      of: find.byKey(const ValueKey('nfc-order-phone')),
      matching: find.byType(TextField),
    );

void main() {
  testWidgets('rejects invalid numbers before submitting', (tester) async {
    var submitted = false;
    await tester.pumpWidget(_wrap((_) async {
      submitted = true;
      return null;
    }));

    await tester.enterText(find.byType(TextFormField).first, 'Dakar');
    await tester.enterText(_phoneInput(), '123');
    await tester.tap(find.text('Envoyer ma commande'));
    await tester.pumpAndSettle();

    expect(submitted, isFalse);
    expect(
      find.text('Ce numéro semble invalide. Vérifiez le pays et le numéro.'),
      findsOneWidget,
    );
  });

  testWidgets('submits a valid local number in international format',
      (tester) async {
    String? submittedPhone;
    await tester.pumpWidget(_wrap((phone) async {
      submittedPhone = phone;
      return const NfcOrderFailure(message: 'Keep form open for test');
    }));

    await tester.enterText(find.byType(TextFormField).first, 'Dakar');
    await tester.enterText(_phoneInput(), '770000000');
    await tester.tap(find.text('Envoyer ma commande'));
    await tester.pumpAndSettle();

    expect(submittedPhone, '+221770000000');
  });

  DioException apiError(int status, Object? data) {
    final options = RequestOptions(path: '/me/nfc/orders');
    return DioException(
      requestOptions: options,
      type: DioExceptionType.badResponse,
      response:
          Response(requestOptions: options, statusCode: status, data: data),
    );
  }

  Future<void> submitWith(
    WidgetTester tester,
    NfcOrderFailure? Function() result,
  ) async {
    await tester.pumpWidget(_wrap((_) async => result()));
    await tester.enterText(find.byType(TextFormField).first, 'Dakar');
    await tester.enterText(_phoneInput(), '770000000');
    await tester.tap(find.text('Envoyer ma commande'));
    await tester.pumpAndSettle();
  }

  const phoneError = 'Numéro de téléphone invalide pour le pays choisi.';

  testWidgets('shows a 422 under its field until the field changes',
      (tester) async {
    await submitWith(
      tester,
      () => NfcOrderFailure.from(
        apiError(422, {
          'message': phoneError,
          'errors': {
            'delivery_phone': [phoneError],
            'delivery_address': ['Adresse refusée.'],
            'notes': ['Notes refusées.'],
          },
        }),
        fallback: 'fallback',
      ),
    );

    Finder inside(Finder field, String text) =>
        find.descendant(of: field, matching: find.text(text));
    final phone = find.byKey(const ValueKey('nfc-order-phone'));

    expect(inside(phone, phoneError), findsOneWidget);
    expect(find.text(phoneError), findsOneWidget);
    expect(inside(find.byType(TextFormField).first, 'Adresse refusée.'),
        findsOneWidget);
    expect(inside(find.byType(TextFormField).last, 'Notes refusées.'),
        findsOneWidget);

    await tester.enterText(_phoneInput(), '770000001');
    await tester.enterText(find.byType(TextFormField).first, 'Thiès');
    await tester.pumpAndSettle();
    expect(find.text(phoneError), findsNothing);
    expect(find.text('Adresse refusée.'), findsNothing);
  });

  testWidgets('an unchanged form can be sent again after a 422',
      (tester) async {
    var calls = 0;
    await submitWith(tester, () {
      calls++;
      return const NfcOrderFailure(
        fieldErrors: {NfcOrderFailure.phoneField: phoneError},
      );
    });
    await tester.ensureVisible(find.text('Envoyer ma commande'));
    await tester.tap(find.text('Envoyer ma commande'));
    await tester.pumpAndSettle();
    expect(calls, 2);
  });

  testWidgets('shows a generic message for a 500', (tester) async {
    await submitWith(
      tester,
      () => NfcOrderFailure.from(
        apiError(500, {'message': 'Server Error'}),
        fallback: 'fallback',
      ),
    );
    expect(find.text('Server Error'), findsNothing);
    expect(find.text(serverErrorMessage), findsOneWidget);
  });

  // Serveur d'avant le correctif (500) ou réponse inattendue : message
  // générique, et le formulaire reste utilisable.
  for (final (name, status, data) in <(String, int, Object?)>[
    ('a 500 JSON', 500, {'message': 'Server Error'}),
    ('a 500 HTML page', 500, '<html>Server Error</html>'),
    ('a 422 without errors', 422, {'message': 'The given data was invalid.'}),
    ('a 422 with an empty error list', 422, {'errors': <Object>[]}),
    ('a 422 with unexpected values', 422, {
      'errors': {'delivery_phone': null, 'notes': <Object>[], 'x': 3},
    }),
    ('an empty 422', 422, null),
  ]) {
    testWidgets('$name shows a message and does not lock the form',
        (tester) async {
      var calls = 0;
      await submitWith(tester, () {
        calls++;
        return NfcOrderFailure.from(apiError(status, data),
            fallback: 'fallback');
      });

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Server Error'), findsNothing);
      expect(
        find.text(status == 500
            ? serverErrorMessage
            : 'Certaines informations sont invalides.'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('Envoyer ma commande'));
      await tester.tap(find.text('Envoyer ma commande'));
      await tester.pumpAndSettle();
      expect(calls, 2);
    });
  }

  test('keeps a 422 without a matching field as a general message', () {
    final failure = NfcOrderFailure.from(
      apiError(422, {
        'errors': {
          'order': ['Vous avez déjà une commande en cours.'],
        },
      }),
      fallback: 'fallback',
    );
    expect(failure.message, 'Vous avez déjà une commande en cours.');
    expect(failure.fieldErrors, isEmpty);
  });
}
