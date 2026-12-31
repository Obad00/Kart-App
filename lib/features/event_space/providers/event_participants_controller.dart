import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../core/network/api_error.dart';
import '../models/event_space_models.dart';
import '../services/event_space_service.dart';

/// Liste des participants d'un événement : recherche, catégorie, pages. La
/// règle réciproque est appliquée par le serveur (seuls les participants
/// visibles se voient ; l'organisateur voit tout le monde). Aucun export.
class EventParticipantsController extends ChangeNotifier {
  final EventSpaceService _service;
  final int eventId;

  EventParticipantsController(this._service, this.eventId);

  final search = TextEditingController();
  final List<SpacePerson> people = [];
  ParticipantsPage? last;
  String? category;
  String? error;
  bool loading = false;
  bool loadingMore = false;

  /// Premières personnes et nombre total, hors recherche et catégorie.
  List<SpacePerson> overview = const [];
  int? total;

  Timer? _debounce;
  bool _disposed = false;

  // Seule la dernière demande compte : une recherche lente ne doit pas
  // remplacer la liste rétablie par la croix.
  int _request = 0;

  bool get teamView => last?.teamView == true;
  bool get isFiltered => category != null || search.text.trim().isNotEmpty;

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final request = ++_request;
    final filtered = isFiltered;
    loading = people.isEmpty;
    error = null;
    notifyListeners();
    try {
      final page = await _service.participants(eventId, search: search.text.trim(), category: category);
      if (_disposed || request != _request) return;
      last = page;
      people
        ..clear()
        ..addAll(page.people);
      if (!filtered) {
        overview = [...page.people];
        total = page.total ?? (page.lastPage <= 1 ? page.people.length : null);
      }
    } catch (e) {
      if (_disposed || request != _request) return;
      error = getErrorMessage(e, fallback: 'Les participants ne sont pas disponibles.');
    }
    loading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    final current = last;
    if (loadingMore || current == null || current.currentPage >= current.lastPage) return;
    final request = _request;
    loadingMore = true;
    notifyListeners();
    try {
      final page = await _service.participants(eventId,
          search: search.text.trim(), category: category, page: current.currentPage + 1);
      if (_disposed || request != _request) return;
      last = page;
      final known = people.map((p) => p.id).toSet();
      people.addAll(page.people.where((p) => !known.contains(p.id)));
    } catch (_) {
      // La page suivante sera retentée au prochain défilement.
    } finally {
      loadingMore = false;
      if (!_disposed) notifyListeners();
    }
  }

  void onSearch(String value) {
    _debounce?.cancel();
    // Champ vidé (croix) : la liste revient tout de suite.
    if (value.trim().isEmpty) {
      load();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), load);
  }

  void setCategory(String? value) {
    category = value;
    load();
  }

  /// Personne bloquée.
  void remove(int userId) {
    final before = people.length;
    people.removeWhere((p) => p.id == userId);
    overview = overview.where((p) => p.id != userId).toList();
    if (people.length != before && total != null) total = total! - 1;
    notifyListeners();
  }

  /// La liste n'est plus visible (visibilité désactivée).
  void clear() {
    _debounce?.cancel();
    _request++;
    people.clear();
    overview = const [];
    total = null;
    last = null;
    error = null;
    loading = false;
    category = null;
    search.clear();
    notifyListeners();
  }
}
