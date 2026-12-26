// The mouse over an open menu: which submenu it opens, and when, and that a
// controller goes with the menu it is given to.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _desktops = TargetPlatformVariant({.macOS, .windows, .linux});

void main() {
  final controller = GlassMenuController();

  Widget menu({GlassMenuController? by, String name = ''}) => GlassMenuAnchor(
    controller: by ?? controller,
    menuChildren: [
      GlassMenuItem(title: 'Copy$name', onPressed: () {}),
      GlassSubmenu(
        title: 'More',
        children: [GlassMenuItem(title: 'In more', onPressed: () {})],
      ),
      GlassSubmenu(
        title: 'Other',
        children: [GlassMenuItem(title: 'In other', onPressed: () {})],
      ),
    ],
    builder: (context, controller, child) => child!,
    child: Text('Menu$name'),
  );

  Future<TestGesture> open(WidgetTester tester) async {
    await tester.pumpWidget(
      GlassTestApp(
        home: Align(alignment: Alignment.topCenter, child: menu()),
      ),
    );
    controller.open();
    await tester.settleMotion();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(5, 595));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(const Offset(6, 590));
    await tester.pump();
    return mouse;
  }

  Future<void> over(WidgetTester tester, TestGesture mouse, String row) async {
    await mouse.moveTo(tester.getCenter(find.text(row)));
    await tester.pump();
  }

  Future<void> wait(WidgetTester tester, int milliseconds) async {
    for (var at = 0; at < milliseconds; at += 8) {
      await tester.pump(const Duration(milliseconds: 8));
    }
  }

  bool shows(String row) => find.text(row).evaluate().isNotEmpty;

  testWidgets('a mouse that rests on a row opens its submenu a quarter of a '
      'second later, and one that goes back to the menu closes it', (
    tester,
  ) async {
    final mouse = await open(tester);
    await over(tester, mouse, 'More');
    await wait(tester, 208);
    expect(shows('In more'), isFalse);
    await wait(tester, 192);
    expect(shows('In more'), isTrue);
    await tester.settleMotion();
    // It lies still: nothing else opens.
    await wait(tester, 960);
    expect(shows('In other'), isFalse);
    await over(tester, mouse, 'In more');
    await over(tester, mouse, 'Copy');
    await tester.settleMotion();
    expect(shows('In more'), isFalse);
    controller.close();
    await tester.settleMotion();
  }, variant: _desktops);

  testWidgets('rows the mouse only passes open nothing, and the wait begins '
      'anew on each', (tester) async {
    final mouse = await open(tester);
    await over(tester, mouse, 'More');
    await wait(tester, 160);
    await over(tester, mouse, 'Other');
    await wait(tester, 160);
    expect(shows('In more') || shows('In other'), isFalse);
    await over(tester, mouse, 'Copy');
    await wait(tester, 640);
    expect(shows('In more') || shows('In other'), isFalse);
    // Off the menu.
    await over(tester, mouse, 'Other');
    await wait(tester, 160);
    await mouse.moveTo(const Offset(5, 595));
    await wait(tester, 640);
    expect(shows('In other'), isFalse);
    await over(tester, mouse, 'More');
    await wait(tester, 160);
    await over(tester, mouse, 'Other');
    await wait(tester, 400);
    expect(shows('In more'), isFalse);
    expect(shows('In other'), isTrue);
    await tester.settleMotion();
    controller.close();
    await tester.settleMotion();
  }, variant: _desktops);

  testWidgets('a menu that opens under a mouse that lies still opens no '
      'submenu until it moves', (tester) async {
    await tester.pumpWidget(
      GlassTestApp(
        home: Align(alignment: Alignment.topCenter, child: menu()),
      ),
    );
    controller.open();
    await tester.settleMotion();
    final at = tester.getCenter(find.text('More'));
    controller.close();
    await tester.settleMotion();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: at);
    addTearDown(mouse.removePointer);
    await tester.pump();
    controller.open();
    await tester.settleMotion();
    await wait(tester, 960);
    expect(shows('In more'), isFalse);
    await mouse.moveBy(const Offset(1, 0));
    await mouse.moveBy(const Offset(1, 0));
    await wait(tester, 400);
    expect(shows('In more'), isTrue);
    await tester.settleMotion();
    controller.close();
    await tester.settleMotion();
  }, variant: _desktops);

  testWidgets('elsewhere a submenu opens on a click alone', (tester) async {
    final mouse = await open(tester);
    await over(tester, mouse, 'More');
    await wait(tester, 960);
    expect(shows('In more'), isFalse);
    await mouse.down(tester.getCenter(find.text('More')));
    await mouse.up();
    await tester.settleMotion();
    expect(shows('In more'), isTrue);
    controller.close();
    await tester.settleMotion();
  }, variant: const TargetPlatformVariant({.iOS, .android}));

  testWidgets('the keys go on from the row the mouse is at', (
    tester,
  ) async {
    final mouse = await open(tester);
    await over(tester, mouse, 'Copy');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.settleMotion();
    expect(shows('In more'), isTrue);
    controller.close();
    await tester.settleMotion();
  }, variant: _desktops);

  testWidgets('a controller opens the menu it is given to now, and no more '
      'the one it had', (tester) async {
    final (a, b) = (GlassMenuController(), GlassMenuController());
    Future<void> give(
      GlassMenuController? one,
      GlassMenuController? two,
    ) => tester.pumpWidget(
      GlassTestApp(
        home: Column(
          children: [
            menu(by: one ?? GlassMenuController(), name: ' one'),
            menu(by: two ?? GlassMenuController(), name: ' two'),
          ],
        ),
      ),
    );
    Future<String?> opens(GlassMenuController by) async {
      by.open();
      await tester.settleMotion();
      expect(by.isOpen, shows('Copy one') || shows('Copy two'));
      final open = [
        for (final name in ['one', 'two'])
          if (shows('Copy $name')) name,
      ].singleOrNull;
      by.close();
      await tester.settleMotion();
      return open;
    }

    await give(a, b);
    expect(await opens(a), 'one');
    expect(await opens(b), 'two');
    // They change places in one build.
    await give(b, a);
    expect(await opens(a), 'two');
    expect(await opens(b), 'one');
    await give(null, a);
    expect(await opens(b), isNull);
    expect(await opens(a), 'two');
    await tester.pumpWidget(const SizedBox());
    expect(await opens(a), isNull);
  });
}
