// The app, the things and the hand of the drag tests.

import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const dragFrame = Duration(milliseconds: 16);

Widget dragApp(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    WidgetsApp(
      color: const Color(0xFF000000),
      debugShowCheckedModeBanner: false,
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: Directionality(textDirection: direction, child: child),
    );

/// A thing named [name].
Widget dragTile(String name, {double width = 100, double height = 60}) =>
    SizedBox(
      width: width,
      height: height,
      child: Center(child: Text(name)),
    );

DragPlaces dragPlaces(WidgetTester tester) => DragPlaces.of(tester.view);

Offset dragCenter(WidgetTester tester, String name) =>
    tester.getCenter(find.text(name));

/// A finger that has held the thing named [name] until it was lifted.
Future<TestGesture> liftThing(WidgetTester tester, String name) async {
  final finger = await tester.startGesture(dragCenter(tester, name));
  for (var i = 0; i < 34; i++) {
    await tester.pump(dragFrame);
  }
  return finger;
}

Future<void> carryThing(
  WidgetTester tester,
  TestGesture finger,
  Offset from,
  Offset to,
) async {
  for (var i = 1; i <= 10; i++) {
    await finger.moveTo(Offset.lerp(from, to, i / 10)!);
    await tester.pump(dragFrame);
  }
}

/// Every drag is over, and nothing asks for a frame.
void expectDragRest(WidgetTester tester) {
  expect(dragPlaces(tester).running, isEmpty);
  expect(tester.binding.hasScheduledFrame, isFalse);
  expect(tester.takeException(), isNull);
}
