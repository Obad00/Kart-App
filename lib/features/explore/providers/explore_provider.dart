import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../shared/utils/safe_change_notifier.dart';
import '../models/explore_user.dart';
import '../services/explore_service.dart';
import 'connection_store.dart';

class ExploreProvider extends SafeChangeNotifier {
  final ExploreService _service;

  // 'recommended' (défaut, classement par complétion) | 'certified' |
  // 'new' | 'sector' | 'near' | 'weekly' — cf. ExploreController::index()
  // côté backend. Une instance par carrousel de la page Explorer
  // (refonte) : même provider, juste une section différente.
  final String section;
  // Nom d'un secteur JobSectors ("Tech & Digital"...) — "Explorer par
  // catégorie", indépendant de section.
  final String category;

  ExploreProvider(this._service,
      {this.section = 'recommended', this.category = ''}) {
    ConnectionStore.instance.addListener(notifyListeners);
  }

  @override
  void dispose() {
    ConnectionStore.instance.removeListener(notifyListeners);
    super.dispose();
  }

  // Un contact, ou une personne refusée à l'instant, quitte la liste tout de
  // suite, quel que soit l'écran où on a répondu.
  List<ExploreUser> _users = [];
  List<ExploreUser> get users => _users
      .where((u) => !ConnectionStore.instance.hiddenFromDiscovery(u.id))
      .toList();
  List<String> jobTitles = [];
  bool isLoading = false;
  bool isLoadingMore = false;
  bool hasMore = true;
  String? error;
  int _page = 1;
  String _search = '';
  String _jobTitleFilter = '';
  String get jobTitleFilter => _jobTitleFilter;

  // Requête en cours : annulée dès qu'une nouvelle recherche la remplace.
  // Sans ça, une requête plus ancienne qui échoue (réseau lent, frappe en
  // rafale) écrasait le résultat de la plus récente par un message
  // d'erreur — remonté côté produit : "dès que je commence à taper on me
  // dit impossible de charger les profils".
  CancelToken? _loadToken;

  Future<void> loadUsers({String? search, String? jobTitle}) async {
    _search = search ?? _search;
    _jobTitleFilter = jobTitle ?? _jobTitleFilter;
    _page = 1;

    _loadToken?.cancel('remplacée par une recherche plus récente');
    final token = CancelToken();
    _loadToken = token;

    // On garde les profils déjà affichés pendant le rechargement : la
    // recherche se contente de les remplacer une fois arrivée, au lieu de
    // vider l'écran puis de le remplir (impression de lenteur à chaque
    // frappe).
    isLoading = _users.isEmpty;
    error = null;
    notifyListeners();

    try {
      final result = await _service.fetchUsers(
        page: _page,
        search: _search,
        jobTitle: _jobTitleFilter,
        section: section,
        category: category,
        cancelToken: token,
      );
      _users = result.users;
      hasMore = result.hasMore;
      // La liste des postes ne change pas selon la page/recherche en
      // cours côté serveur — on la garde une fois récupérée pour éviter
      // que les chips ne disparaissent en filtrant.
      if (result.jobTitles.isNotEmpty) jobTitles = result.jobTitles;
    } on DioException catch (e) {
      // Annulation volontaire (frappe suivante) : ni erreur ni fin de
      // chargement, la requête qui l'a remplacée s'en charge.
      if (CancelToken.isCancel(e)) return;

      debugPrint(
          '❌ Erreur loadUsers (explore): ${e.response?.statusCode} ${e.message}');
      error = _messageFor(e);
    } catch (e) {
      debugPrint('❌ Erreur loadUsers (explore): $e');
      error = 'Impossible de charger les profils.';
    }

    if (_loadToken != token) return;
    isLoading = false;
    notifyListeners();
  }

  /// Message qui dit ce qui s'est réellement passé plutôt qu'un
  /// "Impossible de charger les profils" systématique — sans ça, un 500
  /// côté serveur, une session expirée et une coupure réseau étaient
  /// impossibles à distinguer depuis l'app comme depuis un rapport de bug.
  String _messageFor(DioException e) {
    final status = e.response?.statusCode;

    if (status == null) {
      return 'Connexion impossible. Vérifiez votre réseau.';
    }
    if (status == 401 || status == 403) {
      return 'Session expirée. Reconnectez-vous pour continuer.';
    }
    if (status >= 500) {
      return 'Le serveur a rencontré une erreur ($status). Réessayez dans un instant.';
    }

    return 'Impossible de charger les profils ($status).';
  }

  void setJobTitleFilter(String jobTitle) {
    loadUsers(jobTitle: jobTitle);
  }

  Future<void> loadMore() async {
    if (isLoadingMore || !hasMore) return;

    isLoadingMore = true;
    notifyListeners();

    try {
      final result = await _service.fetchUsers(
        page: _page + 1,
        search: _search,
        jobTitle: _jobTitleFilter,
        section: section,
        category: category,
      );
      _users = [..._users, ...result.users];
      hasMore = result.hasMore;
      _page++;
    } catch (e) {
      debugPrint('❌ Erreur loadMore (explore): $e');
    }

    isLoadingMore = false;
    notifyListeners();
  }

  void reset() {
    _users = [];
    jobTitles = [];
    isLoading = false;
    isLoadingMore = false;
    hasMore = true;
    error = null;
    _page = 1;
    _search = '';
    _jobTitleFilter = '';
    notifyListeners();
  }
}
