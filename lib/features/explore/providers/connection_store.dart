import 'package:dio/dio.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:flutter/foundation.dart';

import '../models/connection_request_item.dart';
import '../models/explore_user.dart';
import '../services/explore_service.dart';

/// Relation avec une personne : statut et demande en attente éventuelle.
@immutable
class ConnectionLink {
  final ConnectionStatus status;
  final int? requestId;

  const ConnectionLink(this.status, [this.requestId]);

  static const none = ConnectionLink(ConnectionStatus.none);
  static const contact = ConnectionLink(ConnectionStatus.contact);

  @override
  bool operator ==(Object other) =>
      other is ConnectionLink && other.status == status && other.requestId == requestId;

  @override
  int get hashCode => Object.hash(status, requestId);
}

/// Résultat d'une action. [ignored] : second appui pendant l'envoi.
class ConnectionOutcome {
  final ConnectionLink link;
  final String? error;
  final bool ignored;

  const ConnectionOutcome(this.link, {this.error, this.ignored = false});

  bool get ok => error == null && !ignored;
}

class _Entry {
  final ConnectionLink link;
  final int changedAt;

  const _Entry(this.link, this.changedAt);
}

/// UN état de connexion par personne, lu par tous les écrans : Mes demandes,
/// profil, Explorer, communautés, participants, contacts et compteur.
///
/// - Une action change l'état tout de suite ; si l'API échoue, l'état d'avant
///   revient et [ConnectionOutcome.error] porte le message à afficher.
/// - Chaque réponse du serveur corrige l'état ([absorb]), sauf si elle est
///   partie AVANT le dernier changement (réponse périmée) ou si elle vient du
///   cache hors ligne.
/// - Un contact l'emporte toujours sur une demande en attente : un scan a pu
///   mettre les deux personnes en contact sans fermer la demande.
class ConnectionStore extends ChangeNotifier {
  ConnectionStore({ExploreService? service}) : _service = service;

  /// Une seule instance dans l'app, comme ApiClient.
  static ConnectionStore instance = ConnectionStore();

  ExploreService? _service;
  ExploreService get _api => _service ??= ExploreService();

  /// Un contact vient d'apparaître : la liste des contacts doit se recharger.
  VoidCallback? onContactAdded;

  final Map<int, _Entry> _entries = {};
  final Set<int> _contactIds = {};
  final Set<int> _busy = {};
  final Set<int> _declinedHere = {};
  int _clock = 0;
  int _session = 0;

  List<ConnectionRequestItem> _requests = const [];
  bool requestsLoaded = false;
  bool requestsFailed = false;
  Future<void>? _refreshing;

  /// À prendre AVANT une requête, à rendre à [absorb] avec sa réponse.
  int stamp() => ++_clock;

  static bool isFromNetwork(Response response) =>
      response.extra[CacheResponse.fromNetwork] != false;

  bool isBusy(int userId) => _busy.contains(userId);

  /// État connu ; à défaut, ce que l'écran a reçu du serveur.
  ConnectionLink linkOf(int userId,
      {ConnectionStatus fallback = ConnectionStatus.none, int? fallbackRequestId}) {
    final link = _entries[userId]?.link;
    if (_contactIds.contains(userId)) return ConnectionLink.contact;
    return link ?? ConnectionLink(fallback, fallbackRequestId);
  }

  /// Explorer ne propose plus un contact, ni une personne refusée à l'instant.
  bool hiddenFromDiscovery(int userId) =>
      _declinedHere.contains(userId) || linkOf(userId).status == ConnectionStatus.contact;

  /// Demandes, la plus récente en premier.
  List<ConnectionRequestItem> get requests => _requests;

  /// Statut à afficher pour une demande : pending | accepted | declined |
  /// connected (en contact sans que la personne ait accepté elle-même).
  String displayStatus(ConnectionRequestItem item) {
    if (item.status == 'accepted') return item.closedByScan ? 'connected' : 'accepted';
    return linkOf(item.otherUser.id).status == ConnectionStatus.contact ? 'connected' : item.status;
  }

  /// Demandes reçues qui attendent vraiment une réponse.
  int get pendingReceivedCount => _requests
      .where((r) => r.direction == RequestDirection.received && displayStatus(r) == 'pending')
      .length;

  void _set(int userId, ConnectionLink link, int at) {
    _entries[userId] = _Entry(link, at);
  }

  /// Statuts lus par un écran dans une réponse du serveur.
  void absorb(int stamp, Map<int, ConnectionLink> seen, {bool fromNetwork = true}) {
    var changed = false;
    var added = false;
    seen.forEach((userId, link) {
      if (_busy.contains(userId)) return;
      final entry = _entries[userId];
      if (entry != null && (!fromNetwork || entry.changedAt > stamp)) return;
      if (link.status == ConnectionStatus.contact &&
          entry != null &&
          entry.link.status != ConnectionStatus.contact &&
          !_contactIds.contains(userId)) {
        added = true;
      }
      if (entry?.link != link) changed = true;
      _set(userId, link, stamp);
    });
    if (changed) notifyListeners();
    if (added) onContactAdded?.call();
  }

  /// Liste complète de mes contacts : elle fait foi pour « contact ».
  void absorbContacts(int stamp, Iterable<int> linkedUserIds, {bool fromNetwork = true}) {
    if (!fromNetwork && _contactIds.isNotEmpty) return;
    final ids = linkedUserIds.toSet();
    // Accepté après le départ de la requête : absent de cette réponse.
    ids.addAll(_contactIds.where((id) => (_entries[id]?.changedAt ?? 0) > stamp));
    if (fromNetwork) {
      for (final entry in _entries.entries.toList()) {
        final stale = entry.value.link.status == ConnectionStatus.contact &&
            !ids.contains(entry.key) &&
            !_busy.contains(entry.key) &&
            entry.value.changedAt <= stamp;
        if (stale) _set(entry.key, ConnectionLink.none, stamp);
      }
      // Supprimé pendant la requête : ne pas le faire revenir.
      ids.removeWhere((id) {
        final entry = _entries[id];
        return entry != null && entry.changedAt > stamp && entry.link.status == ConnectionStatus.none;
      });
    }
    if (setEquals(ids, _contactIds)) return;
    _contactIds
      ..clear()
      ..addAll(ids);
    notifyListeners();
  }

  /// Contact supprimé : le serveur supprime aussi la demande.
  void contactRemoved(int userId) {
    _contactIds.remove(userId);
    _set(userId, ConnectionLink.none, stamp());
    _requests = _requests.where((r) => r.otherUser.id != userId).toList();
    notifyListeners();
  }

  /// Relit les demandes : ouverture, retour dans l'app, notification.
  Future<void> refresh() => _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<void> _refresh() async {
    final session = _session;
    final at = stamp();
    try {
      final result = await _api.fetchRequests();
      if (session != _session) return;
      requestsFailed = false;
      if (!result.fromNetwork && requestsLoaded) return;
      final seen = <int, ConnectionLink>{};
      for (final r in result.items) {
        seen[r.otherUser.id] = switch (r.status) {
          'accepted' => ConnectionLink.contact,
          'declined' => ConnectionLink.none,
          _ => ConnectionLink(
              r.direction == RequestDirection.received
                  ? ConnectionStatus.pendingReceived
                  : ConnectionStatus.pendingSent,
              r.id),
        };
      }
      if (result.fromNetwork) {
        // Demande annulée ou retirée par l'autre personne.
        for (final entry in _entries.entries) {
          final pending = entry.value.link.status == ConnectionStatus.pendingSent ||
              entry.value.link.status == ConnectionStatus.pendingReceived;
          if (pending) seen.putIfAbsent(entry.key, () => ConnectionLink.none);
        }
        // Un contact connu le reste : une demande encore « en attente » ou
        // refusée ne dit rien du contact créé par un scan.
        seen.removeWhere((id, link) =>
            link.status != ConnectionStatus.contact &&
            linkOf(id).status == ConnectionStatus.contact);
      }
      // Réponse partie avant une action : garder la ligne déjà mise à jour.
      _requests = [
        for (final r in result.items)
          (_entries[r.otherUser.id]?.changedAt ?? 0) > at || _busy.contains(r.otherUser.id)
              ? _requests.firstWhere((known) => known.id == r.id, orElse: () => r)
              : r,
      ];
      requestsLoaded = true;
      absorb(at, seen, fromNetwork: result.fromNetwork);
    } catch (e) {
      debugPrint('❌ Erreur refresh (demandes): $e');
      if (session != _session) return;
      requestsFailed = true;
    }
    notifyListeners();
  }

  Future<ConnectionOutcome> send(int userId) => _act(
        userId,
        const ConnectionLink(ConnectionStatus.pendingSent),
        () async {
          final request = await _api.connect(userId);
          if (request.status == 'accepted') return ConnectionLink.contact;
          // Demande déjà refusée par le passé : le serveur n'en recrée pas.
          if (request.status == 'declined') {
            throw const _Refused('Une demande a déjà été envoyée précédemment.');
          }
          return ConnectionLink(
            request.senderId == userId ? ConnectionStatus.pendingReceived : ConnectionStatus.pendingSent,
            request.id,
          );
        },
      );

  Future<ConnectionOutcome> cancel(int userId, int requestId) => _act(
        userId,
        ConnectionLink.none,
        () async {
          await _api.cancel(requestId);
          return ConnectionLink.none;
        },
        requests: (list) => list.where((r) => r.id != requestId).toList(),
      );

  Future<ConnectionOutcome> respond(int userId, int requestId, {required bool accept}) => _act(
        userId,
        accept ? ConnectionLink.contact : ConnectionLink.none,
        () async {
          // Déjà traitée ailleurs (email, scan) : l'état du serveur fait foi.
          final status = await _api.respond(requestId, accept ? 'accept' : 'decline');
          final accepted = status == null ? accept : status == 'accepted';
          if (!accepted) _declinedHere.add(userId);
          _requests = _withStatus(_requests, requestId, accepted ? 'accepted' : 'declined');
          return accepted ? ConnectionLink.contact : ConnectionLink.none;
        },
        requests: (list) => _withStatus(list, requestId, accept ? 'accepted' : 'declined'),
      );

  List<ConnectionRequestItem> _withStatus(List<ConnectionRequestItem> list, int id, String status) =>
      [for (final r in list) r.id == id && r.status != status ? r.copyWith(status: status) : r];

  Future<ConnectionOutcome> _act(
    int userId,
    ConnectionLink optimistic,
    Future<ConnectionLink> Function() call, {
    List<ConnectionRequestItem> Function(List<ConnectionRequestItem>)? requests,
  }) async {
    if (!_busy.add(userId)) return ConnectionOutcome(linkOf(userId), ignored: true);
    final session = _session;
    final before = _entries[userId];
    final rowsBefore = {for (final r in _requests.where((r) => r.otherUser.id == userId)) _requests.indexOf(r): r};
    _set(userId, optimistic, stamp());
    if (requests != null) _requests = requests(_requests);
    notifyListeners();

    try {
      final link = await call();
      if (session != _session) return ConnectionOutcome(link, ignored: true);
      _busy.remove(userId);
      _set(userId, link, stamp());
      if (link.status == ConnectionStatus.contact) {
        _contactIds.add(userId);
        onContactAdded?.call();
      }
      notifyListeners();
      if (requests == null) refresh();
      return ConnectionOutcome(link);
    } catch (e) {
      if (session != _session) return ConnectionOutcome(ConnectionLink.none, ignored: true);
      _busy.remove(userId);
      _restore(userId, before, rowsBefore);
      notifyListeners();
      // L'état local était peut-être périmé : on relit celui du serveur.
      if (e is DioException && e.response != null) refresh();
      return ConnectionOutcome(linkOf(userId), error: _message(e));
    }
  }

  void _restore(int userId, _Entry? before, Map<int, ConnectionRequestItem> rows) {
    if (before == null) {
      _entries.remove(userId);
    } else {
      _set(userId, before.link, stamp());
    }
    final list = _requests.where((r) => r.otherUser.id != userId).toList();
    rows.forEach((index, row) => list.insert(index.clamp(0, list.length), row));
    _requests = list;
  }

  String _message(Object e) {
    if (e is _Refused) return e.message;
    if (e is DioException) {
      // Message clair plutôt que le message technique d'Eloquent.
      if (e.response?.statusCode == 404 && e.requestOptions.path.contains('connection-requests')) {
        return "Cette demande n'existe plus.";
      }
      final data = e.response?.data;
      final message = data is Map ? data['message']?.toString() : null;
      if (message != null && message.isNotEmpty) return message;
      if (e.response == null) return 'Connexion impossible. Vérifiez votre réseau.';
    }
    return 'Une erreur est survenue, réessayez.';
  }

  /// Déconnexion : rien ne passe d'un compte à l'autre.
  void reset() {
    _session++;
    _entries.clear();
    _contactIds.clear();
    _busy.clear();
    _declinedHere.clear();
    _requests = const [];
    requestsLoaded = false;
    requestsFailed = false;
    notifyListeners();
  }
}

class _Refused implements Exception {
  final String message;

  const _Refused(this.message);
}
