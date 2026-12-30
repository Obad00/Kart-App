// Les deux designs de profil : grande photo (0 à 3 rubriques) ou page complète.
// Données fictives.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/network/api_client.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/core/theme/kart_buttons.dart';
import 'package:kart_app/features/auth/models/user.dart';
import 'package:kart_app/features/auth/providers/auth_provider.dart';
import 'package:kart_app/features/contacts/providers/contacts_provider.dart';
import 'package:kart_app/features/contacts/providers/highlight_provider.dart';
import 'package:kart_app/features/public_card/models/profile_content.dart';
import 'package:kart_app/features/public_card/ui/public_card_page.dart';
import 'package:kart_app/features/public_card/widgets/sparse_profile_view.dart';
import 'package:kart_app/shared/widgets/social_row.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Auth extends AuthProvider {
  _Auth() {
    user = User(
        id: 1,
        firstname: 'Awa',
        lastname: 'Exemple',
        email: 'awa@example.test',
        plan: 'pro');
  }
}

Map<String, dynamic> _card = {};
int _nextId = 100;
bool _sent = false;

class _Adapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
      RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    final body = o.path.contains('/cards/') && o.method == 'GET'
        ? _card
        : o.path.endsWith('/connect')
            ? {
                'request': {'id': 77, 'sender_id': 1, 'status': 'pending'}
              }
            : o.path.endsWith('/connection-requests') && _sent
                ? {
                    'data': [
                      {
                        'id': 77,
                        'direction': 'sent',
                        'status': 'pending',
                        'createdAt': '2026-12-30T10:00:00Z',
                        'otherUser': {
                          'id': _card['user_id'],
                          'name': 'Fatou Modèle'
                        }
                      }
                    ]
                  }
                : {'data': []};
    if (o.path.endsWith('/connect')) _sent = true;
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      Headers.contentTypeHeader: ['application/json']
    });
  }
}

/// Un identifiant neuf à chaque fois : l'état des relations est commun à l'app.
Map<String, dynamic> _person(
        {String status = 'none', Map<String, dynamic> more = const {}}) =>
    {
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

Future<void> _open(WidgetTester t, Map<String, dynamic> card,
    {Size size = const Size(400, 860),
    double scale = 1,
    bool dark = false}) async {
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
    child: MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        home: const PublicCardPage(slug: 'fatou')),
  ));
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump(const Duration(milliseconds: 150));
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (_) async => null);
    for (final f in {
      'Syne': 'assets/fonts/Syne.ttf',
      'Archivo': 'assets/fonts/Archivo.ttf'
    }.entries) {
      await (FontLoader(f.key)
            ..addFont(Future.value(
                ByteData.view(File(f.value).readAsBytesSync().buffer))))
          .load();
    }
    ApiClient.dio.httpClientAdapter = _Adapter();
  });

  final view = find.byType(SparseProfileView);

  // Dans l'ordre : bio, réseaux, expériences, formations, compétences,
  // centres d'intérêt, catalogue.
  const longBio = 'Je dessine des écoles et des logements avec des matériaux '
      'locaux, puis je suis les chantiers avec les artisans du quartier. '
      'Je donne aussi des cours du soir et je prépare un livre sur le sujet.';
  Map<String, dynamic> withSections(int count, {String status = 'none'}) {
    final base = _person(status: status);
    final all = <String, dynamic>{
      'bio': longBio,
      'fields': {
        ...base['fields'] as Map,
        'linkedin': 'https://linkedin.com/in/fatou',
        'x': 'https://x.com/fatou'
      },
      'experiences': [
        {'title': 'Vendeuse', 'company': 'Test', 'start_date': '2020-01-01'}
      ],
      'educations': [
        {'degree': 'Licence', 'school': 'École Exemple'}
      ],
      'skills': ['Vente'],
      'interests': ['Photo'],
      'catalog_preview': [
        {'name': 'Produit Exemple', 'is_available': true}
      ],
    };
    return {...base, ...Map.fromEntries(all.entries.take(count))};
  }

  const shownBySection = [
    'Voir plus',
    null,
    'Expériences',
    'Formation',
    'Compétences',
    "Centres d'intérêt",
    'Catalogue'
  ];

  for (final count in [0, 1, 3, 4, 7]) {
    testWidgets('$count rubriques : ${count <= 3 ? 'grande photo' : 'page complète'}',
        (t) async {
      await _open(t, withSections(count), size: const Size(400, 2600));
      expect(view, count <= 3 ? findsOneWidget : findsNothing);
      for (final (i, title) in shownBySection.indexed) {
        if (title != null) {
          expect(find.text(title), i < count ? findsOneWidget : findsNothing,
              reason: title);
        }
      }
      expect(find.byType(SocialRow), count >= 2 ? findsOneWidget : findsNothing);
      // Le même bouton dans les deux designs.
      expect(t.getSize(find.widgetWithText(ElevatedButton, 'Se connecter')),
          const Size(360, KartButtons.height));
    });
  }

  test('ce qui compte comme une rubrique', () {
    int count(Map<String, dynamic> more) =>
        ProfileContent.fromCard(_person(more: more)).sectionCount;
    expect(ProfileContent.fromCard(null).sectionCount, 0);
    // Téléphone, email et ville : déjà dans _person().
    expect(count({}), 0);
    expect(count({'fields': {'whatsapp': 'https://wa.me/221700000000'}}), 0);
    expect(
        count({
          'fields': {
            'linkedin': 'https://linkedin.com/in/fatou',
            'x': 'https://x.com/fatou',
            'github': 'https://github.com/fatou'
          }
        }),
        1);
    expect(
        count({
          'bio': '  ',
          'fields': {'linkedin': '', 'x': 'javascript:alert(1)'},
          'skills': ['', null],
          'experiences': [
            {'title': '', 'company': null}
          ],
          'catalog_preview': []
        }),
        0);
  });

  testWidgets('contenu long : la feuille défile, le bouton reste visible',
      (t) async {
    await _open(t, withSections(3), size: const Size(360, 560));
    final button = find.widgetWithText(ElevatedButton, 'Se connecter');
    final before = t.getRect(button);
    expect(before.bottom, lessThanOrEqualTo(560));
    await t.drag(find.byType(CustomScrollView), const Offset(0, -200));
    await _settle(t);
    await t.tap(find.text('Voir plus'));
    await _settle(t);
    expect(find.text('Voir moins'), findsOneWidget);
    await t.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await _settle(t);
    expect(t.getRect(button), before);
    expect(t.getBottomLeft(find.text('Vendeuse')).dy, lessThan(before.top));
    // Le nom reste en haut quand la photo est passée.
    expect(find.text('Fatou Modèle').hitTestable(), findsOneWidget);
  });

  testWidgets('aucune fonction perdue avec des rubriques', (t) async {
    for (final count in [3, 4]) {
      await _open(t, withSections(count, status: 'pending_received'));
      expect(find.text('Refuser'), findsOneWidget);
      expect(find.text('Accepter'), findsOneWidget);
      expect(find.byTooltip('Plus'), findsOneWidget);
      await _open(t, withSections(count, status: 'contact'));
      expect(find.textContaining('Contacter'), findsOneWidget);
      expect(find.text('Partager'), findsOneWidget);
      expect(find.bySemanticsLabel('WhatsApp'), findsOneWidget);
    }
  });

  testWidgets('mon propre profil ne change pas', (t) async {
    await _open(t, {..._person(), 'user_id': 1});
    expect(view, findsNothing);
  });

  testWidgets(
      'la photo prend la place restante, la feuille est collée au bouton',
      (t) async {
    for (final status in [
      'none',
      'pending_sent',
      'pending_received',
      'contact'
    ]) {
      await _open(t, _person(status: status));
      final photo = t.getRect(find.byType(SharpPhoto));
      expect(photo.top, 0);
      expect(photo.height,
          greaterThanOrEqualTo(860 * SparseProfileView.minPhotoShare));
      // Dernière ligne de la feuille juste au-dessus du bouton.
      final last = find.text(status == 'none'
          ? SparseProfileView.connectHint
          : status == 'contact'
              ? '+221 70 000 00 00'
              : 'Ville');
      final button = find
          .byWidgetPredicate((w) => w is ButtonStyleButton && w is! IconButton)
          .first;
      expect(t.getTopLeft(button).dy - t.getBottomLeft(last).dy, lessThan(40),
          reason: status);
    }
  });

  testWidgets('entreprise une seule fois', (t) async {
    await _open(t, _person());
    expect(find.text('Société Test'), findsOneWidget);
    expect(find.text('Entreprise'), findsNothing);
  });

  test('icônes de la barre d’état selon le haut de la photo', () {
    expect(PhotoTop.of(0.7, 0.6), PhotoTop.light);
    expect(PhotoTop.of(0.02, 0.1), PhotoTop.dark);
    expect(PhotoTop.of(0.02, 0.8), PhotoTop.mixed);
  });

  testWidgets('identité seule, sans coordonnées avant la connexion', (t) async {
    await _open(t, _person());
    for (final text in [
      'Fatou Modèle',
      'Commerciale',
      'Dakar',
      'Ville',
      '1',
      'Connexion',
      'Se connecter',
      SparseProfileView.connectHint
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('fatou@example.test'), findsNothing);
    expect(find.byTooltip('Plus'), findsOneWidget);
    expect(
        t.getBottomLeft(find.byType(ElevatedButton)).dy, closeTo(860 - 16, 1));
  });

  testWidgets('aplats : ni flou ni dégradé', (t) async {
    await _open(t, _person());
    expect(find.descendant(of: view, matching: find.byType(BackdropFilter)),
        findsNothing);
    expect(find.descendant(of: view, matching: find.byType(ImageFiltered)),
        findsNothing);
    final boxes = t.widgetList<DecoratedBox>(
        find.descendant(of: view, matching: find.byType(DecoratedBox)));
    expect(
        boxes
            .map((b) => b.decoration)
            .whereType<BoxDecoration>()
            .where((d) => d.gradient != null),
        isEmpty);
  });

  testWidgets('valeurs absentes : aucune case inventée', (t) async {
    await _open(
        t,
        _person(more: {
          'job_title': '',
          'company': '',
          'city': '',
          'connections_count': 0
        }));
    expect(view, findsOneWidget);
    for (final text in [
      'Ville',
      'Connexion',
      'Connexions',
      'Entreprise',
      '0'
    ]) {
      expect(find.text(text), findsNothing, reason: text);
    }
    await _open(t, _person(more: {'connections_count': 12}));
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Connexions'), findsOneWidget);
  });

  testWidgets('se connecter puis En attente : le bouton ne bouge pas',
      (t) async {
    await _open(t, _person());
    final button = t.getRect(find.byType(ElevatedButton));
    await t.tap(find.text('Se connecter'));
    await _settle(t);
    expect(find.text('En attente'), findsOneWidget);
    expect(find.text(SparseProfileView.connectHint), findsNothing);
    expect(t.getRect(find.byType(OutlinedButton)), button);
    await t.pump(const Duration(seconds: 5));
    await _settle(t);
  });

  testWidgets('demande reçue : Refuser et Accepter', (t) async {
    await _open(t, _person(status: 'pending_received'));
    expect(find.text('Refuser'), findsOneWidget);
    expect(find.text('Accepter'), findsOneWidget);
    expect(find.text(SparseProfileView.connectHint), findsNothing);
  });

  testWidgets('déjà un contact : coordonnées activées, Contacter et Partager',
      (t) async {
    await _open(t, _person(status: 'contact'));
    for (final text in [
      'Contacter',
      'Partager',
      'fatou@example.test',
      '+221 70 000 00 00'
    ]) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.text(SparseProfileView.connectHint), findsNothing);
  });

  testWidgets('petit téléphone, 130 %, nom long : la page défile sans déborder',
      (t) async {
    for (final status in [
      'none',
      'pending_sent',
      'pending_received',
      'contact'
    ]) {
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
      final name = find.textContaining('Marie-Antoinette').first;
      final top = t.getTopLeft(name).dy;
      await t.drag(find.byType(CustomScrollView), const Offset(0, -200));
      await _settle(t);
      expect(t.getTopLeft(name).dy, lessThan(top), reason: status);
    }
  });
}
