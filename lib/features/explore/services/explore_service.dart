import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../models/connection_request_item.dart';
import '../models/explore_category.dart';
import '../models/explore_user.dart';
import '../providers/connection_store.dart';

class ExploreService {
  /// "Explorer par catégorie" — cf. ExploreController::categories().
  Future<List<ExploreCategory>> fetchCategories() async {
    final response = await ApiClient.dio.get('/explore/categories');
    return (response.data['data'] as List)
        .map((e) => ExploreCategory.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<({List<ExploreUser> users, bool hasMore, List<String> jobTitles})>
      fetchUsers({
    required int page,
    String search = '',
    String jobTitle = '',
    // 'recommended' | 'certified' | 'new' | 'sector' | 'near' | 'weekly' —
    // cf. ExploreController::index().
    String section = 'recommended',
    // Nom d'un secteur JobSectors ("Tech & Digital"...) — "Explorer par
    // catégorie" (tap sur une case), indépendant de section.
    String category = '',
    CancelToken? cancelToken,
  }) async {
    final stamp = ConnectionStore.instance.stamp();
    final response = await ApiClient.dio.get(
      '/explore',
      queryParameters: {
        'page': page,
        if (search.isNotEmpty) 'search': search,
        if (jobTitle.isNotEmpty) 'job_title': jobTitle,
        if (section != 'recommended') 'section': section,
        if (category.isNotEmpty) 'category': category,
      },
      cancelToken: cancelToken,
    );

    // `as List` sec sur une réponse inattendue (corps vide servi par le
    // cache hors-ligne, page d'erreur HTML d'un proxy...) faisait remonter
    // un TypeError présenté comme "Impossible de charger les profils" :
    // une réponse sans 'data' exploitable vaut mieux comme liste vide.
    final data = response.data;
    final rawList = (data is Map ? data['data'] : null) as List? ?? const [];
    final list = rawList
        .whereType<Map<String, dynamic>>()
        .map(ExploreUser.fromJson)
        .toList();
    absorbUsers(stamp, list, response);

    final currentPage =
        (data is Map ? data['current_page'] : null) as int? ?? page;
    final lastPage = (data is Map ? data['last_page'] : null) as int? ?? page;
    final jobTitles =
        ((data is Map ? data['jobTitles'] : null) as List? ?? const [])
            .map((e) => e.toString())
            .toList();

    return (users: list, hasMore: currentPage < lastPage, jobTitles: jobTitles);
  }

  /// Statuts de connexion d'une liste de personnes, versés à l'état commun.
  static void absorbUsers(int stamp, Iterable<ExploreUser> users, Response response) {
    ConnectionStore.instance.absorb(
      stamp,
      {for (final u in users) u.id: ConnectionLink(u.connectionStatus, u.connectionRequestId)},
      fromNetwork: ConnectionStore.isFromNetwork(response),
    );
  }

  /// Toutes les demandes, envoyées et reçues (filtrées ensuite sur place).
  Future<({List<ConnectionRequestItem> items, bool fromNetwork})> fetchRequests() async {
    final response = await ApiClient.dio.get('/connection-requests');
    return (
      items: (response.data['data'] as List)
          .map((e) => ConnectionRequestItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      fromNetwork: ConnectionStore.isFromNetwork(response),
    );
  }

  /// Demande créée, ou celle qui existait déjà entre les deux personnes.
  Future<({int? id, int? senderId, String status})> connect(int userId) async {
    final response = await ApiClient.dio.post('/explore/$userId/connect');
    final request = response.data is Map ? response.data['request'] as Map? : null;
    return (
      id: int.tryParse('${request?['id']}'),
      senderId: int.tryParse('${request?['sender_id']}'),
      status: request?['status']?.toString() ?? 'pending',
    );
  }

  /// Accepte/refuse une demande directement dans l'app (même résultat que
  /// les liens du mail) — [action] : 'accept' ou 'decline'.
  /// Renvoie le statut final : la demande a pu être traitée ailleurs.
  Future<String?> respond(int requestId, String action) async {
    final response = await ApiClient.dio.post('/connection-requests/$requestId/$action');
    return response.data is Map ? response.data['status']?.toString() : null;
  }

  /// Annule une demande envoyée encore en attente.
  Future<void> cancel(int requestId) async {
    await ApiClient.dio.delete('/connection-requests/$requestId');
  }
}
