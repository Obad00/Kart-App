// État de connexion unique : mise à jour immédiate, retour en arrière si
// l'API échoue, double appui, réponses périmées. Données fictives.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kart_app/features/digital_card/providers/card_provider.dart';
import 'package:kart_app/features/explore/models/connection_request_item.dart';
import 'package:kart_app/features/explore/models/explore_user.dart';
import 'package:kart_app/features/explore/providers/connection_store.dart';
import 'package:kart_app/features/explore/services/explore_service.dart';
import 'package:kart_app/features/explore/ui/my_requests_page.dart';
import 'package:kart_app/features/explore/widgets/connect_action_button.dart';

ConnectionRequestItem request(int id, int userId, {String status = 'pending', bool received = true, bool scan = false}) =>
    ConnectionRequestItem.fromJson({
      'id': id,
      'direction': received ? 'received' : 'sent',
      'status': status,
      if (scan) 'closedByScan': true,
      'otherUser': {'id': userId, 'name': 'Personne $userId'},
    });

class FakeService extends ExploreService {
  List<ConnectionRequestItem> items = [];
  Completer<void>? gate;
  Object? failure;
  bool fromNetwork = true;
  String? finalStatus;
  ({int? id, int? senderId, String status}) created = (id: 50, senderId: 1, status: 'pending');
  int calls = 0;

  Future<void> _wait() async {
    calls++;
    if (gate != null) await gate!.future;
    if (failure != null) throw failure!;
  }

  @override
  Future<({List<ConnectionRequestItem> items, bool fromNetwork})> fetchRequests() async => (items: items, fromNetwork: fromNetwork);

  @override
  Future<({int? id, int? senderId, String status})> connect(int userId) async {
    await _wait();
    return created;
  }

  @override
  Future<String?> respond(int requestId, String action) async {
    await _wait();
    return finalStatus;
  }

  @override
  Future<void> cancel(int requestId) => _wait();
}

void main() {
  late FakeService api;
  late ConnectionStore store;

  setUp(() {
    api = FakeService();
    store = ConnectionStore.instance = ConnectionStore(service: api);
  });

  test('accepter : contact partout aussitôt, compteur à jour, contacts rechargés', () async {
    api.items = [request(10, 2), request(11, 3)];
    var reloads = 0;
    store.onContactAdded = () => reloads++;
    await store.refresh();
    expect(store.pendingReceivedCount, 2);

    api.gate = Completer();
    final action = store.respond(2, 10, accept: true);
    // Avant la réponse du serveur.
    expect(store.linkOf(2).status, ConnectionStatus.contact);
    expect(store.pendingReceivedCount, 1);
    expect(store.displayStatus(store.requests.first), 'accepted');

    api.gate!.complete();
    expect((await action).ok, isTrue);
    expect(reloads, 1);
    expect(store.hiddenFromDiscovery(2), isTrue);
  });

  test('échec : état, ligne et compteur d’avant, message du serveur', () async {
    api.items = [request(10, 2), request(11, 3)];
    await store.refresh();
    api.failure = DioException(requestOptions: RequestOptions(path: '/connection-requests/10/accept'));

    final outcome = await store.respond(2, 10, accept: true);

    expect(outcome.error, contains('réseau'));
    expect(store.linkOf(2), const ConnectionLink(ConnectionStatus.pendingReceived, 10));
    expect(store.requests.map((r) => r.id), [10, 11]);
    expect(store.pendingReceivedCount, 2);
    expect(store.isBusy(2), isFalse);
  });

  test('double appui : un seul envoi', () async {
    api.gate = Completer();
    final first = store.send(2);
    final second = await store.send(2);
    expect(second.ignored, isTrue);
    api.gate!.complete();
    await first;
    expect(api.calls, 1);
    expect(store.linkOf(2), const ConnectionLink(ConnectionStatus.pendingSent, 50));
  });

  test('envoyer alors que l’autre l’a déjà fait : demande reçue ; déjà refusée : message', () async {
    api.created = (id: 60, senderId: 2, status: 'pending');
    await store.send(2);
    expect(store.linkOf(2), const ConnectionLink(ConnectionStatus.pendingReceived, 60));

    api.created = (id: 61, senderId: 1, status: 'declined');
    final outcome = await store.send(3);
    expect(outcome.error, contains('déjà été envoyée'));
    expect(store.linkOf(3).status, ConnectionStatus.none);
  });

  test('demande déjà traitée ailleurs : l’état du serveur l’emporte', () async {
    api.items = [request(10, 2)];
    await store.refresh();
    api.finalStatus = 'accepted';
    final outcome = await store.respond(2, 10, accept: false);
    expect(outcome.link.status, ConnectionStatus.contact);
  });

  test('réponse partie avant une action, ou venue du cache : ignorée', () async {
    final old = store.stamp();
    await store.send(2);
    store.absorb(old, {2: ConnectionLink.none});
    expect(store.linkOf(2).status, ConnectionStatus.pendingSent);
    store.absorb(store.stamp(), {2: ConnectionLink.none}, fromNetwork: false);
    expect(store.linkOf(2).status, ConnectionStatus.pendingSent);
    store.absorb(store.stamp(), {2: ConnectionLink.contact});
    expect(store.linkOf(2).status, ConnectionStatus.contact);
  });

  test('serveur actuel : contact par scan, demande encore en attente => Connectés', () async {
    api.items = [request(10, 2)];
    await store.refresh();
    store.absorbContacts(store.stamp(), [2]);
    await store.refresh();
    expect(store.linkOf(2).status, ConnectionStatus.contact);
    expect(store.displayStatus(store.requests.single), 'connected');
    expect(store.pendingReceivedCount, 0);
  });

  test('serveur corrigé : fermée par un scan => Connectés, sinon Acceptée', () async {
    api.items = [request(10, 2, status: 'accepted', scan: true), request(11, 3, status: 'accepted')];
    await store.refresh();
    expect(store.requests.map(store.displayStatus), ['connected', 'accepted']);
  });

  test('contact supprimé : on peut de nouveau se connecter', () async {
    store.absorbContacts(store.stamp(), [2]);
    store.contactRemoved(2);
    expect(store.linkOf(2).status, ConnectionStatus.none);
    // Un contact retiré ailleurs disparaît avec la liste suivante.
    store.absorb(store.stamp(), {3: ConnectionLink.contact});
    store.absorbContacts(store.stamp(), [9]);
    expect(store.linkOf(3).status, ConnectionStatus.none);
  });

  test('demande retirée par l’autre personne : plus en attente au retour dans l’app', () async {
    api.items = [request(10, 2)];
    await store.refresh();
    api.items = [];
    await store.refresh();
    expect(store.linkOf(2).status, ConnectionStatus.none);
    expect(store.pendingReceivedCount, 0);
  });

  test('déconnexion pendant un envoi : rien ne passe au compte suivant', () async {
    api.gate = Completer();
    final action = store.send(2);
    store.reset();
    api.gate!.complete();
    expect((await action).ignored, isTrue);
    expect(store.linkOf(2).status, ConnectionStatus.none);
  });

  testWidgets('deux boutons de la même personne changent ensemble', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Column(children: [
          ConnectActionButton(userId: 2, userName: 'Awa', initialStatus: ConnectionStatus.pendingReceived, initialRequestId: 10),
          SizedBox(
            height: 52,
            child: ConnectActionButton(userId: 2, userName: 'Awa', initialStatus: ConnectionStatus.pendingReceived, initialRequestId: 10, fullWidth: true),
          ),
        ]),
      ),
    ));
    expect(find.text('Refuser'), findsOneWidget);
    await tester.tap(find.text('Accepter'));
    await tester.pump();
    expect(find.text('Contact'), findsNWidgets(2));
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('Mes demandes : filtres et libellés', (tester) async {
    api.items = [request(10, 2), request(11, 3, status: 'accepted', scan: true), request(12, 4, status: 'declined')];
    await tester.pumpWidget(ChangeNotifierProvider<CardProvider>(create: (_) => CardProvider(), child: const MaterialApp(home: MyRequestsPage())));
    await tester.pumpAndSettle();
    expect(find.text('Connectés'), findsOneWidget);
    expect(find.text('Refusée'), findsOneWidget);
    await tester.tap(find.text('En attente'));
    await tester.pumpAndSettle();
    expect(find.text('Personne 2'), findsOneWidget);
    expect(find.text('Personne 3'), findsNothing);
    await tester.tap(find.text('Acceptées'));
    await tester.pumpAndSettle();
    expect(find.text('Personne 3'), findsOneWidget);
  });
}
