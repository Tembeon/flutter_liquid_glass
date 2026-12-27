// The look of a drag under a GlassScope, read from the pixels of the screen:
// the platter and its shadow, the count of a stack, the place that would take
// it, and the ring of what the keys are at.

import 'dart:ui' show PointerDeviceKind;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _page = Color(0xFF808080);
const _tint = Color(0xFFFF0000);

/// A thing of 200 by 80 at (100, 100) and a place of 200 by 80 at (100, 400).
class const _Screen({
  final BorderRadius? corners,
  final List<String> carries = const ['a'],
  final Brightness brightness = Brightness.light,
  final TextDirection direction = TextDirection.ltr,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTestApp(
    theme: const GlassThemeData(primaryColor: _tint),
    traits: GlassTraitsOverrideData(brightness: brightness),
    textDirection: direction,
    home: ColoredBox(
      color: _page,
      child: Stack(
        children: [
          Positioned(
            left: 100,
            top: 100,
            child: MotionDragSource<String>(
              item: 'a',
              carries: () => carries,
              borderRadius: corners,
              child: const SizedBox(width: 200, height: 80, child: _Name()),
            ),
          ),
          Positioned(
            left: 100,
            top: 400,
            child: MotionDropTarget<String>(
              semanticLabel: 'Done',
              borderRadius: const BorderRadius.all(Radius.circular(20)),
              onDrop: (_) {},
              child: const SizedBox(width: 200, height: 80),
            ),
          ),
        ],
      ),
    ),
  );
}

class const _Name() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const Center(child: Text('a'));
}

/// The color the screen shows at [at].
Future<Color> _shown(WidgetTester tester, Offset at) async {
  final view = tester.binding.renderViews.single;
  final ratio = view.flutterView.devicePixelRatio;
  final data = await tester.runAsync(() async {
    final image = await (view.debugLayer! as OffsetLayer).toImage(
      at * ratio & const Size.square(1),
    );
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  final [red, green, blue, ...] = data!.buffer.asUint8List();
  return Color.fromARGB(255, red, green, blue);
}

/// How bright the screen is at [at]: 0 black, 1 white.
Future<double> _light(WidgetTester tester, Offset at) async =>
    (await _shown(tester, at)).computeLuminance();

const _home = Offset(200, 140);

Future<TestGesture> _lift(WidgetTester tester) async {
  final mouse = await tester.startGesture(
    _home,
    kind: PointerDeviceKind.mouse,
  );
  await mouse.moveBy(const Offset(0, 6));
  await tester.pump();
  return mouse;
}

/// Holds the thing with its middle at [at], until all is at rest.
Future<void> _hold(WidgetTester tester, TestGesture mouse, Offset at) async {
  await mouse.moveTo(at);
  await tester.pumpMotionFrames(60);
}

void main() {
  const held = Offset(500, 200);
  final page = _page.computeLuminance();

  testWidgets('a thing whose corners are known lies on a platter in the hand, '
      'which throws a shadow, and lies as it was once it has landed', (
    tester,
  ) async {
    await tester.pumpWidget(
      const _Screen(corners: BorderRadius.all(Radius.circular(24))),
    );
    expect(await _shown(tester, _home + const Offset(60, 0)), _page);
    final mouse = await _lift(tester);
    // It comes with the lift.
    var last = page;
    for (var i = 0; i < 4; i++) {
      await tester.pump(glassPumpStep);
      final now = await _light(tester, _home + const Offset(60, 6));
      expect(now, greaterThan(last), reason: '$i');
      last = now;
    }
    expect(last, lessThan(0.99));
    await _hold(tester, mouse, held);
    expect(await _light(tester, held + const Offset(60, 0)), 1);
    // 1.04 as large: 208 by 83.2, its corners round.
    expect(await _light(tester, held + const Offset(102, 0)), 1);
    expect(await _light(tester, held + const Offset(102, 39)), lessThan(0.9));
    // The shadow: darkest at the lower edge, gone further out.
    final near = await _light(tester, held + const Offset(0, 44));
    final far = await _light(tester, held + const Offset(0, 62));
    final above = await _light(tester, held - const Offset(0, 44));
    expect(near, lessThan(page - 0.02));
    expect(far, greaterThan(near));
    expect(above, inExclusiveRange(near, page));
    expect(await _shown(tester, held + const Offset(0, 100)), _page);
    // Its place is empty.
    expect(await _shown(tester, _home + const Offset(60, 0)), _page);

    await mouse.cancel();
    await tester.settleMotion();
    expect(await _shown(tester, _home + const Offset(60, 0)), _page);
    expect(await _shown(tester, _home + const Offset(0, 44)), _page);
    expect(await _shown(tester, held + const Offset(60, 0)), _page);
  });

  testWidgets('a thing whose corners the app does not say has no platter', (
    tester,
  ) async {
    await tester.pumpWidget(const _Screen());
    final mouse = await _lift(tester);
    await _hold(tester, mouse, held);
    expect(tester.getRect(find.byType(_Name)).width, closeTo(208, 0.1));
    expect(await _shown(tester, held + const Offset(60, 0)), _page);
    expect(await _shown(tester, held + const Offset(0, 44)), _page);
    await mouse.cancel();
    await tester.settleMotion();
  });

  testWidgets('the platter goes dark with the app, in the hand', (
    tester,
  ) async {
    const corners = BorderRadius.all(Radius.circular(24));
    await tester.pumpWidget(const _Screen(corners: corners));
    final mouse = await _lift(tester);
    await _hold(tester, mouse, held);
    expect(await _light(tester, held + const Offset(60, 0)), 1);
    await tester.pumpWidget(
      const _Screen(corners: corners, brightness: Brightness.dark),
    );
    await tester.settleMotion();
    expect(await _light(tester, held + const Offset(60, 0)), lessThan(0.05));
    await mouse.cancel();
    await tester.settleMotion();
  });

  for (final direction in TextDirection.values) {
    testWidgets('a stack says how many it is of, at the corner where a line '
        'ends, ${direction.name}', (tester) async {
      for (final many in [false, true]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _Screen(
            carries: [
              'a',
              if (many)
                for (var i = 0; i < 11; i++) '$i',
            ],
            direction: direction,
          ),
        );
        final mouse = await _lift(tester);
        if (!many) {
          await _hold(tester, mouse, held);
          expect(find.textContaining('1'), findsNothing);
          expect(find.byType(Text), findsOneWidget);
          await mouse.cancel();
          await tester.settleMotion();
          continue;
        }
        final corner = switch (direction) {
          TextDirection.ltr => const Offset(104, -41.6),
          TextDirection.rtl => const Offset(-104, -41.6),
        };
        await _hold(tester, mouse, held);
        final count = tester.getCenter(find.text('12'));
        expect((count - held - corner).distance, lessThan(14));
        final badge = tester.getRect(
          find
              .ancestor(
                of: find.text('12'),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        expect(badge.height, closeTo(25, 1));
        expect(badge.width, greaterThan(badge.height));
        // Past the corner of the thing by 8.
        expect(held.dy - 41.6 - badge.top, closeTo(8.3, 0.2));
        expect(
          await _shown(tester, badge.centerLeft + const Offset(3, 0)),
          _tint,
        );
        // A white 1 or 2 on it.
        expect(
          await _light(tester, badge.topLeft + const Offset(0.5, 0.5)),
          closeTo(page, 0.01),
          reason: 'it is round',
        );
        await mouse.cancel();
        await tester.settleMotion();
        expect(find.text('12'), findsNothing);
      }
    });
  }

  testWidgets('a place fills with the tint while it would take what is held '
      'over it', (tester) async {
    await tester.pumpWidget(const _Screen());
    // The held thing is 208 by 83 and shows nothing of its own but its name.
    const place = Offset(200, 440);
    const inside = Offset(150, 440);
    const corner = Offset(101, 401);
    final filled = Color.alphaBlend(_tint.withValues(alpha: 0.18), _page);
    final mouse = await _lift(tester);
    await _hold(tester, mouse, held);
    expect(await _shown(tester, inside), _page, reason: 'only offered');
    await mouse.moveTo(place);
    final reds = <double>[];
    for (var i = 0; i < 12; i++) {
      await tester.pump(glassPumpStep);
      reds.add((await _shown(tester, inside)).r);
    }
    expect(reds.first, lessThan(filled.r));
    expect(
      reds.where((red) => red > _page.r && red < filled.r - 0.01).length,
      greaterThan(2),
      reason: 'it fades in',
    );
    await tester.settleMotion();
    final now = await _shown(tester, inside);
    expect(now.r, closeTo(filled.r, 0.01));
    expect(now.g, closeTo(filled.g, 0.01));
    expect(await _shown(tester, corner), _page, reason: 'its corners');
    await _hold(tester, mouse, held);
    expect(await _shown(tester, inside), _page);
    await mouse.cancel();
    await tester.settleMotion();
  });

  testWidgets('the ring stands on the thing the keys are at, and a reader '
      'hears of it in the words of the app', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(supportsAnnounce: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      const _Screen(corners: BorderRadius.all(Radius.circular(24))),
    );
    // Just inside of the thing's edge.
    const edge = Offset(101, 140);
    expect(await _shown(tester, edge), _page);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.settleMotion();
    expect(await _shown(tester, edge), isNot(_page));
    expect(await _shown(tester, const Offset(150, 140)), _page);

    List<String> said() => [
      for (final a in tester.takeAnnouncements()) a.message,
    ];
    said();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.settleMotion();
    expect(DragPlaces.of(tester.view).held, isNotNull);
    expect(said(), ['Picked up']);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.settleMotion();
    expect(said(), ['Done']);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.settleMotion();
    expect(said(), ['Moved to Done']);
    semantics.dispose();
  });
}
