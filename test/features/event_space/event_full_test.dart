// Événement complet : étiquette « Complet », « Inscriptions terminées » non
// cliquable, code toujours utilisable, modes clair et sombre. Données fictives.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/features/digital_card/providers/card_provider.dart';
import 'package:kart_app/features/event_space/models/event_space_models.dart';
import 'package:kart_app/features/event_space/services/event_space_service.dart';
import 'package:kart_app/features/event_space/ui/event_space_page.dart';
import 'package:kart_app/features/event_space/widgets/event_code_input.dart';
import 'package:kart_app/features/event_space/widgets/events_to_follow_section.dart';

Map<String, dynamic> _event({bool? full}) => {
      'id': 7,
      'name': 'Salon Exemple',
      'starts_at': '2027-02-01T09:00:00+00:00',
      if (full != null) 'registration_full': full,
    };

class _FakeService extends EventSpaceService {
  _FakeService(this.full);
  final bool full;

  @override
  Future<EventSpaceDetail> show(int eventId) async => EventSpaceDetail.fromJson({
        'locked': true,
        'event': _event(full: full),
        'registration_url': 'https://exemple.test/inscription',
        'registration_is_external': true,
      });
}

Future<void> _pump(WidgetTester tester, Widget child, ThemeData theme) async {
  await tester.pumpWidget(ChangeNotifierProvider<CardProvider>(create: (_) => CardProvider(), child: MaterialApp(theme: theme, home: child)));
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  test('registration_full absent (ancien serveur) : inscription ouverte', () {
    expect(SpaceEvent.fromJson(_event()).registrationFull, isFalse);
    expect(SpaceEvent.fromJson(_event(full: true)).registrationFull, isTrue);
  });

  for (final (name, theme) in [('clair', AppTheme.light()), ('sombre', AppTheme.dark())]) {
    testWidgets('carte et aperçu d’un événement complet, mode $name', (tester) async {
      await _pump(
        tester,
        Scaffold(body: SizedBox(height: 196, child: SpaceEventCard(event: SpaceEvent.fromJson(_event(full: true)), onTap: () {}))),
        theme,
      );
      expect(find.text('Complet'), findsOneWidget);

      await _pump(tester, EventSpacePage(key: UniqueKey(), eventId: 7, service: _FakeService(true)), theme);
      expect(find.text('Complet'), findsOneWidget);
      final button = tester.widget<OutlinedButton>(find.byKey(const Key('registration-full')));
      expect(button.onPressed, isNull);
      expect(find.text('Inscriptions terminées'), findsOneWidget);
      expect(find.textContaining('S’inscrire'), findsNothing);
      expect(find.byType(EventCodeInput), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('places disponibles : S’inscrire, sans étiquette', (tester) async {
    await _pump(tester, EventSpacePage(eventId: 7, service: _FakeService(false)), AppTheme.light());
    expect(find.text('Complet'), findsNothing);
    expect(find.textContaining('S’inscrire'), findsOneWidget);
  });
}
