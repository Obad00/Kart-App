import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/features/explore/models/explore_user.dart';
import 'package:kart_app/features/explore/widgets/connect_action_button.dart';
import 'package:kart_app/features/explore/widgets/explore_profile_card.dart';
import 'package:kart_app/features/explore/widgets/explore_user_row.dart';

ExploreUser _user(String name) =>
    ExploreUser(id: 1, name: name, jobTitle: 'Commerciale', company: 'Test');

void main() {
  Future<void> pump(WidgetTester tester, double width, double scale) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 700);
    addTearDown(tester.view.reset);
    return tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
            size: Size(width, 700), textScaler: TextScaler.linear(scale)),
        child: Scaffold(body: ExploreUserRow(user: _user('Fatou Modèle'))),
      ),
    ));
  }

  testWidgets('le bouton reste à droite du nom à la taille normale',
      (tester) async {
    await pump(tester, 390, 1);
    expect(tester.getTopLeft(find.byType(ConnectActionButton)).dx,
        greaterThan(tester.getTopRight(find.text('Commerciale')).dx));
    expect(tester.takeException(), isNull);
  });

  testWidgets('le bouton passe sous le nom sur petit écran à 130 %',
      (tester) async {
    await pump(tester, 340, 1.3);
    expect(tester.getTopLeft(find.byType(ConnectActionButton)).dy,
        greaterThan(tester.getBottomLeft(find.text('Test')).dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('la carte ne grandit que si un nom prend deux lignes',
      (tester) async {
    late double short, long;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) {
        short = ExploreProfileCard.heightFor(context, [_user('Awa')]);
        long = ExploreProfileCard.heightFor(
            context, [_user('Awa'), _user('Marie-Antoinette Ndèye Khady')]);
        return const SizedBox();
      }),
    ));
    expect(long, greaterThan(short));
  });
}
