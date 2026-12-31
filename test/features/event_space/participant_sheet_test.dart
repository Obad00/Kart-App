import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/network/api_client.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/features/event_space/ui/event_space_page.dart';
import 'package:kart_app/shared/widgets/social_row.dart';
import 'package:provider/provider.dart';
import 'package:kart_app/features/digital_card/providers/card_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _person = {};

class _Adapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async => ResponseBody.fromString(
      jsonEncode(!o.path.endsWith('/participants') ? {'data': {'locked': false, 'is_team': true, 'networking_enabled': true, 'participants_access': 'list', 'participation': {'networking_opt_in': true}, 'event': {'id': 1, 'name': 'Rencontres', 'starts_at': '2027-01-16T09:00:00Z'}, 'content': {}}} : {
        'data': [_person],
        'meta': {'current_page': 1, 'last_page': 1},
        'participants_access': 'list',
        // La petite fiche reste celle de l'équipe et des cartes privées.
        'team_view': true,
        'categories': [],
      }),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json']
      });
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _open(WidgetTester t, int id, Map<String, dynamic> more) async {
  _person = {'id': id, 'name': 'Fatou Modèle', 'job_title': 'Commerciale', 'company': 'Société Test', 'card_slug': 'fatou', 'card_is_public': true, ...more};
  await t.pumpWidget(ChangeNotifierProvider(key: UniqueKey(), create: (_) => CardProvider(), child: MaterialApp(theme: AppTheme.light(), home: const EventSpacePage(eventId: 1))));
  await _settle(t);
  await t.scrollUntilVisible(find.text('Fatou Modèle'), 200, scrollable: find.byType(Scrollable).first);
  await _settle(t);
  await t.tap(find.text('Fatou Modèle'));
  await _settle(t);
}

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'), (_) async => null);
    ApiClient.dio.httpClientAdapter = _Adapter();
  });

  testWidgets('réseaux en rangée centrée, aucun lien écrit, dans l’ordre', (t) async {
    await _open(t, 501, {'linkedin': 'https://linkedin.com/in/fatou', 'website': 'https://exemple.test', 'github': 'https://exemple.test/github.com'});
    final sheet = find.byType(BottomSheet);
    expect(find.textContaining('http'), findsNothing);
    expect(find.textContaining('exemple.test'), findsNothing);
    expect(find.bySemanticsLabel('GitHub'), findsNothing);
    final left = t.getRect(find.bySemanticsLabel('LinkedIn')), right = t.getRect(find.bySemanticsLabel('Site web'));
    expect((left.left + right.right) / 2, closeTo(t.getCenter(sheet).dx, 1));
    final tops = [
      find.descendant(of: sheet, matching: find.text('Fatou Modèle')),
      find.descendant(of: sheet, matching: find.textContaining('Société Test')),
      find.byType(SocialRow),
      find.text('Se connecter'),
      find.text('Voir la carte'),
      find.text('Signaler'),
    ].map((f) => t.getTopLeft(f).dy).toList();
    expect(tops, [...tops]..sort());
    expect(find.text('Bloquer'), findsOneWidget);
  });

  testWidgets('contact : petite pastille centrée avec ✓', (t) async {
    await _open(t, 502, {'connection_status': 'contact'});
    final label = find.text('Contact');
    final pill = find.ancestor(of: label, matching: find.byType(Container)).first;
    expect(t.getSize(pill).width, lessThan(140));
    expect(t.getCenter(pill).dx, closeTo(t.getCenter(find.byType(BottomSheet)).dx, 1));
    expect(find.descendant(of: pill, matching: find.byIcon(Icons.check_rounded)), findsOneWidget);
    expect(find.byType(SocialRow), findsNothing);
  });

  testWidgets('demande reçue : Refuser et Accepter en toutes lettres', (t) async {
    await _open(t, 503, {'connection_status': 'pending_received', 'connection_request_id': 9});
    expect(find.text('Refuser'), findsOneWidget);
    expect(find.text('Accepter'), findsOneWidget);
  });
}
