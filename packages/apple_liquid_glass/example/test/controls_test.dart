import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/controls/dial.dart';
import 'package:apple_liquid_glass_example/controls/drawer.dart';
import 'package:apple_liquid_glass_example/controls/reaction_bar.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Moves a finger from [from] by [by] in 15 frames, with the stamps a real
/// one has, so that its release has a speed.
Future<void> _throw(WidgetTester tester, Offset from, Offset by) async {
  const frame = Duration(milliseconds: 16);
  final finger = await tester.startGesture(from);
  for (var i = 1; i <= 15; i++) {
    await finger.moveTo(from + by * (i / 15), timeStamp: frame * i);
    await tester.pump(frame);
  }
  await finger.up(timeStamp: frame * 15);
}

void main() {
  group('a dial', () {
    Future<List<int>> pump(WidgetTester tester, {bool refuses = false}) async {
      final told = <int>[];
      var value = 3;
      await tester.pumpWidget(
        GlassTestApp(
          home: StatefulBuilder(
            builder: (context, setState) => Center(
              child: GlassDial(
                value: value,
                detents: 13,
                semanticLabel: 'Timer',
                onChanged: (to) {
                  told.add(to);
                  if (!refuses) setState(() => value = to);
                },
              ),
            ),
          ),
        ),
      );
      return told;
    }

    test('runs on past a fast release and rests on a stop', () {
      final dial = DialMotion(3, 12)
        ..grab(0, const Offset(0, -60))
        ..follow(0.1, const Offset(30, -52))
        ..release(0.1, 12)
        ..advance(3);
      expect(dial.heading, greaterThan(7));
      expect(dial.shown, closeTo(dial.heading, 0.01));
    });

    testWidgets('tells each stop once under a finger', (tester) async {
      final told = await pump(tester);
      final center = tester.getCenter(find.byType(GlassDial));
      final finger = await tester.startGesture(center + const Offset(0, -70));
      for (var i = 1; i <= 12; i++) {
        final arm = Offset.fromDirection(-1.5707 + i * 0.1, 70);
        await finger.moveTo(center + arm);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      await tester.settleMotion();
      expect(told, containsAllInOrder([4, 5]));
      expect(told.toSet(), hasLength(told.length));
    });

    testWidgets('steps by the keys, and back when the app refuses', (
      tester,
    ) async {
      for (final refuses in [false, true]) {
        await pump(tester, refuses: refuses);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.settleMotion();
        expect(
          tester.getSemantics(find.byType(GlassDial)),
          isSemantics(value: refuses ? '3' : '4', isSlider: true),
        );
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  for (final direction in TextDirection.values) {
    group('in ${direction.name},', () {
      testWidgets('the finger that opens a reaction bar picks from it', (
        tester,
      ) async {
        GlassTestWindows.iPhone.apply(tester);
        final picked = <Object>[];
        await tester.pumpWidget(
          GlassTestApp(
            textDirection: direction,
            home: Center(
              child: GlassReactionBar(
                semanticLabel: 'React',
                closeLabel: 'Close',
                onReacted: picked.add,
                reactions: [
                  for (final id in ['heart', 'star', 'sun', 'moon'])
                    Reaction(id, Text(id[0]), id),
                ],
                child: const SizedBox.square(dimension: 48),
              ),
            ),
          ),
        );
        final center = tester.getCenter(find.byType(GlassReactionBar));
        final finger = await tester.startGesture(center);
        await tester.pump(const Duration(milliseconds: 320));
        await tester.pumpMotionFrames(30);
        final side = direction == TextDirection.ltr ? 22.0 : -22.0;
        await finger.moveTo(center + Offset(side, -62));
        await tester.pumpMotionFrames(10);
        await finger.up();
        await tester.settleMotion();
        expect(picked, ['sun']);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
        await tester.settleMotion();
        await tester.sendKeyEvent(
          direction == TextDirection.ltr
              ? LogicalKeyboardKey.arrowRight
              : LogicalKeyboardKey.arrowLeft,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.settleMotion();
        expect(picked, ['sun', 'star']);
      });

      testWidgets('a drawer follows the finger, comes back from a short pull '
          'and goes by a throw or by Back', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        await tester.pumpWidget(
          GlassTestApp(
            textDirection: direction,
            home: Builder(
              builder: (context) => Center(
                child: GlassButton(
                  onPressed: () => showGlassDrawer<void>(
                    context: context,
                    semanticLabel: 'Folders',
                    barrierLabel: 'Close',
                    builder: (context) => const Text('Inbox'),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        final inbox = find.text('Inbox');
        Future<void> open() async {
          await tester.tap(find.text('Open'));
          await tester.settleMotion();
          expect(inbox, findsOneWidget);
        }

        final out = direction == TextDirection.ltr ? -1.0 : 1.0;
        await open();
        final grip = tester.getCenter(inbox) + const Offset(0, 300);
        final rest = tester.getTopLeft(inbox).dx;
        final finger = await tester.startGesture(grip);
        await finger.moveBy(Offset(out * 40, 0));
        await finger.moveBy(Offset(out * 20, 0));
        await tester.pump();
        expect(tester.getTopLeft(inbox).dx, isNot(closeTo(rest, 20)));
        await finger.up();
        await tester.settleMotion();
        expect(tester.getTopLeft(inbox).dx, closeTo(rest, 0.5));

        await _throw(tester, grip, Offset(out * 160, 0));
        await tester.settleMotion();
        expect(inbox, findsNothing);

        await open();
        await tester.binding.handlePopRoute();
        await tester.settleMotion();
        expect(inbox, findsNothing);
      });
    });
  }

  testWidgets('the theme dresses them as it does the stock controls', (
    tester,
  ) async {
    await tester.pumpWidget(
      GlassTestApp(
        theme: const GlassThemeData(styles: [DialStyle(diameter: 120)]),
        home: Center(
          child: GlassDial(
            value: 0,
            detents: 5,
            semanticLabel: 'Timer',
            onChanged: (_) {},
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(GlassDial)), const Size.square(120));
  });
}
