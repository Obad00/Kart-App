// Profil presque vide d'une autre personne : une seule carte centrée.
// Données fictives.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/network/api_client.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/features/auth/models/user.dart';
import 'package:kart_app/features/auth/providers/auth_provider.dart';
import 'package:kart_app/features/contacts/providers/contacts_provider.dart';
import 'package:kart_app/features/contacts/providers/highlight_provider.dart';
import 'package:kart_app/features/public_card/ui/public_card_page.dart';
import 'package:kart_app/features/public_card/widgets/compact_profile_card.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Auth extends AuthProvider {
  _Auth() {
    user = User(id: 1, firstname: 'Awa', lastname: 'Exemple', email: 'awa@example.test', plan: 'pro');
  }
}

Map<String, dynamic> _card = {};
int _nextId = 100;
bool _sent = false;

class _Adapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    final body = o.path.contains('/cards/') && o.method == 'GET'
        ? _card
        : o.path.endsWith('/connect')
            ? {'request': {'id': 77, 'sender_id': 1, 'status': 'pending'}}
            : o.path.endsWith('/connection-requests') && _sent
                ? {'data': [{'id': 77, 'direction': 'sent', 'status': 'pending', 'createdAt': '2026-12-30T10:00:00Z', 'otherUser': {'id': _card['user_id'], 'name': 'Fatou Modèle'}}]}
                : {'data': []};
    if (o.path.endsWith('/connect')) _sent = true;
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {Headers.contentTypeHeader: ['application/json']});
  }
}

/// Un identifiant neuf à chaque fois : l'état des relations est commun à l'app.
Map<String, dynamic> _person({String status = 'none', Map<String, dynamic> more = const {}}) => {
      'user_id': _nextId++,
      'slug': 'fatou',
      'fullname': 'Fatou Modèle',
      'job_title': 'Commerciale',
      'company': 'Société Test',
      'city': 'Dakar',
      'connections_count': 1,
      'connection_status': status,
      'connection_request_id': status.startsWith('pending') ? 10 : null,
      'activated_fields': ['email', 'phone'],
      'email': 'fatou@example.test',
      'phone': '+221 70 000 00 00',
      'fields': {'email': 'fatou@example.test', 'phone': '+221 70 000 00 00'},
      ...more,
    };

Future<void> _open(WidgetTester t, Map<String, dynamic> card, {Size size = const Size(400, 860), double scale = 1, bool dark = false}) async {
  _card = card;
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(MultiProvider(
    key: UniqueKey(),
    providers: [
      ChangeNotifierProvider<AuthProvider>(create: (_) => _Auth()),
      ChangeNotifierProvider(create: (_) => HighlightProvider()),
      ChangeNotifierProvider(create: (_) => ContactsProvider()),
    ],
    child: MaterialApp(theme: dark ? AppTheme.dark() : AppTheme.light(), home: const PublicCardPage(slug: 'fatou')),
  ));
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump(const Duration(milliseconds: 150));
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'), (_) async => null);
    for (final f in {'Syne': 'assets/fonts/Syne.ttf', 'Archivo': 'assets/fonts/Archivo.ttf'}.entries) {
      await (FontLoader(f.key)..addFont(Future.value(ByteData.view(File(f.value).readAsBytesSync().buffer)))).load();
    }
    ApiClient.dio.httpClientAdapter = _Adapter();
  });

  final card = find.byType(CompactProfileCard);

  testWidgets('identité seule : carte centrée, sans coordonnées avant la connexion', (t) async {
    await _open(t, _person());
    expect(card, findsOneWidget);
    expect(find.text('Fatou Modèle'), findsOneWidget);
    expect(find.text('Dakar  ·  1 connexion'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text(CompactProfileCard.connectHint).hitTestable(), findsOneWidget);
    expect(find.text('fatou@example.test'), findsNothing);
    expect(find.byTooltip('Plus'), findsOneWidget);
    // Centrée entre la barre du haut et le bas de l'écran.
    expect(t.getCenter(card).dy, closeTo((kToolbarHeight + 16 + 860 - 24) / 2, 2));
  });

  testWidgets('un seul élément de contenu : page normale', (t) async {
    final contents = <Map<String, dynamic>>[
      {'bio': 'Bonjour.'},
      {'experiences': [{'title': 'Vendeuse', 'company': 'Test', 'start_date': '2020-01-01'}]},
      {'educations': [{'degree': 'Licence', 'school': 'École Exemple'}]},
      {'skills': ['Vente']},
      {'interests': ['Photo']},
      {'fields': {'linkedin': 'https://linkedin.example.test/fatou'}, 'linkedin': 'https://linkedin.example.test/fatou', 'activated_fields': ['linkedin']},
    ];
    for (final more in contents) {
      await _open(t, _person(more: more));
      expect(card, findsNothing, reason: '${more.keys.first}');
      expect(find.textContaining('Fatou Modèle'), findsWidgets);
    }
  });

  testWidgets('mon propre profil ne change pas', (t) async {
    await _open(t, {..._person(), 'user_id': 1});
    expect(card, findsNothing);
  });

  testWidgets('valeurs absentes : aucune ligne inventée', (t) async {
    await _open(t, _person(more: {'job_title': '', 'company': '', 'city': '', 'connections_count': 0}));
    expect(card, findsOneWidget);
    expect(find.textContaining('connexion'), findsNothing);
    expect(find.textContaining('Dakar'), findsNothing);
    await _open(t, _person(more: {'connections_count': 12}));
    expect(find.text('Dakar  ·  12 connexions'), findsOneWidget);
  });

  testWidgets('se connecter puis En attente : rien ne bouge', (t) async {
    await _open(t, _person());
    final before = t.getRect(card);
    final button = t.getRect(find.byType(ElevatedButton));
    await t.tap(find.text('Se connecter'));
    await _settle(t);
    expect(find.text('En attente'), findsOneWidget);
    expect(find.text(CompactProfileCard.connectHint).hitTestable(), findsNothing);
    expect(t.getRect(card), before);
    expect(t.getRect(find.byType(OutlinedButton)), button);
    await t.pump(const Duration(seconds: 5));
    await _settle(t);
  });

  testWidgets('demande reçue : Refuser et Accepter à la même place', (t) async {
    await _open(t, _person());
    final before = t.getRect(card);
    await _open(t, _person(status: 'pending_received'));
    expect(find.text('Refuser'), findsOneWidget);
    expect(find.text('Accepter'), findsOneWidget);
    expect(t.getRect(card), before);
  });

  testWidgets('déjà un contact : coordonnées activées, Contacter et Partager', (t) async {
    await _open(t, _person(status: 'contact'));
    expect(card, findsOneWidget);
    for (final text in ['Contacter', 'Partager', 'fatou@example.test', '+221 70 000 00 00']) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.text(CompactProfileCard.connectHint), findsNothing);
  });

  testWidgets('petit téléphone, 130 %, nom long : la page défile sans déborder', (t) async {
    for (final status in ['none', 'pending_sent', 'pending_received', 'contact']) {
      await _open(
        t,
        _person(status: status, more: {
          'fullname': 'Marie-Antoinette Ndèye Khady Exemple-Diabaté',
          'job_title': 'Responsable du développement commercial international',
          'company': 'Entreprise Exemple Santé Conseil et Formation',
          'city': 'Diamniadio',
        }),
        size: const Size(320, 520),
        scale: 1.3,
        dark: true,
      );
      expect(t.takeException(), isNull, reason: status);
      expect(card, findsOneWidget);
      final top = t.getTopLeft(card).dy;
      await t.drag(find.byType(CustomScrollView), const Offset(0, -200));
      await _settle(t);
      expect(t.getTopLeft(card).dy, lessThan(top), reason: status);
    }
  });
}
