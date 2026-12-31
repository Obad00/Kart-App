import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../explore/providers/connection_store.dart';
import '../models/event_space_models.dart';

/// Espace événement : Explorer « Événements à suivre », saisie du code,
/// espace (programme, intervenants, partenaires, participants), visibilité.
///
/// Les fichiers et images passent par des routes protégées (jeton) : ils
/// sont lus en octets avec le client de l'app. Le cache disque hors ligne
/// du client (vidé à la déconnexion) les garde pour une consultation sans
/// réseau ; le cache mémoire ci-dessous est vidé par [clearMemory].
class EventSpaceService {
  static final Map<String, Uint8List> _bytes = {};

  /// Appelé à la déconnexion (cf. resetSessionProviders).
  static void clearMemory() => _bytes.clear();

  Future<List<SpaceEvent>> explore() async => (await explorePage()).events;

  /// Explorer : en cours, à venir, puis terminés en dernier (include_past).
  Future<({List<SpaceEvent> events, bool hasMore})> explorePage({int page = 1, int perPage = 20}) async {
    final response = await ApiClient.dio.get('/explore/events', queryParameters: {
      'include_past': 1,
      'page': page,
      'per_page': perPage,
    });
    final meta = response.data is Map ? (response.data['meta'] as Map?) : null;
    return (events: _events(response.data), hasMore: meta?['has_more'] == true);
  }

  Future<List<SpaceEvent>> mine() async {
    final response = await ApiClient.dio.get('/me/events');
    return _events(response.data);
  }

  Future<EventSpaceDetail> show(int eventId) async {
    final response = await ApiClient.dio.get('/event-space/$eventId');
    return EventSpaceDetail.fromJson((response.data['data'] as Map).cast<String, dynamic>());
  }

  /// Code correct : participation créée ou reprise. Renvoie l'état de la
  /// visibilité pour proposer de l'activer.
  Future<({bool networkingEnabled, bool networkingOptIn, bool isTeam})> enterCode(int eventId, String code) async {
    final response = await ApiClient.dio.post('/event-space/$eventId/code', data: {'code': code});
    final data = (response.data['data'] as Map).cast<String, dynamic>();
    return (
      networkingEnabled: data['networking_enabled'] == true,
      networkingOptIn: data['networking_opt_in'] == true,
      isTeam: data['is_team'] == true,
    );
  }

  Future<bool> setVisibility(int eventId, bool visible) async {
    final response = await ApiClient.dio.put('/event-space/$eventId/visibility', data: {'visible': visible});
    return (response.data['data'] as Map)['networking_opt_in'] == true;
  }

  Future<void> markReminderShown(int eventId) async {
    await ApiClient.dio.post('/event-space/$eventId/visibility-reminder');
  }

  Future<ParticipantsPage> participants(int eventId, {String? search, String? category, int page = 1}) async {
    final stamp = ConnectionStore.instance.stamp();
    final response = await ApiClient.dio.get('/event-space/$eventId/participants', queryParameters: {
      if (search != null && search.isNotEmpty) 'search': search,
      if (category != null && category.isNotEmpty) 'category': category,
      'page': page,
    });
    final data = (response.data as Map).cast<String, dynamic>();
    final meta = (data['meta'] as Map?)?.cast<String, dynamic>() ?? const {};
    final people = (data['data'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => SpacePerson.fromJson(e.cast<String, dynamic>()))
        .toList();
    ConnectionStore.instance.absorb(
      stamp,
      {for (final p in people) p.id: ConnectionLink(p.connectionStatus, p.connectionRequestId)},
      fromNetwork: ConnectionStore.isFromNetwork(response),
    );
    return ParticipantsPage(
      people: people,
      optInRequired: data['participants_access'] == 'opt_in_required',
      message: data['message']?.toString(),
      teamView: data['team_view'] == true,
      currentPage: (meta['current_page'] as num?)?.toInt() ?? 1,
      lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
      total: (meta['total'] as num?)?.toInt(),
      categories: (data['categories'] as List? ?? const []).map((e) => e.toString()).toList(),
    );
  }

  Future<SpacePerson> participant(int eventId, int userId) async {
    final response = await ApiClient.dio.get('/event-space/$eventId/participants/$userId');
    return SpacePerson.fromJson((response.data['data'] as Map).cast<String, dynamic>());
  }

  /// Fichier ou image protégé (URL absolue renvoyée par l'API).
  Future<Uint8List> bytes(String url, {bool refresh = false}) async {
    if (!refresh && _bytes.containsKey(url)) return _bytes[url]!;
    final response = await ApiClient.dio.get<List<int>>(url, options: Options(responseType: ResponseType.bytes));
    final data = Uint8List.fromList(response.data ?? const []);
    _bytes[url] = data;
    return data;
  }

  List<SpaceEvent> _events(dynamic body) => ((body as Map)['data'] as List? ?? const [])
      .whereType<Map>()
      .map((e) => SpaceEvent.fromJson(e.cast<String, dynamic>()))
      .toList();
}

/// Signaler un événement ou une personne ; bloquer, débloquer.
class SafetyService {
  Future<List<({String key, String label})>> reasons() async {
    final response = await ApiClient.dio.get('/reports/reasons');
    return ((response.data['data'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => (key: e['key'].toString(), label: e['label'].toString()))
        .toList();
  }

  Future<String> report({required String targetType, required int targetId, required String reason, String? comment}) async {
    final response = await ApiClient.dio.post('/reports', data: {
      'target_type': targetType,
      'target_id': targetId,
      'reason': reason,
      if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
    });
    return response.data['message']?.toString() ?? 'Merci, votre signalement a été transmis.';
  }

  Future<List<({int userId, String name, String? avatar})>> blocks() async {
    final response = await ApiClient.dio.get('/me/blocks');
    return ((response.data['data'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => (
              userId: (e['user_id'] as num).toInt(),
              name: e['name']?.toString() ?? 'Utilisateur KART',
              avatar: e['avatar']?.toString(),
            ))
        .toList();
  }

  Future<void> block(int userId) => ApiClient.dio.post('/me/blocks', data: {'user_id': userId});

  Future<void> unblock(int userId) => ApiClient.dio.delete('/me/blocks/$userId');
}
