// « Afficher cet événement sur ma carte » : un échec d'enregistrement remet
// l'interrupteur à sa position avec un message précis ; un simple échec de
// rechargement n'annonce aucun échec. Données fictives.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/network/api_client.dart';
import 'package:kart_app/core/network/api_error.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/features/auth/models/user.dart';
import 'package:kart_app/features/auth/providers/auth_provider.dart';
import 'package:kart_app/features/contacts/models/highlight_model.dart';
import 'package:kart_app/features/contacts/providers/highlight_provider.dart';
import 'package:kart_app/features/contacts/ui/event_highlight_detail_page.dart';
import 'package:kart_app/features/digital_card/providers/card_provider.dart';
import 'package:provider/provider.dart';

class _FakeApi implements HttpClientAdapter {
  _FakeApi({this.deactivateStatus = 200, this.deactivateBody, this.highlightsStatus = 200});

  final int deactivateStatus;
  final Object? deactivateBody;
  final int highlightsStatus;
  final calls = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final key = '${options.method} ${options.uri.path.replaceFirst(RegExp(r'^.*/api'), '')}';
    calls.add(key);
    var status = 200;
    Object body = {'message': 'ok'};
    if (key == 'GET /events/7/attendees') {
      body = {'event': {'id': 7, 'name': 'Salon Exemple', 'starts_at': '2030-12-11T09:00:00Z', 'ends_at': '2030-12-13T18:00:00Z'}, 'attendees': []};
    } else if (key == 'GET /highlights') {
      status = highlightsStatus;
      body = status == 200 ? [] : {'message': 'Server Error'};
    } else if (key == 'POST /highlights/42/deactivate') {
      status = deactivateStatus;
      body = deactivateBody ?? {'message': 'Highlight deactivated'};
    }
    return ResponseBody.fromString(jsonEncode(body), status, headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
  }

  @override
  void close({bool force = false}) {}
}

class _Auth extends AuthProvider {
  _Auth() {
    user = User(id: 1, firstname: 'Awa', lastname: 'Exemple', email: 'awa@example.com', plan: 'pro');
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _open(WidgetTester tester) async {
  final highlight = HighlightModel.fromJson({'id': 42, 'name': 'Salon Exemple', 'is_active': true, 'is_company_event': true, 'event_id': 7, 'visibility': 'all'});
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: _Auth()),
      ChangeNotifierProvider(create: (_) => HighlightProvider()),
      ChangeNotifierProvider(create: (_) => CardProvider()),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: EventHighlightDetailPage(eventId: 7, fallbackName: 'Salon Exemple', highlight: highlight),
    ),
  ));
  await _settle(tester);
}

bool _switchValue(WidgetTester tester) => tester.widget<SwitchListTile>(find.byKey(const Key('event-highlight-on-card'))).value;

void main() {
  testWidgets('désactiver : enregistré même si le rechargement échoue', (tester) async {
    final api = _FakeApi(highlightsStatus: 500);
    ApiClient.dio.httpClientAdapter = api;
    await _open(tester);
    expect(find.text('Afficher cet événement sur ma carte'), findsOneWidget);
    expect(_switchValue(tester), isTrue);

    await tester.tap(find.byKey(const Key('event-highlight-on-card')));
    await _settle(tester);
    expect(api.calls, contains('POST /highlights/42/deactivate'));
    expect(_switchValue(tester), isFalse);
    expect(find.text('Changement non enregistré'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('désactiver refusé : l\'interrupteur revient, message précis', (tester) async {
    ApiClient.dio.httpClientAdapter = _FakeApi(
      deactivateStatus: 403,
      deactivateBody: {'code': 'email_not_verified', 'message': 'Vérifiez votre adresse email pour continuer.'},
    );
    await _open(tester);
    await tester.tap(find.byKey(const Key('event-highlight-on-card')));
    await _settle(tester);
    expect(_switchValue(tester), isTrue);
    expect(find.text('Changement non enregistré'), findsOneWidget);
    expect(find.text('Vérifiez votre adresse email pour enregistrer ce changement.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  test('messages distincts selon la cause', () {
    DioException http(int status, [Object? data]) => DioException(
          requestOptions: RequestOptions(path: '/x'),
          type: DioExceptionType.badResponse,
          response: Response(requestOptions: RequestOptions(path: '/x'), statusCode: status, data: data),
        );
    final offline = DioException(requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.connectionError);
    final messages = {
      saveErrorMessage(offline),
      saveErrorMessage(http(401)),
      saveErrorMessage(http(403, {'code': 'email_not_verified'})),
      saveErrorMessage(http(403, {'message': 'Unauthorized'})),
      saveErrorMessage(http(500)),
    };
    expect(messages.length, 5);
    expect(saveErrorMessage(offline), contains('connexion'));
    expect(saveErrorMessage(http(401)), contains('session'));
    expect(saveErrorMessage(http(500)), contains('serveur'));
  });
}
