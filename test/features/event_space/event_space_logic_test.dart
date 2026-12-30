import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/features/event_space/models/event_space_models.dart';
import 'package:kart_app/features/event_space/utils/event_space_logic.dart';

void main() {
  group('Code de l’événement', () {
    test('collage : chiffres gardés, zéros de tête conservés, 6 au plus', () {
      expect(sanitizeEventCode('004 217'), '004217');
      expect(sanitizeEventCode('00-42-17'), '004217');
      expect(sanitizeEventCode('0042171234'), '004217');
      expect(sanitizeEventCode('abc'), '');
      expect(isCompleteEventCode('004217'), isTrue);
      expect(isCompleteEventCode('04217'), isFalse);
    });
  });

  group('Programme', () {
    test('sessions groupées par jour, passage de minuit sur le jour de début', () {
      final groups = groupByDay<Map<String, String>>([
        {'id': '2', 'starts_at': '2026-12-20T23:00:00+00:00'},
        {'id': '3', 'starts_at': '2026-12-21T09:00:00+00:00'},
        {'id': '1', 'starts_at': '2026-12-20T09:00:00+00:00'},
      ], (s) => s['starts_at']!);
      expect(groups.map((g) => g.key), ['2026-12-20', '2026-12-21']);
      expect(groups.first.value.map((s) => s['id']), ['1', '2']);
    });

    test('heure affichée sans conversion de fuseau', () {
      expect(sessionTime('2026-12-20T23:15:00+00:00'), '23:15');
      expect(sessionTime(null), '');
      expect(dayLabel('2026-12-19'), 'samedi 19 décembre');
    });
  });

  test('message à partager : code, étapes et liens, sans prix', () {
    final message = buildShareMessage(eventName: 'Salon Test', code: '004217', registrationUrl: 'https://exemple.test/inscription');
    expect(message, contains('004217'));
    expect(message, contains('kart.business/telecharger'));
    expect(message, contains('Explorer'));
    expect(message, contains('visibilité'));
    expect(message, contains('https://exemple.test/inscription'));
    expect(message.toLowerCase(), isNot(contains('prix')));
  });

  test('Événements à suivre : rejoints non terminés ajoutés, sans doublon, triés', () {
    SpaceEvent e(int id, String starts, {bool ended = false, bool joined = false}) =>
        SpaceEvent(id: id, name: 'E$id', startsAt: starts, ended: ended, joined: joined);
    final merged = mergeEventsToFollow<SpaceEvent>(
      explore: [e(2, '2026-12-22'), e(1, '2026-12-25')],
      mine: [e(1, '2026-12-25', joined: true), e(3, '2026-12-21', joined: true), e(4, '2026-01-01', ended: true, joined: true)],
      id: (x) => x.id,
      ended: (x) => x.ended,
      startsAt: (x) => x.startsAt,
    );
    expect(merged.map((x) => x.id), [3, 2, 1]);
  });

  test('liens : https seulement', () {
    expect(isHttpsUrl('https://exemple.test'), isTrue);
    expect(isHttpsUrl('http://exemple.test'), isFalse);
    expect(isHttpsUrl('javascript:alert(1)'), isFalse);
    expect(isHttpsUrl(null), isFalse);
  });

  group('Modèles', () {
    test('aperçu verrouillé : rien d’autre que l’en-tête', () {
      final detail = EventSpaceDetail.fromJson({
        'locked': true,
        'event': {'id': 7, 'name': 'Salon Test', 'starts_at': '2026-12-20T09:00:00+00:00', 'organizer': {'name': 'Organisateur Test'}},
        'ended': false,
        'registration_url': 'https://exemple.test',
        'registration_is_external': true,
      });
      expect(detail.locked, isTrue);
      expect(detail.content.hasProgram, isFalse);
      expect(detail.participation, isNull);
      expect(detail.event.organizerName, 'Organisateur Test');
    });

    test('carte privée : ni avatar ni champs de contact', () {
      final person = SpacePerson.fromJson({
        'id': 3,
        'name': 'Personne Test',
        'avatar': null,
        'job_title': 'Poste',
        'company': 'Entreprise',
        'card_is_public': false,
        'email': null,
        'phone': null,
        'connection_status': 'pending_sent',
        'connection_request_id': 9,
      });
      expect(person.fields, isEmpty);
      expect(person.subtitle, 'Poste · Entreprise');
      expect(person.connectionRequestId, 9);
    });
  });

  test('adresse et site identiques, à la forme près', () {
    expect(sameAddress('King Fahd Palace, Dakar', 'king fahd palace  Dakar'), isTrue);
    expect(sameAddress('King Fahd Palace', 'CICAD'), isFalse);
    expect(sameAddress(null, null), isFalse);
    expect(sameWebsite('https://www.Exemple.test/', 'https://exemple.test'), isTrue);
    expect(sameWebsite('https://exemple.test/a', 'https://exemple.test/b'), isFalse);
    expect(sameWebsite(null, null), isFalse);
  });
}
