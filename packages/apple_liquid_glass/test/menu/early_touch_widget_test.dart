import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/device_time.dart';

const _titles = ['Copy', 'Share', 'Rename', 'Delete'];
final _button = find.byKey(const Key('button'));

Widget _app(List<String> log) => GlassTestApp(
  home: Stack(
    children: [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => log.add('page'),
          child: const SizedBox.expand(),
        ),
      ),
      Align(
        alignment: const Alignment(0, -0.6),
        child: GlassMenuAnchor(
          menuChildren: [
            for (final title in _titles)
              GlassMenuItem(title: title, onPressed: () => log.add(title)),
          ],
          builder: (context, controller, child) => GlassButton(
            key: const Key('button'),
            onPressed: controller.open,
            child: const Text('More'),
          ),
        ),
      ),
    ],
  ),
);

void main() {
  final haptics = MotionHapticRecorder();

  setUp(haptics.clear);

  // Opens the menu once by a tap and returns the centres of its rows, then
  // closes it.
  Future<Map<String, Offset>> rows(WidgetTester tester) async {
    await tester.tap(_button);
    await tester.settleMotion();
    final centres = {
      for (final title in _titles) title: tester.getCenter(find.text(title)),
    };
    await tester.tapAt(const Offset(380, 860));
    await tester.settleMotion();
    expect(find.text('Copy'), findsNothing);
    return centres;
  }

  testWidgets('a finger put down between the tap and the opening belongs to '
      'the menu: lifted on a row once it shows, it chooses that row', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final log = <String>[];
    await tester.pumpWidget(_app(log));
    final centres = await rows(tester);
    log.clear();
    await tester.tap(_button);
    await tester.pump(glassPumpStep);
    expect(find.text('Rename'), findsNothing);
    final finger = await tester.startGesture(centres['Rename']!);
    await tester.pumpMotionFrames(30);
    expect(find.text('Rename'), findsOneWidget);
    await finger.up();
    await tester.settleMotion();
    // No barrier shows yet, so the page under the finger hears it too.
    expect(log, ['page', 'Rename']);
    expect(find.text('Rename'), findsNothing);
  });

  testWidgets('a tap outside between the tap and the opening closes the '
      'menu with no action and reaches the page', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final log = <String>[];
    await tester.pumpWidget(_app(log));
    await tester.tap(_button);
    await tester.pump(glassPumpStep);
    await tester.tapAt(const Offset(380, 860));
    await tester.settleMotion();
    expect(log, ['page']);
    expect(find.text('Copy'), findsNothing);
  });

  testWidgets('an early finger that slides over the open menu clicks for the '
      'rows it comes onto and chooses the one it lifts from', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final log = <String>[];
    await tester.pumpWidget(
      MotionHapticScope(player: haptics, child: _app(log)),
    );
    final centres = await rows(tester);
    log.clear();
    haptics.clear();
    await tester.tap(_button);
    await tester.pump(glassPumpStep);
    final from = centres['Copy']!;
    final to = centres['Delete']!;
    final finger = await tester.startGesture(from);
    await tester.pumpMotionFrames(30);
    for (var i = 1; i <= 10; i++) {
      await finger.moveTo(Offset.lerp(from, to, i / 10)!);
      await tester.pump(glassPumpStep);
    }
    await finger.up();
    await tester.settleMotion();
    expect(haptics.played, hasLength(greaterThanOrEqualTo(2)));
    expect(haptics.played.toSet(), {MotionHaptic.selection});
    expect(log, ['Delete']);
  });

  // The menu opens 89 ms after the tap: a finger that lifts at 92 does so
  // before its first frame, and the hold of a finger on the button takes it
  // over only later than the last of these.
  for (final (where, chosen) in [
    ('the button', 'Copy'),
    ('a row', 'Rename'),
    ('a point off the menu', null),
  ]) {
    for (final lifts in [80, 92, 110, 150, 200]) {
      testWidgets('the second tap of a double tap, on $where, lifted $lifts ms '
          'after the first, ${chosen == null ? 'closes' : 'chooses from'} the '
          'menu', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final now = pinDeviceTime(tester);
        final log = <String>[];
        await tester.pumpWidget(_app(log));
        final centres = await rows(tester);
        log.clear();
        final at = switch (where) {
          'the button' => tester.getCenter(_button),
          'a row' => centres[chosen]!,
          _ => const Offset(380, 860),
        };
        final first = await tester.createGesture();
        await first.down(tester.getCenter(_button), timeStamp: now());
        await tester.pumpMotionFrames(4);
        await first.up(timeStamp: now());
        final lift = now() + Duration(milliseconds: lifts);
        await tester.pumpMotionFrames(2);
        final second = await tester.createGesture(pointer: 2);
        await second.down(at, timeStamp: now());
        while (now() + glassPumpStep <= lift) {
          await tester.pump(glassPumpStep);
        }
        await tester.binding.delayed(lift - now());
        await second.up(timeStamp: now());
        await tester.settleMotion();
        expect(log.where((told) => told != 'page'), [?chosen]);
        expect(find.text('Rename'), findsNothing);
      });
    }
  }
}
