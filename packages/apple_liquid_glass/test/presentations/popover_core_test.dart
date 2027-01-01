import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../motion/fixtures/resolve_rounds.dart';
import 'support.dart' show screenWindow;

const _source = Key('source');

Widget _app({
  required void Function(BuildContext context) onPresent,
  ValueNotifier<Offset>? shift,
  ValueNotifier<bool>? shown,
  ScrollController? scroll,
  ValueNotifier<int>? tick,
}) {
  Widget anchor = Builder(
    builder: (context) => GestureDetector(
      key: _source,
      behavior: HitTestBehavior.opaque,
      onTap: () => onPresent(context),
      child: const SizedBox(width: 120, height: 48),
    ),
  );
  if (shift != null) {
    anchor = ValueListenableBuilder(
      valueListenable: shift,
      builder: (context, offset, child) =>
          Transform.translate(offset: offset, child: child),
      child: anchor,
    );
  }
  if (shown != null) {
    anchor = ValueListenableBuilder(
      valueListenable: shown,
      builder: (context, shown, child) =>
          shown ? child! : const SizedBox(width: 120, height: 48),
      child: anchor,
    );
  }
  Widget page = ColoredBox(
    color: const Color(0xFFF2F2F7),
    child: scroll == null
        ? Center(child: anchor)
        : ListView(
            controller: scroll,
            children: [
              const SizedBox(height: 300),
              Center(child: anchor),
              const SizedBox(height: 2000),
            ],
          ),
  );
  if (tick != null) page = withRepaintTick(tick, page);
  return GlassTestApp(home: page);
}

bool _near(Rect a, Rect b) =>
    (a.topLeft - b.topLeft).distance < 1e-6 &&
    (a.bottomRight - b.bottomRight).distance < 1e-6;

void _popover(BuildContext context, {WidgetBuilder? builder}) => unawaited(
  showGlassPopover<void>(
    context: context,
    anchor: GlassAnchor.context(context),
    adaptation: GlassPopoverAdaptation.none,
    builder:
        builder ??
        (context) => const SizedBox(width: 200, height: 100, child: Text('In')),
  ),
);

PopoverShape _shapeOf(WidgetTester tester) => tester
    .widget<GlassPopoverBackground>(find.byType(GlassPopoverBackground))
    .details
    .shape;

void main() {
  group('GlassAnchor', () {
    test('a rect anchor is where it was given, and equal to one of the same '
        'rect', () {
      // Built as the test runs: two const anchors of one rect are one object.
      GlassAnchor anchor({double left = 10}) =>
          GlassAnchor.rect(Rect.fromLTWH(left, 20, 30, 40));
      expect(anchor().locate(), const Rect.fromLTWH(10, 20, 30, 40));
      expect(anchor(), anchor());
      expect(anchor().hashCode, anchor().hashCode);
      expect(anchor(), isNot(anchor(left: 11)));
    });

    test('a source anchor is nowhere until a view lays its source out, and '
        'equal only to one of the same source', () {
      final source = MotionSource();
      expect(GlassAnchor.source(source).locate(), isNull);
      expect(GlassAnchor.source(source), GlassAnchor.source(source));
      expect(
        GlassAnchor.source(source),
        isNot(GlassAnchor.source(MotionSource())),
      );
    });

    testWidgets('a context anchor is its box in global coordinates, or a rect '
        'in it, and nowhere once its widget has gone', (tester) async {
      screenWindow(const Size(1024, 768)).apply(tester);
      late BuildContext anchor;
      await tester.pumpWidget(_app(onPresent: (context) => anchor = context));
      await tester.tap(find.byKey(_source));
      final box = tester.getRect(find.byKey(_source));
      expect(GlassAnchor.context(anchor).locate(), box);
      expect(
        GlassAnchor.context(
          anchor,
          rect: const Rect.fromLTWH(10, 10, 20, 20),
        ).locate(),
        const Rect.fromLTWH(10, 10, 20, 20).shift(box.topLeft),
      );
      await tester.pumpWidget(const SizedBox());
      expect(GlassAnchor.context(anchor).locate(), isNull);
    });
  });

  group('RawGlassPopover', () {
    testWidgets('follows its anchor in the frame the anchor moves without a '
        'layout of its own, and keeps its shape while it only moves', (
      tester,
    ) async {
      screenWindow(const Size(1024, 768)).apply(tester);
      final shift = ValueNotifier(Offset.zero);
      addTearDown(shift.dispose);
      await tester.pumpWidget(_app(shift: shift, onPresent: _popover));
      await tester.tap(find.byKey(_source));
      await tester.settleMotion();
      final before = tester.getRect(find.text('In'));
      final shape = _shapeOf(tester);
      final outline = shape.outline;

      // A paint transform alone moves the anchor, as a page sliding under
      // a nested navigator's or a dragged sheet's motion does.
      const moved = Offset(37.3, -21.7);
      shift.value = moved;
      await tester.pump();
      final after = tester.getRect(find.text('In'));
      expect(after.left - before.left, closeTo(moved.dx, 1e-6));
      expect(after.top - before.top, closeTo(moved.dy, 1e-6));
      expect(_shapeOf(tester), same(shape));
      expect(_shapeOf(tester).outline, same(outline));
    });

    testWidgets('follows its anchor scrolled under it in the frame of the '
        'scroll', (tester) async {
      screenWindow(const Size(1024, 768)).apply(tester);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(_app(scroll: scroll, onPresent: _popover));
      await tester.tap(find.byKey(_source));
      await tester.settleMotion();
      final before = tester.getRect(find.text('In'));

      for (var i = 1; i <= 3; i++) {
        scroll.jumpTo(i * 30.0);
        await tester.pump();
        final after = tester.getRect(find.text('In'));
        expect(after.left, closeTo(before.left, 1e-6), reason: 'scroll $i');
        expect(after.top - before.top, closeTo(-i * 30.0, 1e-6));
      }
    });

    testWidgets('at rest runs no resolve round in frames drawn for something '
        'else, and one in the frame its anchor moves', (tester) async {
      screenWindow(const Size(1024, 768)).apply(tester);
      final shift = ValueNotifier(Offset.zero);
      addTearDown(shift.dispose);
      final tick = ValueNotifier(0);
      addTearDown(tick.dispose);
      await tester.pumpWidget(
        _app(shift: shift, tick: tick, onPresent: _popover),
      );
      await tester.tap(find.byKey(_source));
      await tester.settleMotion();
      expect(find.text('In'), findsOneWidget);

      expect(
        await viewFlushesPerFrame(
          tester,
          frames: 4,
          frame: () => frameDrivenElsewhere(tester),
        ),
        [1, 1, 1, 1],
        reason: 'frames driven elsewhere',
      );
      expect(
        await viewFlushesPerFrame(
          tester,
          frames: 4,
          frame: () {
            tick.value++;
            return tester.pump(const Duration(milliseconds: 16));
          },
        ),
        [1, 1, 1, 1],
        reason: 'another repaint boundary repaints',
      );
      final before = tester.getRect(find.text('In'));
      expect(
        await viewFlushesPerFrame(
          tester,
          frames: 2,
          frame: () {
            shift.value += const Offset(10, 0);
            return tester.pump(const Duration(milliseconds: 16));
          },
        ),
        [2, 2],
        reason: 'the anchor moves',
      );
      expect(tester.getRect(find.text('In')).left - before.left, 20);
    });

    // The popover of a [size] box on a phone, its anchor moved by [shift] from
    // the middle.
    Future<Rect Function()> open(
      WidgetTester tester,
      ValueNotifier<Offset> shift, {
      Widget content = const SizedBox(key: Key('box'), width: 240, height: 300),
    }) async {
      screenWindow(const Size(402, 874)).apply(tester);
      await tester.pumpWidget(
        _app(
          shift: shift,
          onPresent: (context) => _popover(context, builder: (_) => content),
        ),
      );
      await tester.tap(find.byKey(_source));
      await tester.settleMotion();
      return () => tester.getRect(find.byKey(const Key('box')));
    }

    // Opens it 300 tall and moves its anchor up to where 278 are left above it.
    Future<Rect Function()> squeezed(
      WidgetTester tester,
      ValueNotifier<double> height, {
      ValueNotifier<Offset>? shift,
    }) async {
      final at = shift ?? ValueNotifier(Offset.zero);
      if (shift == null) addTearDown(at.dispose);
      final box = await open(
        tester,
        at,
        content: ValueListenableBuilder(
          valueListenable: height,
          builder: (_, height, _) =>
              SizedBox(key: const Key('box'), width: 240, height: height),
        ),
      );
      expect(_shapeOf(tester).arrowDirection, GlassPopoverArrowDirection.down);
      expect(box().bottom, closeTo(413 - 13, 0.01));
      at.value = const Offset(0, -60);
      await tester.pump(glassPumpStep);
      expect(_shapeOf(tester).arrowDirection, GlassPopoverArrowDirection.down);
      expect(box().top, closeTo(62, 1e-6));
      expect(box().height, closeTo(278, 1e-6));
      return box;
    }

    // Where it stands below its anchor then.
    const landing = 413 - 60 + 48 + 13;

    testWidgets('goes to the side that shows more of it as its content grows, '
        'its arrow drawing in and growing out', (tester) async {
      final height = ValueNotifier<double>(300);
      addTearDown(height.dispose);
      final box = await squeezed(tester, height);

      final before = box();
      height.value = 320;
      await tester.pump(glassPumpStep);
      expect(box().top, closeTo(before.top, 1e-6), reason: 'no cut');
      expect(_shapeOf(tester).arrowDirection, GlassPopoverArrowDirection.down);

      var last = box().top;
      final arrows = <double>[];
      for (var i = 0; i < 60; i++) {
        await tester.pump(glassPumpStep);
        final top = box().top;
        expect((top - last).abs(), lessThan(50), reason: 'frame $i');
        last = top;
        final shape = _shapeOf(tester);
        final vertical = shape.bounds.height - shape.content.height;
        arrows.add(
          shape.arrowDirection == GlassPopoverArrowDirection.down
              ? vertical
              : -vertical,
        );
      }
      expect(last, closeTo(landing, 0.5));
      expect(_shapeOf(tester).arrowDirection, GlassPopoverArrowDirection.up);
      expect(arrows.first, inExclusiveRange(0, 13));
      expect(arrows.last, closeTo(-13, 0.01));
      for (var i = 1; i < arrows.length; i++) {
        expect(arrows[i], lessThanOrEqualTo(arrows[i - 1] + 1e-6));
      }
      expect(tester.takeException(), isNull);

      // Smaller again it goes back above, which holds it whole then.
      height.value = 200;
      await tester.settleMotion();
      expect(_shapeOf(tester).arrowDirection, GlassPopoverArrowDirection.down);
      expect(box().bottom, closeTo(413 - 60 - 13, 0.01));
    });

    testWidgets('goes with an anchor in a page that scrolls to the top as on '
        'iOS: squeezed above it, below it from one frame to the next, off the '
        'screen and back', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        _app(
          scroll: scroll,
          onPresent: (context) => unawaited(
            showGlassPopover<void>(
              context: context,
              anchor: GlassAnchor.context(context),
              adaptation: GlassPopoverAdaptation.none,
              modal: false,
              builder: (_) =>
                  const SizedBox(key: Key('box'), width: 220, height: 180),
            ),
          ),
        ),
      );
      final from = tester.getRect(find.byKey(_source)).top;
      await tester.tap(find.byKey(_source));
      await tester.settleMotion();
      // The anchor's y, the side of it and the popover's top and height.
      for (final (y, side, top, height) in [
        (280.0, GlassPopoverArrowDirection.down, 87.0, 180.0),
        (220.0, GlassPopoverArrowDirection.down, 62.0, 145.0),
        (164.0, GlassPopoverArrowDirection.down, 62.0, 89.0),
        (160.0, GlassPopoverArrowDirection.up, 221.0, 180.0),
        (40.0, GlassPopoverArrowDirection.up, 101.0, 180.0),
        (-150.0, GlassPopoverArrowDirection.up, -89.0, 180.0),
        (254.0, GlassPopoverArrowDirection.up, 315.0, 180.0),
        (256.0, GlassPopoverArrowDirection.down, 63.0, 180.0),
      ]) {
        scroll.jumpTo(from - y);
        await tester.pump(glassPumpStep);
        expect(tester.getRect(find.byKey(_source, skipOffstage: false)).top, y);
        final box = tester.getRect(
          find.byKey(const Key('box'), skipOffstage: false),
        );
        expect(_shapeOf(tester).arrowDirection, side, reason: '$y');
        expect(box.top, closeTo(top, 1e-6), reason: '$y');
        expect(box.height, closeTo(height, 1e-6), reason: '$y');
      }
    });

    testWidgets('samples the field of the shape it shows alone, and of the '
        'smallest before it has a place', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(_app(onPresent: _popover));
      final built = <PopoverShape>[];
      debugOnRebuildDirtyWidget = (element, _) {
        if (element.widget case GlassPopoverBackground(:final details)) {
          built.add(details.shape);
        }
      };
      addTearDown(() => debugOnRebuildDirtyWidget = null);
      await tester.tap(find.byKey(_source));
      await tester.pump();
      await tester.settleMotion();
      debugOnRebuildDirtyWidget = null;
      int nodes(PopoverShape shape) =>
          shape.outline.field!.columns * shape.outline.field!.rows;
      final [unplaced, shown] = built;
      expect(
        shown,
        tester
            .widget<GlassPopoverBackground>(find.byType(GlassPopoverBackground))
            .details
            .shape,
      );
      expect(nodes(unplaced), lessThan(nodes(shown) / 10));
    });

    testWidgets('changes sides at once under Reduce Motion', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final height = ValueNotifier<double>(300);
      addTearDown(height.dispose);
      final box = await squeezed(tester, height);
      height.value = 320;
      await tester.pump(glassPumpStep);
      expect(_shapeOf(tester).arrowDirection, GlassPopoverArrowDirection.up);
      expect(box().top, closeTo(landing, 0.01));
    });

    testWidgets('turns back on its way without a cut', (tester) async {
      final height = ValueNotifier<double>(300);
      addTearDown(height.dispose);
      final box = await squeezed(tester, height);
      var last = box().center;
      final sides = <GlassPopoverArrowDirection>[];
      // The content grows and shrinks faster than the popover changes sides.
      for (var frame = 0; frame < 70; frame++) {
        height.value = (frame ~/ 14).isEven ? 320 : 200;
        await tester.pump(glassPumpStep);
        final center = box().center;
        expect((center - last).distance, lessThan(75), reason: '$frame');
        last = center;
        final side = _shapeOf(tester).arrowDirection;
        if (side != sides.lastOrNull) sides.add(side);
      }
      expect(sides, hasLength(greaterThan(3)));
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
    });

    testWidgets('stays in the window on its way to a side that moves there', (
      tester,
    ) async {
      final shift = ValueNotifier(Offset.zero);
      addTearDown(shift.dispose);
      final height = ValueNotifier<double>(300);
      addTearDown(height.dispose);
      final box = await squeezed(tester, height, shift: shift);
      // To the other side while the source goes up, as over a keyboard that
      // rises: the place below follows it past where the popover left.
      height.value = 320;
      var y = shift.value.dy;
      var lowest = 0.0;
      while (y > -420) {
        y -= 40;
        shift.value = Offset(0, y);
        await tester.pump(glassPumpStep);
        lowest = math.min(lowest, box().top);
      }
      expect(lowest, 0);
      expect(_shapeOf(tester).arrowDirection, GlassPopoverArrowDirection.up);
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
    });

    testWidgets('has a shape in every frame, whatever its anchor, its window '
        'and its content do on its way', (tester) async {
      for (var seed = 0; seed < 40; seed++) {
        final random = math.Random(seed);
        double between(double a, double b) => a + (b - a) * random.nextDouble();
        final shift = ValueNotifier(Offset.zero);
        final box = ValueNotifier(const Size(240, 300));
        await open(
          tester,
          shift,
          content: ValueListenableBuilder(
            valueListenable: box,
            builder: (_, box, _) => SizedBox.fromSize(size: box),
          ),
        );
        for (var step = 0; step < 24; step++) {
          switch (random.nextInt(4)) {
            case 0:
              shift.value = Offset(between(-180, 180), between(-420, 420));
            case 1:
              box.value = Size(between(40, 380), between(40, 800));
            case 2:
              tester.view.physicalSize =
                  Size(between(320, 1376), between(320, 1376)) *
                  tester.view.devicePixelRatio;
          }
          await tester.pump(glassPumpStep);
          expect(tester.takeException(), isNull, reason: '$seed, step $step');
          final Rect(:width, :height) = _shapeOf(tester).content;
          expect(width, greaterThan(0), reason: '$seed, step $step');
          expect(height, greaterThan(0), reason: '$seed, step $step');
        }
        await tester.pumpWidget(const SizedBox());
        shift.dispose();
        box.dispose();
      }
    });

    testWidgets('follows its anchor without laying its content out again', (
      tester,
    ) async {
      final shift = ValueNotifier(Offset.zero);
      addTearDown(shift.dispose);
      var layouts = 0;
      await open(
        tester,
        shift,
        content: LayoutBuilder(
          builder: (context, _) {
            layouts++;
            return const SizedBox(key: Key('box'), width: 240, height: 300);
          },
        ),
      );
      layouts = 0;
      for (var i = 1; i <= 10; i++) {
        shift.value = Offset(i * 3, 0);
        await tester.pump(glassPumpStep);
      }
      expect(layouts, 0);
    });

    testWidgets('hears its content shrink while its side squeezes it', (
      tester,
    ) async {
      final shift = ValueNotifier(Offset.zero);
      addTearDown(shift.dispose);
      final height = ValueNotifier<double>(700);
      addTearDown(height.dispose);
      final box = await open(
        tester,
        shift,
        content: ValueListenableBuilder(
          valueListenable: height,
          builder: (_, height, _) =>
              SizedBox(key: const Key('box'), width: 380, height: height),
        ),
      );
      expect(box().height, lessThan(500));
      height.value = 120;
      await tester.pump(glassPumpStep);
      await tester.settleMotion();
      expect(box().height, 120);
      expect(_shapeOf(tester).content.height, closeTo(120, 1e-6));
    });

    for (final (motion, still) in [
      ('', false),
      (' under Reduce Motion', true),
    ]) {
      testWidgets('leaves whole on the side it stands on, along with an anchor '
          'that goes$motion', (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: still);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        final shift = ValueNotifier(Offset.zero);
        addTearDown(shift.dispose);
        Future<List<Rect>> leave(Offset step) async {
          shift.value = Offset.zero;
          final box = await open(tester, shift);
          tester.state<NavigatorState>(find.byType(Navigator)).pop();
          await tester.pump();
          final boxes = <Rect>[];
          while (find.byKey(const Key('box')).evaluate().isNotEmpty) {
            expect(
              _shapeOf(tester).arrowDirection,
              GlassPopoverArrowDirection.down,
            );
            boxes.add(box().shift(-shift.value));
            shift.value += step;
            await tester.pump(glassPumpStep);
          }
          return boxes;
        }

        final inPlace = await leave(Offset.zero);
        for (final step in const [
          Offset(0, -40),
          Offset(0, 60),
          Offset(50, 0),
        ]) {
          expect(
            await leave(step),
            [
              for (final box in inPlace)
                rectMoreOrLessEquals(box, epsilon: 0.01),
            ],
            reason: 'by $step a frame',
          );
        }
      });
    }

    testWidgets('opened again as it leaves goes to its place without a cut', (
      tester,
    ) async {
      screenWindow(const Size(402, 874)).apply(tester);
      final shift = ValueNotifier(Offset.zero);
      addTearDown(shift.dispose);
      final motion = PopoverMotion();
      await tester.pumpWidget(
        _app(
          shift: shift,
          onPresent: (context) => Overlay.of(context).insert(
            OverlayEntry(
              builder: (_) => RawGlassPopover(
                anchor: GlassAnchor.context(context),
                motion: motion,
                backgroundBuilder: (context, details) =>
                    GlassPopoverBackground(details: details),
                child: const SizedBox(key: Key('box'), width: 240, height: 300),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(_source));
      await tester.pump();
      motion.open(motion.now);
      await tester.settleMotion();
      Rect box() => tester.getRect(find.byKey(const Key('box')));
      motion.leave(motion.now);
      for (var i = 0; i < 4; i++) {
        shift.value -= const Offset(0, 60);
        await tester.pump(glassPumpStep);
      }
      motion.open(motion.now);
      var last = box();
      for (var i = 0; i < 90; i++) {
        shift.value -= const Offset(0, 0.1);
        await tester.pump(glassPumpStep);
        final now = box();
        expect(
          (now.center - last.center).distance,
          lessThan(45),
          reason: 'frame $i',
        );
        last = now;
      }
      expect(_shapeOf(tester).arrowDirection, GlassPopoverArrowDirection.up);
      expect(last.height, closeTo(300, 0.01));
    });

    testWidgets('stays where it pointed when its anchor leaves', (
      tester,
    ) async {
      screenWindow(const Size(1024, 768)).apply(tester);
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      await tester.pumpWidget(_app(shown: shown, onPresent: _popover));
      await tester.tap(find.byKey(_source));
      await tester.settleMotion();
      final before = tester.getRect(find.text('In'));

      shown.value = false;
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byKey(_source), findsNothing);
      expect(tester.getRect(find.text('In')), before);
      await tester.settleMotion();
      expect(tester.getRect(find.text('In')), before);
    });

    for (final (name, present) in <(String, void Function(BuildContext))>[
      ('a popover', _popover),
      (
        'an action sheet with an anchor',
        (context) => unawaited(
          showGlassActionSheet(
            context: context,
            anchor: GlassAnchor.context(context),
            actions: const [GlassAlertAction(value: 'In', child: Text('In'))],
          ),
        ),
      ),
    ]) {
      testWidgets('$name stands on the core and clips its content to the '
          "popover's body, arrow included", (tester) async {
        screenWindow(const Size(1024, 768)).apply(tester);
        await tester.pumpWidget(_app(onPresent: present));
        await tester.tap(find.byKey(_source));
        await tester.settleMotion();
        expect(find.byType(RawGlassPopover), findsOneWidget);
        final shape = _shapeOf(tester);
        final body = shape.path.getBounds().shift(-shape.content.topLeft);
        final clips = tester.layers.whereType<ClipPathLayer>().where(
          (layer) => _near(layer.clipPath!.getBounds(), body),
        );
        expect(clips, hasLength(1));
        expect(body.size, isNot(shape.content.size));
      });
    }
  });

  group('showGlassPopover', () {
    testWidgets('gives its content no safe area and no keyboard: the popover '
        'keeps clear of both', (tester) async {
      screenWindow(const Size(1024, 768)).apply(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
      late EdgeInsets padding;
      late EdgeInsets insets;
      await tester.pumpWidget(
        _app(
          onPresent: (context) => _popover(
            context,
            builder: (context) {
              padding = MediaQuery.paddingOf(context);
              insets = MediaQuery.viewInsetsOf(context);
              return const SizedBox(width: 200, height: 100, child: Text('In'));
            },
          ),
        ),
      );
      await tester.tap(find.byKey(_source));
      await tester.settleMotion();
      expect(padding, EdgeInsets.zero);
      expect(insets, EdgeInsets.zero);
    });

    testWidgets('given another motion on its way to a new size of its '
        'content goes there', (tester) async {
      PopoverMotion opened() {
        final motion = PopoverMotion(clock: MotionClock.instance);
        return motion..open(motion.clock.now);
      }

      Future<void> show(PopoverMotion motion, {required double height}) =>
          tester.pumpWidget(
            GlassTestApp(
              home: MotionScope(
                motion: motion,
                child: RawGlassPopover(
                  motion: motion,
                  anchor: const GlassAnchor.rect(
                    Rect.fromLTWH(300, 100, 80, 40),
                  ),
                  backgroundBuilder: (context, details) =>
                      GlassPopoverBackground(details: details),
                  child: SizedBox(width: 200, height: height),
                ),
              ),
            ),
          );

      final first = opened();
      await show(first, height: 100);
      await tester.settleMotion();
      await show(first, height: 300);
      await tester.pumpMotionFrames(5);
      expect(_shapeOf(tester).content.height, inExclusiveRange(110, 290));
      await show(opened(), height: 300);
      await tester.settleMotion();
      expect(_shapeOf(tester).content.size, const Size(200, 300));
    });

    testWidgets('moves to a new size of its content also after Reduce Motion '
        'went off and after content that animated its own size', (
      tester,
    ) async {
      final reduced = ValueNotifier(true);
      final height = ValueNotifier<double>(60);
      addTearDown(reduced.dispose);
      addTearDown(height.dispose);
      screenWindow(const Size(1024, 768)).apply(tester);
      await tester.pumpWidget(
        ValueListenableBuilder(
          valueListenable: reduced,
          builder: (context, reduceMotion, child) => MotionTraitsOverride(
            reduceMotion: reduceMotion,
            child: child!,
          ),
          child: _app(
            onPresent: (context) => _popover(
              context,
              builder: (_) => ValueListenableBuilder(
                valueListenable: height,
                builder: (_, height, _) => SizedBox(width: 200, height: height),
              ),
            ),
          ),
        ),
      );
      double shown() => _shapeOf(tester).content.height;
      await tester.tap(find.byKey(_source));
      await tester.settleMotion();
      height.value = 100;
      await tester.pump(glassPumpStep);
      expect(shown(), 100, reason: 'Reduce Motion');
      reduced.value = false;
      await tester.pumpMotionFrames(10);
      height.value = 200;
      await tester.pumpMotionFrames(5);
      expect(shown(), inExclusiveRange(110, 190), reason: 'Reduce Motion off');
      await tester.settleMotion();
      expect(shown(), 200);

      // Longer than the popover's own way to a size takes.
      for (var i = 0; i < 90; i++) {
        height.value -= 1;
        await tester.pump(glassPumpStep);
      }
      expect(shown(), 110, reason: 'carried along');
      await tester.pumpMotionFrames(10);
      height.value = 200;
      await tester.pumpMotionFrames(5);
      expect(shown(), inExclusiveRange(120, 190), reason: 'after its own way');
      await tester.settleMotion();
      expect(shown(), 200);
    });

    testWidgets('closed at once with the full screen it was shown over goes '
        'along with its source', (tester) async {
      screenWindow(const Size(402, 874)).apply(tester);
      late BuildContext home;
      late BuildContext button;
      await tester.pumpWidget(
        GlassTestApp(
          home: Builder(
            builder: (context) {
              home = context;
              return const SizedBox.expand();
            },
          ),
        ),
      );
      showGlassFullScreen<void>(
        context: home,
        builder: (context) => Align(
          alignment: const Alignment(0, -0.9),
          child: Builder(
            builder: (context) {
              button = context;
              return const SizedBox(key: _source, width: 120, height: 48);
            },
          ),
        ),
      ).ignore();
      await tester.settleMotion();
      _popover(button);
      await tester.settleMotion();
      Navigator.of(home).popUntil((route) => route.isFirst);
      await tester.pump();
      while (find.text('In').evaluate().isNotEmpty) {
        expect(
          tester.getRect(find.byType(GlassPopoverBackground)).top,
          greaterThan(tester.getRect(find.byKey(_source)).center.dy),
        );
        await tester.pump(glassPumpStep);
      }
    });

    testWidgets('throws where its anchor is not laid out', (tester) async {
      screenWindow(const Size(1024, 768)).apply(tester);
      await tester.pumpWidget(
        _app(
          onPresent: (context) => unawaited(
            showGlassPopover<void>(
              context: context,
              anchor: GlassAnchor.source(MotionSource()),
              builder: (context) => const SizedBox(),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(_source));
      expect(tester.takeException(), isFlutterError);
    });

    testWidgets('where the window is compact in height presents a sheet by '
        'default, and the popover when told to', (tester) async {
      // A phone regular across in landscape, as the Pro Max is.
      screenWindow(const Size(956, 440)).apply(tester);
      var adaptation = const GlassPopoverAdaptation();
      await tester.pumpWidget(
        _app(
          onPresent: (context) => unawaited(
            showGlassPopover<void>(
              context: context,
              anchor: GlassAnchor.context(context),
              adaptation: adaptation,
              builder: (context) =>
                  const SizedBox(width: 200, height: 100, child: Text('In')),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(_source));
      await tester.settleMotion();
      expect(GlassSheet.maybeOf(tester.element(find.text('In'))), isNotNull);
      Navigator.of(tester.element(find.text('In'))).pop();
      await tester.settleMotion();
      adaptation = const GlassPopoverAdaptation(
        compactHeight: GlassPopoverAdaptsTo.popover,
      );
      await tester.tap(find.byKey(_source));
      await tester.settleMotion();
      expect(GlassSheet.maybeOf(tester.element(find.text('In'))), isNull);
    });
  });

  group('GlassPopoverAdaptation', () {
    const regular = GlassSizeClass.regular;
    const compact = GlassSizeClass.compact;
    GlassPopoverAdaptsTo adapts(
      GlassPopoverAdaptation adaptation, {
      required GlassSizeClass across,
      required GlassSizeClass upright,
    }) => adaptation.adaptsTo(
      GlassEnvironment(
        horizontalSizeClass: across,
        verticalSizeClass: upright,
      ),
    );
    const popover = GlassPopoverAdaptsTo.popover;
    const sheet = GlassPopoverAdaptsTo.sheet;

    test('a window regular both ways keeps the popover', () {
      for (final adaptation in const [
        GlassPopoverAdaptation(),
        GlassPopoverAdaptation(compactHeight: popover),
      ]) {
        expect(adapts(adaptation, across: regular, upright: regular), popover);
      }
    });

    test('a compact axis presents what it asks for: by default a '
        'sheet', () {
      const byDefault = GlassPopoverAdaptation();
      expect(adapts(byDefault, across: compact, upright: regular), sheet);
      expect(adapts(byDefault, across: regular, upright: compact), sheet);
      expect(
        adapts(
          const GlassPopoverAdaptation(compactHeight: popover),
          across: regular,
          upright: compact,
        ),
        popover,
      );
      for (final (across, upright) in const [
        (compact, regular),
        (regular, compact),
        (compact, compact),
      ]) {
        expect(
          adapts(
            GlassPopoverAdaptation.none,
            across: across,
            upright: upright,
          ),
          popover,
        );
      }
    });

    test(
      'where both axes are compact it is a sheet if either asks for one',
      () {
        for (final (width, height, expected) in const [
          (sheet, popover, sheet),
          (popover, sheet, sheet),
          (sheet, sheet, sheet),
          (popover, popover, popover),
        ]) {
          expect(
            adapts(
              GlassPopoverAdaptation(
                compactWidth: width,
                compactHeight: height,
              ),
              across: compact,
              upright: compact,
            ),
            expected,
          );
        }
      },
    );

    test('is equal to an adaptation of the same choices', () {
      // Built as the test runs: two const ones are one object.
      GlassPopoverAdaptation adaptation(
        GlassPopoverAdaptsTo height,
      ) => GlassPopoverAdaptation(compactHeight: height);
      expect(adaptation(popover), adaptation(popover));
      expect(adaptation(popover).hashCode, adaptation(popover).hashCode);
      expect(const GlassPopoverAdaptation(), isNot(adaptation(popover)));
    });
  });

  test('a popover shape is equal to one of the same content, arrow and '
      'corners', () {
    PopoverShape shape({double arrow = 120}) => PopoverShape(
      content: const Rect.fromLTWH(0, 13, 240, 120),
      arrowDirection: GlassPopoverArrowDirection.up,
      arrowCenter: arrow,
      cornerRadius: 34,
    );
    expect(shape(), shape());
    expect(shape().hashCode, shape().hashCode);
    expect(shape(), isNot(shape(arrow: 121)));
  });
}
