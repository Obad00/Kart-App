// Étiquette du groupe, menu « … », coordonnées et ouverture depuis un
// événement. Données fictives.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/network/api_client.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/core/theme/kart_buttons.dart';
import 'package:kart_app/core/theme/kart_tokens.dart';
import 'package:kart_app/features/auth/models/user.dart';
import 'package:kart_app/features/auth/providers/auth_provider.dart';
import 'package:kart_app/features/company_community/utils/phone_display.dart';
import 'package:kart_app/features/contacts/providers/contacts_provider.dart';
import 'package:kart_app/features/contacts/providers/highlight_provider.dart';
import 'package:kart_app/features/event_space/ui/event_participants_page.dart';
import 'package:kart_app/features/event_space/widgets/report_sheet.dart';
import 'package:kart_app/features/explore/models/explore_user.dart';
import 'package:kart_app/features/explore/providers/connection_store.dart';
import 'package:kart_app/features/public_card/ui/public_card_page.dart';
import 'package:kart_app/features/public_card/widgets/group_pin.dart';
import 'package:kart_app/features/public_card/widgets/sparse_profile_view.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Auth extends AuthProvider {
  _Auth() {
    user = User(id: 1, firstname: 'Awa', lastname: 'Exemple', email: 'awa@example.test', plan: 'pro');
  }
}

int _nextId = 9000;
String? _group;
bool _team = false;
bool _saved = true;
Map<String, dynamic> _card = {};
List<Map<String, dynamic>> _people = [];
final _calls = <String>[];
String? _copied;

Map<String, dynamic> _contact() => {'id': 5, 'linked_user_id': _card['user_id'], 'fullname': 'Fatou Modèle', 'card_slug': 'fatou', 'highlight_id': _group == null ? null : 3};

class _Adapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    _calls.add('${o.method} ${o.path}');
    final body = switch (o.path) {
      final p when p.contains('grouped-by-highlight') => [
          {'highlight': _group == null ? null : {'id': 3, 'name': _group}, 'contacts': [if (_saved) _contact()]}
        ],
      final p when p.contains('/participants') => {
          'data': _people,
          'meta': {'current_page': 1, 'last_page': 1},
          'participants_access': 'list',
          'team_view': _team,
          'categories': [],
        },
      final p when p.contains('/cards/') => _card,
      _ => {'data': []},
    };
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      Headers.contentTypeHeader: ['application/json']
    });
  }
}

Map<String, dynamic> _person({String status = 'none', bool full = false}) => {
      'user_id': _nextId++,
      'slug': 'fatou',
      'fullname': 'Fatou Modèle',
      'job_title': 'Commerciale',
      'company': 'Société Test',
      'connection_status': status,
      'activated_fields': ['email', 'phone'],
      'fields': {'email': 'fatou@example.test', 'phone': '700000000', if (full) 'linkedin': 'https://linkedin.com/in/fatou'},
      if (full) ...{
        'bio': 'Bio fictive.',
        'skills': ['Vente'],
        'interests': ['Photo'],
      },
    };

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _pump(WidgetTester t, Widget home, {bool dark = false, Size size = const Size(400, 860), double scale = 1}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  _calls.clear();
  await t.pumpWidget(MultiProvider(
    key: UniqueKey(),
    providers: [
      ChangeNotifierProvider<AuthProvider>(create: (_) => _Auth()),
      ChangeNotifierProvider(create: (_) => HighlightProvider()),
      ChangeNotifierProvider(create: (_) => ContactsProvider()..fetchGroupedContacts()),
    ],
    child: MaterialApp(theme: dark ? AppTheme.dark() : AppTheme.light(), home: home),
  ));
  await _settle(t);
}

final _pin = find.byType(GroupPin);
BoxDecoration _pinBox(WidgetTester t) => t.widget<Container>(find.descendant(of: _pin, matching: find.byType(Container))).decoration! as BoxDecoration;

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'), (_) async => null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') _copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    ApiClient.dio.httpClientAdapter = _Adapter();
  });
  setUp(() {
    _group = 'Amis';
    _team = false;
    _saved = true;
    _people = [];
  });

  double ratio(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return ((x > y ? x : y) + .05) / ((x > y ? y : x) + .05);
  }

  for (final dark in [false, true]) {
    for (final full in [false, true]) {
      testWidgets('étiquette jaune, ${full ? 'page complète' : 'grande photo'}, ${dark ? 'sombre' : 'clair'}', (t) async {
        _card = _person(status: 'contact', full: full);
        await _pump(t, const PublicCardPage(slug: 'fatou', contactId: 5), dark: dark);
        expect(find.byType(SparseProfileView), full ? findsNothing : findsOneWidget);
        expect(find.text('Amis'), findsOneWidget);
        expect(_pinBox(t).color, GroupPin.yellow);
        final color = t.widget<Text>(find.text('Amis')).style!.color!;
        expect(color, KartTokens.night);
        expect(ratio(color, GroupPin.yellow), greaterThan(4.5));
        expect(t.getSize(_pin).height, greaterThanOrEqualTo(44));
        await t.tap(_pin);
        await _settle(t);
        expect(find.text('Choisir un groupe'), findsOneWidget);
      });
    }
  }

  testWidgets('sans groupe : neutre ; personne hors contacts : pas d’étiquette', (t) async {
    _group = null;
    _card = _person(status: 'contact');
    await _pump(t, const PublicCardPage(slug: 'fatou', contactId: 5));
    expect(find.text(GroupPin.emptyLabel), findsOneWidget);
    expect(_pinBox(t).color, isNot(GroupPin.yellow));
    _saved = false;
    _card = _person();
    await _pump(t, const PublicCardPage(slug: 'inconnue'));
    expect(_pin, findsNothing);
  });

  testWidgets('à cheval sur la feuille, au-dessus du nom, et suit le défilement', (t) async {
    _group = 'Rencontres professionnelles des métiers créatifs de la région';
    for (final scale in [1.0, 1.3]) {
      _card = _person(status: 'contact');
      await _pump(t, const PublicCardPage(slug: 'fatou', contactId: 5), size: const Size(320, 560), scale: scale);
      expect(t.takeException(), isNull);
      final name = find.text('Fatou Modèle');
      final before = t.getRect(_pin);
      expect(before.right, 300);
      expect(before.width, lessThanOrEqualTo(GroupPin.maxWidth));
      expect(before.bottom, lessThanOrEqualTo(t.getTopLeft(name).dy));
      expect(before.top, greaterThan(t.getRect(find.byTooltip('Plus')).bottom));
      await t.drag(find.byType(CustomScrollView), const Offset(0, -40));
      await _settle(t);
      expect(t.getTopLeft(name.first).dy - t.getTopLeft(_pin).dy, closeTo(t.getSize(_pin).height / 2 + 28, 1));
      expect(t.getRect(_pin).top, lessThan(before.top));
    }
  });

  testWidgets('menu : Signaler, puis Bloquer en rouge avec son effet réel', (t) async {
    for (final full in [false, true]) {
      _card = _person(full: full);
      await _pump(t, const PublicCardPage(slug: 'fatou'));
      expect(t.getSize(find.byTooltip('Plus')).shortestSide, greaterThanOrEqualTo(44));
      await t.tap(find.byTooltip('Plus'));
      await _settle(t);
      expect(find.text(reportHint), findsOneWidget);
      expect(find.text(blockEffect), findsOneWidget);
      await t.tap(find.text('Bloquer'));
      await _settle(t);
      expect(find.text('Bloquer Fatou Modèle ?'), findsOneWidget);
    }
  });

  testWidgets('coordonnées : numéro mis en forme, copie de la donnée enregistrée', (t) async {
    for (final full in [false, true]) {
      _copied = null;
      _card = _person(status: 'contact', full: full);
      await _pump(t, const PublicCardPage(slug: 'fatou', contactId: 5));
      for (final text in ['Email', 'fatou@example.test', 'Téléphone', '70 000 00 00']) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      final copy = find.byTooltip('Copier').last;
      await t.ensureVisible(copy);
      await _settle(t);
      await t.tap(copy);
      await _settle(t);
      expect(_copied, '700000000');
      expect(find.text('Numéro copié'), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
      await _settle(t);
    }
  });

  test('indicatif affiché seulement s’il est enregistré', () {
    expect(formatPhoneForDisplay('+221700000000', addCountryCode: false), '+221 70 000 00 00');
    expect(formatPhoneForDisplay('00221 70 000 00 00', addCountryCode: false), '+221 70 000 00 00');
    expect(formatPhoneForDisplay('70-000-00-00', addCountryCode: false), '70 000 00 00');
    expect(formatPhoneForDisplay('+33 6 00 00 01 34', addCountryCode: false), '+33 6 00 00 01 34');
  });

  testWidgets('Contacter et Partager : forme commune des boutons', (t) async {
    _card = _person(status: 'contact');
    await _pump(t, const PublicCardPage(slug: 'fatou'));
    for (final label in ['Contacter', 'Partager']) {
      final material = t.widget<Material>(find.ancestor(of: find.text(label), matching: find.byType(Material)).first);
      expect((material.shape! as RoundedRectangleBorder).borderRadius, KartButtons.borderRadius, reason: label);
    }
  });

  testWidgets('ouvrir un profil n’enregistre aucun scan', (t) async {
    _card = _person();
    await _pump(t, const PublicCardPage(slug: 'fatou'));
    expect(_calls.where((c) => c.contains('/cards/')), ['GET /cards/fatou']);
  });

  group('participants', () {
    setUp(() => _saved = false);
    Map<String, dynamic> row(int id, String name, {bool public = true}) =>
        {'id': id, 'name': name, 'company': 'Société Test', 'category': 'Exposant', 'card_slug': public ? 'p$id' : null, 'card_is_public': public, 'connection_status': 'none'};
    const page = EventParticipantsPage(eventId: 1, eventName: 'Rencontres');

    testWidgets('carte publique : profil direct ; retour à la même place, même recherche, état à jour', (t) async {
      final first = _nextId;
      _nextId += 40;
      _people = [for (var i = 0; i < 40; i++) row(first + i, 'Personne $i')];
      await _pump(t, page);
      await t.enterText(find.byType(TextField), 'pers');
      await t.pump(const Duration(milliseconds: 500));
      await _settle(t);
      await t.scrollUntilVisible(find.text('Personne 20'), 200, scrollable: find.byType(Scrollable).last);
      await _settle(t);
      final place = t.getTopLeft(find.text('Personne 20'));
      _card = {..._person(), 'user_id': first + 20, 'fullname': 'Personne 20'};
      _calls.clear();
      await t.tap(find.text('Personne 20'));
      await _settle(t);
      expect(find.byType(PublicCardPage), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Exposant'), findsOneWidget);
      expect(find.text('fatou@example.test'), findsNothing);
      ConnectionStore.instance.absorb(ConnectionStore.instance.stamp(), {first + 20: const ConnectionLink(ConnectionStatus.contact)});
      await t.tap(find.byTooltip('Retour'));
      await _settle(t);
      expect(t.getTopLeft(find.text('Personne 20')), place);
      expect(find.text('pers'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      expect(_calls.where((c) => c.contains('/participants')), isEmpty);
    });

    testWidgets('personne bloquée depuis son profil : retirée de la liste', (t) async {
      final id = _nextId++;
      _people = [row(id, 'Personne A'), row(_nextId++, 'Personne B')];
      await _pump(t, page);
      _card = {..._person(), 'user_id': id, 'fullname': 'Personne A'};
      await t.tap(find.text('Personne A'));
      await _settle(t);
      await t.tap(find.byTooltip('Plus'));
      await _settle(t);
      await t.tap(find.text('Bloquer'));
      await _settle(t);
      await t.tap(find.text('Bloquer').last);
      await _settle(t);
      expect(find.byType(PublicCardPage), findsNothing);
      expect(find.text('Personne A'), findsNothing);
      expect(find.text('Personne B'), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
      await _settle(t);
    });

    testWidgets('carte privée ou équipe organisatrice : petite fiche', (t) async {
      for (final team in [false, true]) {
        _team = team;
        _people = [row(_nextId++, 'Personne C', public: team)];
        await _pump(t, page);
        await t.tap(find.text('Personne C'));
        await _settle(t);
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(find.byType(PublicCardPage), findsNothing);
        expect(find.text('Voir la carte'), team ? findsOneWidget : findsNothing);
      }
    });
  });
}
