// Saisie des réseaux dans « Modifier mes infos ». Données fictives.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/features/auth/models/user.dart';
import 'package:kart_app/features/auth/providers/auth_provider.dart';
import 'package:kart_app/features/profile_completion/model/profile_completion_model.dart';
import 'package:kart_app/features/profile_completion/providers/profile_completion_provider.dart';
import 'package:kart_app/features/profile_completion/services/profile_completion_service.dart';
import 'package:kart_app/features/profile_completion/ui/completion_form_page.dart';
import 'package:kart_app/shared/widgets/social_row.dart';
import 'package:provider/provider.dart';

class _Service extends ProfileCompletionService {
  final Map<String, dynamic> stored;
  final sent = <Map<String, dynamic>>[];
  _Service(this.stored);

  @override
  Future<ProfileCompletionModel> fetch() async => ProfileCompletionModel.fromJson({'email': 'awa@example.test', ...stored});

  // S'arrête après l'envoi : seul le contenu envoyé compte ici.
  @override
  Future<bool> update(ProfileCompletionModel model) async {
    sent.add(model.toJson());
    return false;
  }
}

class _Auth extends AuthProvider {
  _Auth() {
    user = User(id: 1, firstname: 'Awa', lastname: 'Exemple', email: 'awa@example.test', plan: 'pro');
  }
}

Future<_Service> _open(WidgetTester t, {Map<String, dynamic> stored = const {}, String section = 'social'}) async {
  final service = _Service(stored);
  t.view.physicalSize = const Size(800, 4200);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(create: (_) => _Auth()),
      ChangeNotifierProvider(create: (_) => ProfileCompletionProvider(service)),
    ],
    child: MaterialApp(theme: AppTheme.light(), home: Scaffold(body: CompletionFormPage(section: section))),
  ));
  await t.pumpAndSettle();
  return service;
}

const _order = ['linkedin', 'instagram', 'tiktok', 'github', 'facebook', 'website'];

Future<void> _type(WidgetTester t, String network, String text) => t.enterText(find.byType(TextField).at(_order.indexOf(network)), text);

Future<void> _save(WidgetTester t) async {
  await t.tap(find.text('Sauvegarder'));
  await t.pump(const Duration(milliseconds: 500));
  await t.pump(const Duration(seconds: 6));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() => TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'), (_) async => null));

  testWidgets('aide toujours visible sous chaque champ', (t) async {
    await _open(t);
    expect(find.text('Votre pseudo ou le lien de votre profil'), findsNWidgets(4));
    expect(find.text('Le lien de votre profil, ou in/votre-nom'), findsOneWidget);
    await _type(t, 'instagram', 'https://exemple.test/awa');
    await _save(t);
    expect(find.text('Votre pseudo ou le lien de votre profil'), findsNWidgets(4));
    expect(find.text('X'), findsNothing);
    expect(find.text('YouTube'), findsNothing);
  });

  testWidgets('un pseudo part en lien complet', (t) async {
    final service = await _open(t);
    await _type(t, 'linkedin', 'in/awa-sy');
    await _type(t, 'instagram', '@awa.sy');
    await _type(t, 'tiktok', '@awasy');
    await _type(t, 'github', 'awa-sy');
    await _type(t, 'facebook', 'facebook.com/awa.sy');
    await _type(t, 'website', 'exemple.test');
    await _save(t);
    final sent = service.sent.single;
    expect({for (final key in _order) key: sent[key]}, {
      'linkedin': 'https://www.linkedin.com/in/awa-sy',
      'instagram': 'https://www.instagram.com/awa.sy',
      'tiktok': 'https://www.tiktok.com/@awasy',
      'github': 'https://github.com/awa-sy',
      'facebook': 'https://facebook.com/awa.sy',
      'website': 'https://exemple.test',
    });
  });

  testWidgets('lien d’un autre site : message sous le champ, rien n’est envoyé', (t) async {
    final service = await _open(t);
    await _type(t, 'instagram', 'https://instagram.com.exemple.test/awa');
    await t.pump();
    const message = 'Ce lien n’est pas un profil Instagram.';
    expect(find.text(message), findsNothing);
    await _save(t);
    expect(find.text(message), findsOneWidget);
    expect(service.sent, isEmpty);
    // Corrigé : le message disparaît et l'enregistrement passe.
    await _type(t, 'instagram', 'awasy');
    await t.pump();
    expect(find.text(message), findsNothing);
    await _save(t);
    expect(service.sent.single['instagram'], 'https://www.instagram.com/awasy');
  });

  testWidgets('ancienne valeur invalide : signalée, gardée, sans bloquer', (t) async {
    final service = await _open(t, stored: {'linkedin': 'Awa Sy', 'github': 'https://github.com/awa'});
    expect(find.textContaining('Il reste enregistré tel quel'), findsOneWidget);
    await _type(t, 'instagram', 'awasy');
    await _save(t);
    final sent = service.sent.single;
    expect(sent.containsKey('linkedin'), isFalse);
    expect(sent['github'], 'https://github.com/awa');
    expect(sent['instagram'], 'https://www.instagram.com/awasy');
    // Effacée exprès : là, on l'efface vraiment.
    await _type(t, 'linkedin', '');
    await _save(t);
    expect(service.sent.last['linkedin'], '');
  });

  testWidgets('une autre section : ni réseau invalide envoyé, ni email effacé', (t) async {
    final service = await _open(t, stored: {'linkedin': 'Awa Sy'}, section: 'experiences');
    await _save(t);
    expect(service.sent.single.containsKey('linkedin'), isFalse);
    expect(service.sent.single.containsKey('email'), isFalse);
  });

  test('messages', () {
    expect(SocialNetwork.linkedin.inputProblem('Awa Sy'), 'Un nom seul ne suffit pas pour retrouver votre profil LinkedIn.');
    expect(SocialNetwork.linkedin.inputProblem('https://instagram.com/awa'), 'Ce lien n’est pas un profil LinkedIn.');
    expect(SocialNetwork.instagram.inputProblem('facebook.com/awa'), 'Ce lien n’est pas un profil Instagram.');
    expect(SocialNetwork.instagram.inputProblem('awa sy'), 'Ce pseudo Instagram n’est pas valable.');
    expect(SocialNetwork.website.inputProblem('mon site'), 'Ce lien n’est pas une adresse de site valable.');
    for (final n in SocialNetwork.values) {
      expect(n.inputProblem('  '), isNull);
    }
  });
}
