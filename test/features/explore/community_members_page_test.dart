// Page d'une communauté : en-tête, recherche, filtres, adhésion et mise en
// relation, dans les deux présentations. Données fictives.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/network/api_client.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/features/explore/models/community.dart';
import 'package:kart_app/features/explore/providers/connection_store.dart';
import 'package:kart_app/features/explore/ui/community_members_page.dart';
import 'package:kart_app/features/explore/widgets/community_member_views.dart';
import 'package:kart_app/shared/utils/filled_text.dart';

class _Api implements HttpClientAdapter {
  final calls = <String>[];
  bool joined = false;
  bool failJoin = false;

  Map<String, dynamic> _member(int id, String name, String job, String company, [String status = 'none']) => {
        'id': id, 'name': name, 'jobTitle': job, 'company': company, 'avatar': null,
        'cardSlug': 'p$id', 'connectionStatus': status,
        'connectionRequestId': status.startsWith('pending') ? id * 10 : null,
      };

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    calls.add('${o.method} ${o.path}');
    var code = 200;
    Object body = {'membersCount': 13};
    if (o.path.endsWith('/members')) {
      body = {
        'community': {'id': 1, 'name': 'Créatifs Fictifs', 'description': 'Entre créateurs.', 'color': '#002842', 'membersCount': 12, 'isJoined': joined},
        'data': [
          _member(1, 'Aïssatou Démo', 'Avocate', 'néant'),
          _member(2, 'Moussa Exemple', '-', 'Aucun', 'contact'),
          _member(3, 'Fatou Modèle', 'Styliste', 'Maison Test', 'pending_sent'),
          _member(4, 'Léa Essai', 'Graphiste', '', 'pending_received'),
        ],
      };
    } else if (o.path.endsWith('/join') && failJoin) {
      code = 500;
    }
    return ResponseBody.fromString(jsonEncode(body), code,
        headers: {Headers.contentTypeHeader: ['application/json']});
  }
}

void main() {
  late _Api api;
  late HttpClientAdapter before;

  setUp(() {
    api = _Api();
    before = ApiClient.dio.httpClientAdapter;
    ApiClient.dio.httpClientAdapter = api;
    ConnectionStore.instance = ConnectionStore();
  });
  tearDown(() => ApiClient.dio.httpClientAdapter = before);

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester t, {CommunityLayout layout = CommunityLayout.grid, ValueChanged<Community>? changed}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(412, 1400);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: CommunityMembersPage(
          communityId: 1, communityName: 'Créatifs Fictifs', layout: layout, onMembershipChanged: changed),
    ));
    await settle(t);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  }

  for (final layout in CommunityLayout.values) {
    testWidgets('${layout.name} : recherche sans accent et filtres', (t) async {
      await open(t, layout: layout);
      expect(find.text('Léa Essai'), findsOneWidget);

      await t.enterText(find.byType(TextField), 'aissatou');
      await t.pump();
      expect(find.text('Aïssatou Démo'), findsOneWidget);
      expect(find.text('Léa Essai'), findsNothing);

      await t.enterText(find.byType(TextField), 'zoologue');
      await t.pump();
      expect(find.text('Aucun membre trouvé pour « zoologue ».'), findsOneWidget);
      await t.tap(find.text('Voir tous les membres'));
      await t.pump();

      await t.tap(find.text('Mes contacts'));
      await t.pump();
      expect(find.text('Moussa Exemple'), findsOneWidget);
      expect(find.text('Fatou Modèle'), findsNothing);
      await t.tap(find.text('À découvrir'));
      await t.pump();
      expect(find.text('Moussa Exemple'), findsNothing);
      expect(find.text('Fatou Modèle'), findsOneWidget);
      await close(t);
    });

    testWidgets('${layout.name} : valeurs vides masquées, boutons nommés, 44 px', (t) async {
      final semantics = t.ensureSemantics();
      await open(t, layout: layout);
      expect(find.textContaining('néant'), findsNothing);
      expect(find.textContaining('Aucun'), findsNothing);
      expect(find.text('-'), findsNothing);
      expect(find.bySemanticsLabel('Se connecter avec Aïssatou Démo'), findsOneWidget);
      expect(find.bySemanticsLabel('Répondre à la demande de Léa Essai'), findsOneWidget);
      await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
      semantics.dispose();
      await close(t);
    });

    testWidgets('${layout.name} : un changement fait ailleurs se voit ici', (t) async {
      await open(t, layout: layout);
      final store = ConnectionStore.instance;
      store.absorb(store.stamp(), {1: ConnectionLink.contact});
      await t.tap(find.text('Mes contacts'));
      await t.pump();
      expect(find.text('Aïssatou Démo'), findsOneWidget);
      await close(t);
    });
  }

  testWidgets('voisins sans photo : jamais la même couleur', (t) async {
    await open(t);
    final colors = t.widgetList<MemberPhoto>(find.byType(MemberPhoto)).map((p) => p.color).toList();
    expect(colors, hasLength(4));
    expect(colors[0], isNot(colors[1]));
    expect(colors[0], isNot(colors[2]));
    expect(colors[1], isNot(colors[3]));
    expect(colors[2], isNot(colors[3]));
    await close(t);
  });

  testWidgets('rejoindre met à jour la page et prévient Explorer', (t) async {
    Community? told;
    await open(t, changed: (c) => told = c);
    await t.tap(find.text('Rejoindre'));
    await settle(t);
    expect(find.text('Membre'), findsOneWidget);
    expect(find.text('13 membres'), findsOneWidget);
    expect(told?.isJoined, isTrue);
    await close(t);
  });

  testWidgets('échec : « Rejoindre » reste', (t) async {
    api.failJoin = true;
    await open(t);
    await t.tap(find.text('Rejoindre'));
    await settle(t);
    expect(find.text('Rejoindre'), findsOneWidget);
    expect(find.text('Action impossible'), findsOneWidget);
    await close(t);
  });

  testWidgets('quitter demande une confirmation', (t) async {
    api.joined = true;
    await open(t);
    Future<void> menu() async {
      await t.tap(find.byIcon(Icons.more_horiz_rounded));
      await settle(t);
      await t.tap(find.text('Quitter la communauté'));
      await settle(t);
    }

    await menu();
    await t.tap(find.text('Annuler'));
    await settle(t);
    expect(api.calls.where((c) => c.startsWith('DELETE')), isEmpty);
    await menu();
    await t.tap(find.text('Quitter'));
    await settle(t);
    expect(api.calls.where((c) => c.startsWith('DELETE')), hasLength(1));
    expect(find.text('Rejoindre'), findsOneWidget);
    await close(t);
  });

  test('valeurs qui ne disent rien', () {
    for (final empty in [null, '', ' ', '-', '—', 'Néant', 'aucun', 'AUCUNE', 'N/A']) {
      expect(filledText(empty), isNull, reason: '$empty');
    }
    expect(filledText(' Avocate '), 'Avocate');
    expect(filledText('محام'), 'محام');
  });
}
