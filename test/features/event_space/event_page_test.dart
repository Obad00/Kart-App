// Page d'un événement : affiche, identité, visibilité, onglets, liste
// intégrée. Données fictives.
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:file/local.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/network/api_client.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/core/theme/kart_tokens.dart';
import 'package:kart_app/features/event_space/ui/event_space_page.dart';
import 'package:kart_app/features/event_space/widgets/event_code_input.dart';
import 'package:kart_app/features/event_space/widgets/event_header.dart';
import 'package:kart_app/features/event_space/widgets/event_poster.dart';
import 'package:kart_app/features/explore/widgets/member_connect_button.dart';
import 'package:kart_app/shared/widgets/photo_viewer.dart';
import 'package:provider/provider.dart';
import 'package:kart_app/features/digital_card/providers/card_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

int _nextId = 7000;
late int _first;
int _count = 3;
bool _visible = true;
bool _team = false;
bool _locked = false;
bool _ended = false;
Map<String, dynamic> _event = {};
Map<String, dynamic> _content = {};
final _calls = <String>[];

const _full = {
  'sessions': [
    {'id': 1, 'title': 'Ouverture', 'type_label': 'Conférence', 'starts_at': '2027-01-16T09:30:00'},
    {'id': 2, 'title': 'Clôture', 'type_label': 'Conférence', 'starts_at': '2027-01-17T17:00:00'},
  ],
  'speakers': [
    {'id': 1, 'name': 'Moussa Exemple', 'job_title': 'Architecte'}
  ],
  'partners': [
    {'id': 1, 'name': 'Société Test'}
  ],
  'practical': {'address': 'CENTRE EXEMPLE, Rte Fictive - Dakar (Sénégal)', 'info': 'Entrée par la porte B.'},
};

class _Adapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    _calls.add('${o.method} ${o.path} ${o.queryParameters}');
    if (o.path.endsWith('/visibility')) _visible = (o.data as Map)['visible'] == true;
    Object body = {'data': <String, dynamic>{'networking_opt_in': _visible}};
    if (o.path.endsWith('/participants')) {
      final page = o.queryParameters['page'] as int, search = o.queryParameters['search'] as String? ?? '';
      final all = [
        for (var i = 0; i < _count; i++)
          {'id': _first + i, 'name': 'Personne $i', 'company': 'Société Test', 'card_slug': 'p$i', 'card_is_public': true, 'connection_status': 'none'}
      ].where((p) => (p['name']! as String).toLowerCase().contains(search)).toList();
      body = {
        'data': all.skip((page - 1) * 30).take(30).toList(),
        'meta': {'current_page': page, 'last_page': (all.length / 30).ceil().clamp(1, 99), 'total': all.length},
        'participants_access': 'list',
        'team_view': _team,
        'categories': ['Exposant'],
      };
    } else if (o.method == 'GET') {
      body = {
        'data': {
          'locked': _locked,
          'ended': _ended,
          'is_team': _team,
          'networking_enabled': true,
          'participants_access': _visible || _team ? 'list' : 'opt_in_required',
          'participation': _team ? null : {'networking_opt_in': _visible},
          'event': {'id': 1, 'name': 'Rencontres créatives', 'starts_at': '2027-01-16T09:00:00+00:00', 'ends_at': '2027-01-16T18:00:00+00:00', 'location': 'Centre Exemple', 'city': 'Dakar', 'organizer': {'name': 'Société Test'}, ..._event},
          'content': _content,
        }
      };
    }
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      Headers.contentTypeHeader: ['application/json']
    });
  }
}

const _top = Color(0xFFB91C1C), _bottom = Color(0xFF14532D);

/// Affiche aux dimensions lues dans son nom (« 1200x600.png ») : bord haut
/// rouge (blanc si le nom contient « blanche »), milieu orange, bord bas vert.
class _Images extends Fake implements BaseCacheManager {
  @override
  Stream<FileResponse> getFileStream(String url, {String? key, Map<String, String>? headers, bool withProgress = false}) async* {
    final size = RegExp(r'(\d+)x(\d+)').firstMatch(url)!;
    final width = int.parse(size[1]!), height = int.parse(size[2]!);
    final recorder = ui.PictureRecorder();
    final w = width.toDouble(), h = height.toDouble();
    Canvas(recorder)
      ..drawColor(Colors.orange, BlendMode.src)
      ..drawRect(Rect.fromLTWH(0, 0, w, h * 0.1), Paint()..color = url.contains('blanche') ? Colors.white : _top)
      // Un texte qui touche le bord ne change pas sa couleur.
      ..drawRect(Rect.fromLTWH(w * 0.2, 0, w * 0.3, h * 0.05), Paint()..color = Colors.black)
      ..drawRect(Rect.fromLTWH(0, h * 0.9, w, h * 0.1), Paint()..color = _bottom);
    final image = await recorder.endRecording().toImage(width, height);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = const LocalFileSystem().systemTempDirectory.createTempSync('affiche').childFile('a.png')..writeAsBytesSync(bytes!.buffer.asUint8List());
    yield FileInfo(file, FileSource.Cache, DateTime(2030), url);
  }
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _pump(WidgetTester t, {Size size = const Size(400, 860), double scale = 1, bool dark = false}) async {
  _first = _nextId;
  _nextId += 100;
  _calls.clear();
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(ChangeNotifierProvider(
    key: UniqueKey(),
    create: (_) => CardProvider(),
    child: MaterialApp(theme: dark ? AppTheme.dark() : AppTheme.light(), home: const EventSpacePage(eventId: 1)),
  ));
  await _settle(t);
}

final _scrollable = find.byType(Scrollable).first;
double _offset(WidgetTester t) => t.state<ScrollableState>(_scrollable).position.pixels;
Finder _tab(String name) => find.byKey(ValueKey('tab-$name'));
Future<void> _go(WidgetTester t, String name) async {
  await t.tap(_tab(name));
  await _settle(t);
}

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'), (_) async => null);
    ApiClient.dio.httpClientAdapter = _Adapter();
    CachedNetworkImageProvider.defaultCacheManager = _Images();
  });
  setUp(() {
    _count = 3;
    _visible = true;
    _team = _locked = _ended = false;
    _event = {};
    _content = _full;
  });

  Future<Rect> openPoster(WidgetTester t, String file, {bool dark = false}) async {
    _event = {'image_url': 'https://exemple.test/$file.png'};
    await _pump(t, dark: dark);
    final poster = find.descendant(of: find.byType(EventPoster), matching: find.byType(RawImage));
    for (var i = 0; i < 20 && poster.evaluate().isEmpty; i++) {
      await _settle(t);
    }
    await _settle(t);
    return t.getRect(poster);
  }

  Color barColor(WidgetTester t) => t.widget<Container>(find.byKey(const Key('event-top-color'))).color!;
  SystemUiOverlayStyle statusBar(WidgetTester t) =>
      t.widget<AnnotatedRegion<SystemUiOverlayStyle>>(find.byWidgetPredicate((w) => w is AnnotatedRegion<SystemUiOverlayStyle>).last).value;
  double sheetTop(WidgetTester t) => t.getTopLeft(find.byKey(const Key('event-sheet'))).dy;

  testWidgets('affiche horizontale : entière, d’un bord à l’autre, ses couleurs autour', (t) async {
    final image = await openPoster(t, '1200x600');
    expect((image.left, image.width, image.height), (0, 400, 200));
    // Sous la barre : les boutons ne cachent rien.
    expect(t.getRect(find.byTooltip('Plus')).bottom, lessThanOrEqualTo(image.top));
    expect(sheetTop(t), image.bottom);
    expect(barColor(t), _top);
    expect(statusBar(t), SystemUiOverlayStyle.light);
    final under = find.descendant(of: find.byType(EventPoster), matching: find.byWidgetPredicate((w) => w is ColoredBox && w.color == _bottom));
    expect(t.getRect(under).bottom, greaterThanOrEqualTo(image.bottom + EventPoster.corner));
  });

  testWidgets('affiche verticale : toute la largeur, la moitié de l’écran, entière au toucher', (t) async {
    final image = await openPoster(t, '600x1200');
    expect((image.left, image.width, image.height), (0, 400, 430));
    expect(sheetTop(t), image.bottom - EventPoster.corner);
    await t.tapAt(image.center);
    await _settle(t);
    expect(find.byType(PhotoViewer), findsOneWidget);
  });

  testWidgets('affiche blanche : heure et batterie en noir ; sans affiche : bleu nuit', (t) async {
    for (final dark in [false, true]) {
      await openPoster(t, 'blanche-1200x600', dark: dark);
      expect(barColor(t), Colors.white);
      expect(statusBar(t), SystemUiOverlayStyle.dark);
    }
    _event = {};
    await _pump(t);
    expect(barColor(t), KartTokens.night);
    expect(statusBar(t), SystemUiOverlayStyle.light);
  });

  testWidgets('identité : date et heure, adresse une seule fois, la plus complète', (t) async {
    _event = {'edition_label': '3ᵉ édition', 'registration_full': true};
    await _pump(t);
    for (final text in ['3e édition', 'Complet', 'Organisé par Société Test', '16 janv. 2027', '09:00 – 18:00', 'Itinéraire', '3 participants visibles']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.textContaining('Rte Fictive'), findsOneWidget);
    await _go(t, 'infos');
    expect(find.text('Entrée par la porte B.'), findsOneWidget);
    expect(find.textContaining('Rte Fictive'), findsOneWidget);
    expect(find.textContaining('Centre Exemple'), findsNothing);
    await t.scrollUntilVisible(find.text('Moussa Exemple'), 100, scrollable: _scrollable);
    // Terminé : « Complet » n'a plus de sens.
    _ended = true;
    await _pump(t);
    expect(find.text('Complet'), findsNothing);
  });

  testWidgets('onglets vides absents', (t) async {
    _content = {'practical': {'address': 'centre exemple dakar'}};
    await _pump(t);
    expect(_tab('participants'), findsOneWidget);
    expect(_tab('program'), findsNothing);
    expect(_tab('infos'), findsNothing);
  });

  testWidgets('onglets fixes en haut ; chacun garde sa position ; page courte sans saut', (t) async {
    _count = 40;
    await _pump(t);
    expect(find.byType(MemberConnectButton), findsWidgets);
    await t.drag(_scrollable, const Offset(0, -900));
    await _settle(t);
    final pinned = t.getTopLeft(_tab('participants')).dy;
    expect(pinned, 60);
    final list = _offset(t);
    await _go(t, 'program');
    expect(t.getTopLeft(_tab('program')).dy, pinned);
    expect(find.text('Samedi 16 janvier'), findsOneWidget);
    expect(find.text('Dimanche 17 janvier'), findsOneWidget);
    await _go(t, 'participants');
    expect(_offset(t), list);
    // Le nom est passé sous la barre : elle l'affiche.
    final title = find.ancestor(of: find.text('Rencontres créatives').first, matching: find.byType(AnimatedOpacity));
    expect(t.widget<AnimatedOpacity>(title.first).opacity, 1);
  });

  testWidgets('40 participants : page suivante au défilement, recherche, total inchangé', (t) async {
    _count = 40;
    await _pump(t);
    expect(find.text('40 participants visibles'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Personne 39'), 300, scrollable: _scrollable);
    expect(_calls.where((c) => c.contains('page: 2')), hasLength(1));
    await t.scrollUntilVisible(find.byType(TextField), -300, scrollable: _scrollable);
    await _settle(t);
    await t.enterText(find.byType(TextField), 'personne 7');
    await t.pump(const Duration(milliseconds: 500));
    await _settle(t);
    expect(find.text('Personne 7'), findsOneWidget);
    expect(find.text('Personne 8'), findsNothing);
    expect(t.getTopLeft(_tab('participants')).dy, greaterThanOrEqualTo(60));
    await t.drag(_scrollable, const Offset(0, 2000));
    await _settle(t);
    expect(find.text('40 participants visibles'), findsOneWidget);
  });

  testWidgets('aucun participant : message, ni visages ni recherche', (t) async {
    _count = 0;
    await _pump(t);
    expect(find.text("Aucun participant visible pour l'instant."), findsOneWidget);
    expect(find.byType(EventFaces), findsNothing);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('visibilité désactivée : aucune liste demandée ; l’interrupteur la rend', (t) async {
    _visible = false;
    await _pump(t);
    expect(_calls.where((c) => c.contains('/participants')), isEmpty);
    expect(find.byType(EventFaces), findsNothing);
    expect(find.text('Activer ma visibilité'), findsOneWidget);
    await t.tap(find.byType(Switch));
    await _settle(t);
    expect(find.text('Personne 0'), findsOneWidget);
    await t.tap(find.byType(Switch));
    await _settle(t);
    expect(find.text('Personne 0'), findsNothing);
    expect(find.text('Activer ma visibilité'), findsOneWidget);
  });

  testWidgets('organisateur : tous les inscrits, sans ligne de visibilité', (t) async {
    _team = true;
    await _pump(t);
    expect(find.text('Tous les inscrits'), findsOneWidget);
    expect(find.text('3 inscrits'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('tirer pour actualiser recharge la page et la liste', (t) async {
    await _pump(t);
    _calls.clear();
    await t.fling(_scrollable, const Offset(0, 500), 1500);
    await _settle(t);
    await _settle(t);
    expect(_calls.where((c) => c.startsWith('GET /event-space/1 ')), hasLength(1));
    expect(_calls.where((c) => c.contains('/participants')), hasLength(1));
  });

  testWidgets('sans accès : code à saisir, ni onglets ni liste ; terminé : message', (t) async {
    _locked = true;
    await _pump(t);
    expect(find.byType(EventCodeInput), findsOneWidget);
    expect(_tab('participants'), findsNothing);
    expect(_calls.where((c) => c.contains('/participants')), isEmpty);
    _ended = true;
    await _pump(t);
    expect(find.byType(EventCodeInput), findsNothing);
    expect(find.textContaining('Cet événement est terminé'), findsOneWidget);
  });

  testWidgets('petit écran, 130 %, deux thèmes : rien ne déborde, 44 px à toucher', (t) async {
    _count = 40;
    _event = {'edition_label': '3e édition', 'website_url': 'https://exemple.test', 'registration_full': true, 'name': 'Rencontres professionnelles des métiers créatifs et numériques de la région'};
    for (final dark in [false, true]) {
      await _pump(t, size: const Size(320, 640), scale: 1.3, dark: dark);
      final semantics = t.ensureSemantics();
      expect(t.takeException(), isNull);
      await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
      await t.scrollUntilVisible(_tab('program'), 150, scrollable: _scrollable);
      await _settle(t);
      for (final tab in ['program', 'infos', 'participants']) {
        await _go(t, tab);
        expect(t.takeException(), isNull, reason: tab);
        // La liste passe sous les onglets : une ligne à moitié cachée fausse
        // la mesure, on prend la taille du bouton.
        if (tab == 'participants') {
          expect(t.getSize(find.byType(MemberConnectButton).last).shortestSide, greaterThanOrEqualTo(44));
        } else {
          await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
        }
      }
      semantics.dispose();
    }
  });
}
