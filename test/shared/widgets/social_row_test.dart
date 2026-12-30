import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:kart_app/core/theme/app_theme.dart';
import 'package:kart_app/shared/widgets/social_row.dart';

const _all = {
  'linkedin': 'https://linkedin.com/in/exemple',
  'x': 'https://x.com/exemple',
  'instagram': 'https://instagram.com/exemple',
  'tiktok': 'https://tiktok.com/@exemple',
  'facebook': 'https://facebook.com/exemple',
  'youtube': 'https://youtube.com/@exemple',
  'github': 'https://github.com/exemple',
  'website': 'https://exemple.test',
};

Future<void> _show(WidgetTester t, {bool dark = false, double width = 320}) => t.pumpWidget(MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: Scaffold(body: Align(alignment: Alignment.topLeft, child: SizedBox(width: width, child: SocialRow(links: socialLinks(_all))))),
    ));

void main() {
  test('le logo correspond toujours au domaine', () {
    for (final n in SocialNetwork.values.where((n) => n != SocialNetwork.website)) {
      final official = n.domains.first;
      for (final bad in [
        'https://exemple.test/profil',
        'https://$official.exemple.test/profil',
        '$official.exemple.test',
        '$official.exemple.test/profil',
        'https://exemple.test/$official',
        'exemple.test/$official',
        'https://faux$official/profil',
        'https://faux-$official/profil',
        'https://exemple.test?u=https://$official/profil',
        'https://exemple.test#$official/profil',
        'https://$official@exemple.test/profil',
        '$official@exemple.test/profil',
        'https://awa:secret@$official/profil',
        'https://exemple.test\\.$official/profil',
        'https://$official\\@exemple.test/profil',
        'https://exemple.test%2f.$official/profil',
        'javascript:alert(1)',
        'javascript://$official/%0aalert(1)',
        'data:text/html,exemple',
        'ftp://$official/profil',
        'https://$official',
        'https://$official/',
        official,
      ]) {
        expect(n.link(bad), isNull, reason: '${n.label} : $bad');
      }
      for (final domain in n.domains) {
        for (final good in ['https://$domain/profil', 'http://www.$domain/profil', 'HTTPS://M.${domain.toUpperCase()}/profil', '$domain/profil']) {
          expect(n.link(good)?.host, endsWith(domain), reason: '${n.label} : $good');
        }
      }
    }
  });

  test('adresses courantes', () {
    for (final (network, url) in [
      (SocialNetwork.linkedin, 'https://lnkd.in/abc'),
      (SocialNetwork.x, 'https://twitter.com/awa'),
      (SocialNetwork.facebook, 'https://fb.com/awa.exemple'),
      (SocialNetwork.youtube, 'https://youtu.be/abc'),
      (SocialNetwork.instagram, 'https://instagr.am/awa'),
      (SocialNetwork.whatsapp, 'https://api.whatsapp.com/send?phone=221700000000'),
    ]) {
      expect(network.link(url).toString(), url);
    }
  });

  test('site web : tous les domaines, mais seulement http(s)', () {
    expect(SocialNetwork.website.link('https://exemple.test').toString(), 'https://exemple.test');
    expect(SocialNetwork.website.link('exemple.test/a').toString(), 'https://exemple.test/a');
    for (final bad in ['javascript:alert(1)', 'https://awa:secret@exemple.test', 'awa', '@awa', 'néant']) {
      expect(SocialNetwork.website.link(bad), isNull, reason: bad);
    }
  });

  test('pseudo, avec ou sans @', () {
    for (final (network, url) in [
      (SocialNetwork.instagram, 'https://www.instagram.com/awasy'),
      (SocialNetwork.tiktok, 'https://www.tiktok.com/@awasy'),
      (SocialNetwork.x, 'https://x.com/awasy'),
      (SocialNetwork.github, 'https://github.com/awasy'),
      (SocialNetwork.facebook, 'https://www.facebook.com/awasy'),
      (SocialNetwork.youtube, 'https://www.youtube.com/@awasy'),
    ]) {
      expect(network.link('awasy').toString(), url);
      expect(network.link(' @awasy ').toString(), url);
      for (final bad in ['@', '@@awasy', 'awa sy', 'awa/sy', 'awa?sy', 'néant', 'aucun', '-', 'awa' * 20]) {
        expect(network.link(bad), isNull, reason: '${network.label} : $bad');
      }
    }
    expect(SocialNetwork.instagram.link('awa.sy').toString(), 'https://www.instagram.com/awa.sy');
    expect(SocialNetwork.github.link('awa-sy').toString(), 'https://github.com/awa-sy');
    // « awa » complété par le formulaire et le serveur.
    expect(SocialNetwork.tiktok.link('https://awasy').toString(), 'https://www.tiktok.com/@awasy');
    expect(SocialNetwork.linkedin.link('https://awasy'), isNull);
    expect(SocialNetwork.website.link('https://awasy'), isNull);
    expect(SocialNetwork.x.link('awa.sy'), isNull);
    expect(SocialNetwork.github.link('awa_sy'), isNull);
  });

  test('LinkedIn : « in/nom » oui, un simple nom non', () {
    for (final good in ['in/awa-sy', '/in/awa-sy/']) {
      expect(SocialNetwork.linkedin.link(good).toString(), 'https://www.linkedin.com/in/awa-sy');
    }
    for (final bad in ['awa', '@awa', 'Awa Sy', 'in/', 'in/awa/../x', 'in/awa?x']) {
      expect(SocialNetwork.linkedin.link(bad), isNull, reason: bad);
    }
  });

  testWidgets('une seule ligne, 44 px, espaces égaux, sans texte', (t) async {
    await _show(t);
    expect(t.takeException(), isNull);
    final rects = [for (final n in socialLinks(_all)) t.getRect(find.bySemanticsLabel(n.network.label))];
    expect(rects, hasLength(8));
    for (final (i, r) in rects.indexed) {
      expect(r.size, const Size(44, 44));
      expect(r.top, rects.first.top);
      if (i > 0) expect(r.left - rects[i - 1].right, SocialRow.gap);
    }
    expect(t.widgetList(find.byType(Text)), isEmpty);
    await t.drag(find.byType(SocialRow), const Offset(-300, 0));
    await t.pumpAndSettle();
    expect(t.getRect(find.bySemanticsLabel('Site web')).right, lessThanOrEqualTo(320));
  });

  testWidgets('les logos noirs deviennent blancs en sombre', (t) async {
    for (final dark in [false, true]) {
      await _show(t, dark: dark, width: 600);
      await t.pumpAndSettle();
      for (final n in [SocialNetwork.x, SocialNetwork.tiktok, SocialNetwork.github]) {
        final icon = t.widget<FaIcon>(find.descendant(of: find.bySemanticsLabel(n.label), matching: find.byType(FaIcon)));
        expect(icon.color, dark ? Colors.white : Colors.black, reason: n.label);
      }
    }
  });

  testWidgets('aucun réseau : rien', (t) async {
    await t.pumpWidget(const MaterialApp(home: SocialRow(links: [])));
    expect(t.getSize(find.byType(SocialRow).first).height == 0 || find.byType(FaIcon).evaluate().isEmpty, isTrue);
  });
}
