// Explorer, « Événements » : ordre (terminés en dernier), étiquettes,
// erreur avec « Réessayer », liste vide, page « Tout voir » paginée.
// Données fictives.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/features/event_space/models/event_space_models.dart';
import 'package:kart_app/features/event_space/services/event_space_service.dart';
import 'package:kart_app/features/event_space/ui/my_events_page.dart';
import 'package:kart_app/features/event_space/utils/event_space_logic.dart';
import 'package:kart_app/features/event_space/widgets/events_to_follow_section.dart';

SpaceEvent _e(int id, String starts, {bool ended = false, bool own = false, String? status}) => SpaceEvent(
      id: id,
      name: 'Salon $id',
      startsAt: starts,
      ended: ended,
      isOwn: own,
      status: status ?? (ended ? 'ended' : 'upcoming'),
    );

class _FakeService extends EventSpaceService {
  _FakeService(this.pages, {this.failures = 0});

  final List<List<SpaceEvent>> pages;
  int failures;
  final requested = <int>[];

  @override
  Future<({List<SpaceEvent> events, bool hasMore})> explorePage({int page = 1, int perPage = 20}) async {
    requested.add(page);
    if (failures > 0) {
      failures--;
      throw DioException(requestOptions: RequestOptions(path: '/explore/events'), type: DioExceptionType.connectionError);
    }
    return (events: pages.length >= page ? pages[page - 1] : <SpaceEvent>[], hasMore: page < pages.length);
  }

  @override
  Future<List<SpaceEvent>> mine() async => const [];
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Widget _app(Widget child) => MaterialApp(theme: AppTheme.light(), home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  test('terminés en dernier, du plus récent au plus ancien', () {
    final merged = mergeEventsToFollow<SpaceEvent>(
      explore: [_e(1, '2026-01-10', ended: true), _e(2, '2027-02-01'), _e(3, '2026-06-01', ended: true), _e(4, '2026-12-17', status: 'ongoing')],
      mine: const [],
      id: (x) => x.id,
      ended: (x) => x.ended,
      startsAt: (x) => x.startsAt,
    );
    expect(merged.map((x) => x.id), [4, 2, 3, 1]);
  });

  testWidgets('erreur affichée avec Réessayer, puis la liste', (tester) async {
    final service = _FakeService([
      [_e(1, '2027-01-10', own: true), _e(2, '2026-01-10', ended: true)],
    ], failures: 1);
    await tester.pumpWidget(_app(EventsToFollowSection(service: service)));
    await _settle(tester);

    expect(find.byKey(const Key('events-retry')), findsOneWidget);
    await tester.tap(find.byKey(const Key('events-retry')));
    await _settle(tester);

    expect(find.byKey(const Key('events-retry')), findsNothing);
    expect(find.text('Votre événement'), findsOneWidget);
    expect(find.text('Terminé'), findsOneWidget);
  });

  testWidgets('aucun événement à venir : message, les passés restent visibles', (tester) async {
    await tester.pumpWidget(_app(EventsToFollowSection(service: _FakeService([[_e(2, '2026-01-10', ended: true)]]))));
    await _settle(tester);
    expect(find.text('Aucun événement à venir pour le moment'), findsOneWidget);
    expect(find.text('Salon 2'), findsOneWidget);

    await tester.pumpWidget(_app(EventsToFollowSection(key: UniqueKey(), service: _FakeService([[]]))));
    await _settle(tester);
    expect(find.text('Aucun événement à venir pour le moment'), findsOneWidget);
  });

  testWidgets('Tout voir : page suivante chargée à la demande', (tester) async {
    final service = _FakeService([
      [_e(1, '2027-01-10'), _e(2, '2027-01-11')],
      [_e(3, '2026-01-10', ended: true)],
    ]);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.dark(), home: MyEventsPage(service: service)));
    await _settle(tester);
    expect(find.text('Tous les événements'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Voir plus'), 200);
    await tester.tap(find.text('Voir plus'));
    await _settle(tester);
    expect(service.requested, containsAll([1, 2]));
    await tester.scrollUntilVisible(find.text('Salon 3'), 200);
    expect(find.text('Voir plus'), findsNothing);
  });
}
