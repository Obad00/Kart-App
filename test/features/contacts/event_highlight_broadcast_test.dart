// Highlight d'un événement : l'équipe voit « Afficher pour tous les
// inscrits » ; un responsable le change, l'agent d'accueil voit l'état sans
// pouvoir le changer. Données fictives.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/network/api_client.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/features/auth/models/user.dart';
import 'package:kart_app/features/auth/providers/auth_provider.dart';
import 'package:kart_app/features/contacts/models/highlight_model.dart';
import 'package:kart_app/features/contacts/providers/highlight_provider.dart';
import 'package:kart_app/features/contacts/ui/event_highlight_detail_page.dart';
import 'package:kart_app/features/digital_card/providers/card_provider.dart';
import 'package:provider/provider.dart';

class _FakeApi implements HttpClientAdapter {
  _FakeApi({required this.canFeature});

  final bool canFeature;
  final calls = <String>[];
  bool broadcast = false;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final key = '${options.method} ${options.uri.path.replaceFirst(RegExp(r'^.*/api'), '')}';
    calls.add(key);
    if (key == 'POST /events/7/highlight-toggle') {
      broadcast = (options.data as Map)['enabled'] == true;
    }
    final Object body = switch (key) {
      'GET /events/7/attendees' => {
          'event': {
            'id': 7,
            'name': 'Salon Exemple',
            'company_id': 3,
            'starts_at': '2030-12-11T09:00:00Z',
            'ends_at': '2030-12-13T18:00:00Z',
            'highlight_broadcast_enabled': broadcast,
            'can_feature_highlight': canFeature,
          },
          'attendees': [],
        },
      'POST /events/7/highlight-toggle' => {
          'event': {'id': 7, 'highlight_broadcast_enabled': broadcast},
        },
      'GET /highlights' => [],
      _ => {'message': 'ok'},
    };
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
  }

  @override
  void close({bool force = false}) {}
}

class _Auth extends AuthProvider {
  _Auth() {
    user = User(id: 1, firstname: 'Awa', lastname: 'Exemple', email: 'awa@example.com', plan: 'enterprise', companyId: 3);
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _open(WidgetTester tester) async {
  final highlight = HighlightModel.fromJson({
    'id': 42, 'name': 'Salon Exemple', 'is_active': false, 'is_company_event': true, 'event_id': 7, 'visibility': 'team_only',
  });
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

void main() {
  test('le modèle lit la visibilité calculée par le serveur', () {
    final teamOnly = HighlightModel.fromJson({'id': 1, 'name': 'A', 'is_active': false, 'visibility': 'team_only'});
    final old = HighlightModel.fromJson({'id': 2, 'name': 'B', 'is_active': true});
    expect(teamOnly.isTeamOnly, isTrue);
    expect(old.visibility, isNull);
    expect(old.isTeamOnly, isFalse);
  });

  testWidgets('un responsable affiche le highlight pour tous les inscrits', (tester) async {
    final api = _FakeApi(canFeature: true);
    ApiClient.dio.httpClientAdapter = api;
    await _open(tester);

    final toggle = find.byKey(const Key('event-highlight-broadcast'));
    expect(toggle, findsOneWidget);
    expect(find.textContaining('Visible par votre équipe uniquement.'), findsOneWidget);

    await tester.tap(toggle);
    await _settle(tester);
    expect(api.calls, contains('POST /events/7/highlight-toggle'));
    expect(find.textContaining('Tous les inscrits voient ce highlight'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('l\'agent d\'accueil voit l\'état sans pouvoir le changer', (tester) async {
    final api = _FakeApi(canFeature: false);
    ApiClient.dio.httpClientAdapter = api;
    await _open(tester);

    final tile = tester.widget<SwitchListTile>(find.byKey(const Key('event-highlight-broadcast')));
    expect(tile.onChanged, isNull);
    expect(find.textContaining('Seul un responsable'), findsOneWidget);
    await tester.tap(find.byKey(const Key('event-highlight-broadcast')));
    await _settle(tester);
    expect(api.calls, isNot(contains('POST /events/7/highlight-toggle')));
  });
}
