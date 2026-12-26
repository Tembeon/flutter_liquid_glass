import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/triage.dart';

void main() {
  setUp(MotionClock.debugReset);

  Future<void> show(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1000, 680)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.glassPointer = PointerDeviceKind.mouse;
    await tester.pumpWidget(
      const GlassTestApp(home: GlassToaster(child: Triage())),
    );
    await tester.settleMotion();
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    LogicalKeyboardKey? held,
  }) async {
    if (held != null) await tester.sendKeyDownEvent(held);
    await tester.sendKeyEvent(key);
    if (held != null) await tester.sendKeyUpEvent(held);
    await tester.pump();
  }

  final linux = TargetPlatformVariant.only(TargetPlatform.linux);

  testWidgets('letters are sorted by keys alone, and Undo brings them back', (
    tester,
  ) async {
    await show(tester);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(
      tester,
      LogicalKeyboardKey.arrowDown,
      held: LogicalKeyboardKey.shiftLeft,
    );
    expect(find.text('2 selected'), findsOneWidget);
    await press(
      tester,
      LogicalKeyboardKey.keyE,
      held: LogicalKeyboardKey.controlLeft,
    );
    await tester.settleMotion();
    expect(find.text('Ada Holm'), findsNothing);
    expect(find.text('2 to Archive'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.settleMotion();
    expect(find.text('Ada Holm'), findsOneWidget);
    expect(find.text('Bo Lind'), findsOneWidget);
  }, variant: linux);

  testWidgets('a letter of the selection carries the others into a folder', (
    tester,
  ) async {
    await show(tester);
    await tester.tap(find.text('Bo Lind'));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.tap(find.text('Dag Berg'));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.settleMotion();
    await tester.dragGlassItem(
      find.text('Cleo Marsh'),
      onto: find.text('Garden'),
    );
    await tester.settleMotion();
    expect(find.text('3 to Garden'), findsOneWidget);
    expect(find.text('Dag Berg'), findsNothing);
    await tester.tap(find.text('Garden'));
    await tester.settleMotion();
    expect(find.text('Dag Berg'), findsOneWidget);
  }, variant: linux);
}
