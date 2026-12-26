import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/page_states.dart';

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('a failure offers a second try, which loads', (tester) async {
    final answers = [Completer<List<Order>>(), Completer<List<Order>>()];
    var asked = 0;
    await tester.pumpWidget(
      GlassTestApp(
        home: OrdersPage(fetch: () => answers[asked++].future),
      ),
    );
    expect(find.byType(LoadingRows), findsOneWidget);

    answers[0].completeError(Exception('no network'));
    await tester.pump();
    await tester.settleMotion();
    expect(find.byType(LoadingRows), findsNothing);
    expect(find.text('You are offline'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    answers[1].complete(const [
      Order('Rye', 'Today', '4', CupertinoIcons.bag, GlassColors.systemTeal),
    ]);
    await tester.pump();
    await tester.settleMotion();
    expect(find.text('Rye'), findsOneWidget);
    expect(asked, 2);
  });

  testWidgets('no orders is a state of its own', (tester) async {
    await tester.pumpWidget(
      GlassTestApp(home: OrdersPage(fetch: () async => const [])),
    );
    await tester.pump();
    await tester.settleMotion();
    expect(find.text('No orders yet'), findsOneWidget);
  });

  testWidgets('bones stand still under Reduce Motion', (tester) async {
    await tester.pumpWidget(
      GlassTestApp(
        traits: const GlassTraitsOverrideData(reduceMotion: true),
        home: OrdersPage(fetch: () => Completer<List<Order>>().future),
      ),
    );
    await tester.settleMotion();
    await tester.expectFramesRest();
  });
}
