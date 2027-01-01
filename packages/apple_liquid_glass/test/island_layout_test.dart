// Glass islands and layout: an island that layout moves slides on the
// change's springs, and one whose MotionLayout keeps it built as it leaves
// draws its own leave, its content live.

import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/widgets.dart' show MotionResolveHost;
import 'package:apple_liquid_glass/src/surfaces/island.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'motion_laws/support/onset.dart' show pumpedSeconds, springProgress;
import 'scenarios/scenario_support.dart';
import 'support/islands.dart';

Widget _app(Widget child) => scenarioApp(child, prefersCrossFade: false);

/// Islands in a row as [IslandRow] lays them out, in a container with a spacing
/// of 12.
Widget _islands(List<String> ids) => GlassContainer(
  spacing: 12,
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final id in ids) ...[
        if (id != ids.first) const SizedBox(width: 8),
        GlassIsland(
          key: ValueKey(id),
          id: id,
          child: SizedBox(width: id.length * IslandRow.letterWidth, height: 44),
        ),
      ],
    ],
  ),
);

IslandRowState _row(WidgetTester tester) =>
    tester.state<IslandRowState>(find.byType(IslandRow));

GlassFrame _frameOf(WidgetTester tester, String id) =>
    tester.probeGlassContainer().island(find.byKey(ValueKey(id)))!.frame;

Rect _boxOf(WidgetTester tester, String id) =>
    tester.getRect(find.byKey(ValueKey(id)));

/// Where island [id]'s body is drawn now, globally.
Rect _drawnOf(WidgetTester tester, String id) =>
    tester.probeGlassContainer().island(find.byKey(ValueKey(id)))!.rect;

Offset _contentCenter(WidgetTester tester) =>
    tester.getRect(find.byKey(const ValueKey('content-cdef'))).center;

// The bodies the container draws itself now: unions and islands leaving.
List<GlassFrame> _bodies(WidgetTester tester) => [
  for (final body in tester.probeGlassContainer().shownByContainer) body.frame,
];

/// Takes a new [height] in two rounds of one frame: half of the way as it is
/// laid out, and the rest as the frame resolves.
class const _InTwoRounds({
  required final double height,
  required final bool twice,
}) extends LeafRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderInTwoRounds(height, twice: twice);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderInTwoRounds renderObject,
  ) => renderObject.height = height;
}

class _RenderInTwoRounds(var double _height, {required final bool twice})
    extends RenderBox
    with MotionResolveHost {
  late double _shown = _height;

  double get height => _height;
  set height(double value) {
    if (value == _height) return;
    _shown = twice ? (_height + value) / 2 : value;
    _height = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    size = constraints.constrain(Size(0, _shown));
    scheduleResolve();
  }

  @override
  void resolve() {
    if (_shown == _height) return;
    _shown = _height;
    markNeedsLayout();
  }
}

void main() {
  testWidgets('an island that layout moves as one comes in before it slides '
      "from where it stood on the change's spring, inside withSpring and "
      'withGlassContainerAnimation, with no swell; inside withoutAnimation it '
      'jumps; in a MotionLayout the island draws the slide its item takes', (
    tester,
  ) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    for (final (slides, change, spring)
        in <(bool, void Function(VoidCallback), Spring?)>[
          for (final slides in [false, true]) ...[
            (
              slides,
              (change) => withSpring(Spring.smooth, change),
              Spring.smooth,
            ),
            (
              slides,
              withGlassContainerAnimation,
              GlassContainerVariant.standard.moveSpring,
            ),
            (slides, withoutAnimation, null),
          ],
        ]) {
      MotionClock.debugReset();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        IslandRow(ids: const ['ab', 'cdef'], count: count, slides: slides),
      );
      await tester.pump();
      final before = _boxOf(tester, 'cdef');
      final content = tester.getRect(
        find.byKey(const ValueKey('content-cdef')),
      );
      change(() => _row(tester).change(['gh', 'ab', 'cdef']));
      await tester.pump();
      final after = _boxOf(tester, 'cdef');
      expect(
        after.left,
        moreOrLessEquals(before.left + 2 * IslandRow.letterWidth + 8),
      );
      if (spring == null) {
        expect(_drawnOf(tester, 'cdef'), after);
        await tester.pump(glassPumpStep);
        expect(_frameOf(tester, 'cdef').rect, isNull);
        continue;
      }
      expect(_drawnOf(tester, 'cdef'), before, reason: '$slides, $spring');
      for (var i = 1; i <= 12; i++) {
        await tester.pump(glassPumpStep);
        final p = springProgress(spring, pumpedSeconds(i));
        final drawn = _drawnOf(tester, 'cdef');
        expect(
          drawn.left,
          moreOrLessEquals(
            before.left + (after.left - before.left) * p,
            epsilon: 0.5,
          ),
          reason: '$slides, $spring, frame $i',
        );
        expect(
          _contentCenter(tester) - drawn.center,
          within(distance: 1e-6, from: Offset.zero),
          reason: 'the content rides the body',
        );
        final frame = _frameOf(tester, 'cdef');
        expect(frame.scaleX, 1);
        expect(frame.scaleY, 1);
      }
      await tester.pumpAndSettle();
      expect(_frameOf(tester, 'cdef').rect, isNull);
      expect(
        tester.getRect(find.byKey(const ValueKey('content-cdef'))),
        content.shift(after.topLeft - before.topLeft),
      );
    }
  });

  testWidgets('an island that only moves comes to its place as on iOS and '
      'does not pass it; a bar capsule passes it', (tester) async {
    const late = 1 / 60;
    for (final (way, seconds, left) in const [
      (30.0, 0.07, 26.0),
      (20.0, 0.2, 6.0),
      (130.0, 0.3, 17.0),
      (130.0, 0.4, 6.0),
    ]) {
      for (final animated in [true, false]) {
        for (final variant in const [
          GlassContainerVariant.standard,
          GlassContainerVariant.toolbar,
        ]) {
          final lead = ValueNotifier<double>(0);
          addTearDown(lead.dispose);
          MotionClock.debugReset();
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            _app(
              Align(
                alignment: Alignment.topLeft,
                child: GlassContainer(
                  variant: variant,
                  spacing: 40,
                  child: ValueListenableBuilder(
                    valueListenable: lead,
                    builder: (context, lead, _) => Row(
                      children: [
                        SizedBox(width: lead),
                        const GlassIsland(
                          key: ValueKey('moves'),
                          id: 'moves',
                          child: SizedBox(width: 90, height: 60),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          if (animated) {
            withGlassContainerAnimation(
              () => lead.value = way,
              change: GlassContainerChange(variant: variant),
            );
          } else {
            lead.value = way;
          }
          await tester.pump();
          await tester.pump(
            Duration(microseconds: ((seconds - late) * 1e6).round()),
          );
          final reason = '$way in $seconds, $variant, $animated';
          if (variant == GlassContainerVariant.standard) {
            expect(
              _drawnOf(tester, 'moves').left,
              closeTo(way - left, 1),
              reason: reason,
            );
          }
          var farthest = 0.0;
          for (var i = 0; i < 60; i++) {
            await tester.pump(glassPumpStep);
            farthest = math.max(farthest, _drawnOf(tester, 'moves').left);
          }
          expect(
            farthest - way,
            variant == GlassContainerVariant.standard
                ? lessThan(1e-3)
                : greaterThan(way * 0.01),
            reason: reason,
          );
        }
      }
    }
  });

  testWidgets("a bare setState slides a moved island on its container's own "
      'spring, the variant its container runs', (tester) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    const toolbar = GlassContainerVariant.toolbar;
    await tester.pumpWidget(
      IslandRow(ids: const ['ab', 'cdef'], count: count, variant: toolbar),
    );
    await tester.pump();
    final before = _boxOf(tester, 'cdef');
    _row(tester).change(['gh', 'ab', 'cdef']);
    await tester.pump();
    final after = _boxOf(tester, 'cdef');
    await tester.pumpMotionFrames(6);
    final p = springProgress(toolbar.spring, pumpedSeconds(6));
    expect(
      _drawnOf(tester, 'cdef').left,
      moreOrLessEquals(
        before.left + (after.left - before.left) * p,
        epsilon: 0.5,
      ),
    );
  });

  testWidgets('a scroll inside the container carries its islands, and a '
      'layout that moves an island every frame with no transaction carries '
      'it along: neither slides', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final left = ValueNotifier<double>(0);
    addTearDown(left.dispose);
    await tester.pumpWidget(
      _app(
        GlassContainer(
          spacing: 12,
          child: SizedBox(
            width: 300,
            height: 200,
            child: Column(
              children: [
                SizedBox(
                  height: 44,
                  child: ListView(
                    controller: scroll,
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final id in ['a', 'b', 'c', 'd', 'e', 'f'])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GlassIsland(
                            key: ValueKey(id),
                            id: id,
                            child: const SizedBox(width: 80, height: 44),
                          ),
                        ),
                    ],
                  ),
                ),
                ValueListenableBuilder(
                  valueListenable: left,
                  builder: (context, left, _) => Padding(
                    padding: EdgeInsets.only(left: left),
                    child: const Align(
                      alignment: Alignment.topLeft,
                      child: GlassIsland(
                        key: ValueKey('moving'),
                        id: 'moving',
                        child: SizedBox(width: 60, height: 44),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    for (var i = 1; i <= 10; i++) {
      scroll.jumpTo(i * 12.0);
      left.value = i * 6.0;
      await tester.pump(glassPumpStep);
      expect(_frameOf(tester, 'b').rect, isNull, reason: 'frame $i');
      final moving = _drawnOf(tester, 'moving');
      expect(
        (moving.left - _boxOf(tester, 'moving').left).abs(),
        lessThanOrEqualTo(6),
        reason: 'frame $i',
      );
    }
  });

  testWidgets('a scroll inside the container takes the glass of a union that '
      "still grows with it at once, as it takes an island's", (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final height = ValueNotifier<double>(44);
    addTearDown(height.dispose);
    await tester.pumpWidget(
      _app(
        GlassContainer(
          child: ListView(
            controller: scroll,
            children: [
              ValueListenableBuilder(
                valueListenable: height,
                builder: (context, height, _) => Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (id, union) in [('alone', null), ('one', 'u')])
                      GlassIsland(
                        id: id,
                        union: union,
                        child: SizedBox(width: 100, height: height),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    height.value = 200;
    for (var i = 0; i < 20; i++) {
      await tester.pump(glassPumpStep);
      final [one, other] = [
        for (final body in tester.probeGlassContainer().bodies)
          if (body.isShown) body.rect,
      ];
      expect(
        [one.top, other.top],
        everyElement(moreOrLessEquals(-scroll.offset)),
        reason: 'frame $i',
      );
      expect(one.bottom, moreOrLessEquals(other.bottom), reason: 'frame $i');
      scroll.jumpTo(scroll.offset + 7);
    }
  });

  for (final (first, change) in <(String, void Function(VoidCallback))>[
    ('a bare one', (change) => change()),
    ('one inside withSpring', (change) => withSpring(Spring.smooth, change)),
    ("one of the container's", withGlassContainerAnimation),
  ]) {
    testWidgets('bare changes of layout in the frames after $first, however '
        'many in a row, jump no glass: of an island they resize, of one they '
        'move and of a union', (tester) async {
      final height = ValueNotifier<double>(44);
      addTearDown(height.dispose);
      await tester.pumpWidget(
        _app(
          GlassContainer(
            child: ValueListenableBuilder(
              valueListenable: height,
              builder: (context, height, _) => Column(
                children: [
                  for (final (id, union) in [('alone', null), ('one', 'u')])
                    GlassIsland(
                      id: id,
                      union: union,
                      child: SizedBox(width: 200, height: height),
                    ),
                  const GlassIsland(
                    id: 'below',
                    child: SizedBox(width: 200, height: 44),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final probe = GlassContinuityProbe(tester);
      for (final more in [1, 2, 5]) {
        height.value = 44;
        await tester.pumpAndSettle();
        await probe.pump(4, cut: true);
        change(() => height.value = 100);
        for (var i = 0; i < more; i++) {
          await probe.pump(1);
          height.value += 28;
        }
        await probe.pump(90);
        expect(probe.takeJumps(), isEmpty, reason: '$more more');
        expect(
          [
            for (final body in tester.probeGlassContainer().bodies)
              if (body.isShown) body.rect.bottom,
          ]..sort(),
          [
            for (final bottom in [
              height.value,
              2 * height.value,
              2 * height.value + 44,
            ])
              moreOrLessEquals(bottom),
          ],
        );
      }
    });
  }

  for (final step in const [
    Duration(microseconds: 16667),
    Duration(microseconds: 8333),
  ]) {
    testWidgets('the glass of an island that one bare change resizes, two or '
        'five in frames ${step.inMicroseconds} us apart, grows into its box '
        "with no step back, no later than its container's spring takes from "
        'the last change, and after two no faster than by one slide all the '
        'way', (tester) async {
      final spring = GlassContainerVariant.standard.moveSpring!;
      const arrived = 0.998;
      final frame = step.inMicroseconds / Duration.microsecondsPerSecond;
      var arrives = 0;
      var fastest = 0.0;
      for (var at = 0.0; at < arrived; arrives++) {
        final next = springProgress(spring, (arrives + 1) * frame);
        fastest = math.max(fastest, next - at);
        at = next;
      }
      for (final changes in [1, 2, 5]) {
        final height = ValueNotifier<double>(44);
        addTearDown(height.dispose);
        MotionClock.debugReset();
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _app(
            GlassContainer(
              child: ValueListenableBuilder(
                valueListenable: height,
                builder: (context, height, _) => Align(
                  alignment: Alignment.topCenter,
                  child: GlassIsland(
                    key: const ValueKey('grows'),
                    id: 'grows',
                    child: SizedBox(width: 200, height: height),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        var drawn = 44.0;
        for (var i = 0; i < changes + arrives; i++) {
          if (i < changes) height.value += i == 0 ? 120 : 44;
          await tester.pump(step);
          final now = _drawnOf(tester, 'grows').height;
          expect(
            now,
            greaterThanOrEqualTo(drawn),
            reason: '$changes changes, frame $i',
          );
          if (changes <= 2) {
            expect(
              now - drawn,
              lessThan(fastest * (120 + 44 * (changes - 1)) + 1e-6),
              reason: 'as fast as one slide all the way, frame $i',
            );
          }
          drawn = now;
        }
        expect(
          drawn,
          closeTo(height.value, (height.value - 44) * (1 - arrived)),
          reason: '$changes changes',
        );
      }
    });
  }

  testWidgets('a step layout takes in two rounds of one frame moves an island '
      'as one step does', (tester) async {
    Future<List<double>> walk({required bool twice}) async {
      final height = ValueNotifier<double>(0);
      addTearDown(height.dispose);
      MotionClock.debugReset();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          GlassContainer(
            child: ValueListenableBuilder(
              valueListenable: height,
              builder: (context, height, _) => Column(
                children: [
                  _InTwoRounds(height: height, twice: twice),
                  const GlassIsland(
                    key: ValueKey('moved'),
                    id: 'moved',
                    child: SizedBox.square(dimension: 44),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final tops = <double>[];
      for (var i = 0; i < 8; i++) {
        height.value += 30;
        await tester.pump(glassPumpStep);
        expect(_boxOf(tester, 'moved').top, height.value);
        tops.add(_drawnOf(tester, 'moved').top);
      }
      return tops;
    }

    final once = await walk(twice: false);
    final twice = await walk(twice: true);
    for (final (i, top) in once.indexed) {
      expect(twice[i], moreOrLessEquals(top, epsilon: 0.01), reason: '$i');
    }
  });

  for (final (glass, union) in [('an island', null), ('a union', 'u')]) {
    testWidgets('the glass of $glass picks up the speed of a layout that '
        'animates by itself within a few frames, and comes into its box while '
        'that goes on', (tester) async {
      final height = ValueNotifier<double>(0);
      addTearDown(height.dispose);
      await tester.pumpWidget(
        _app(
          GlassContainer(
            child: ValueListenableBuilder(
              valueListenable: height,
              builder: (context, height, _) => Column(
                children: [
                  SizedBox(height: height / 2),
                  GlassIsland(
                    key: const ValueKey('moving'),
                    id: 'moving',
                    union: union,
                    child: SizedBox(width: 44, height: 44 + height / 2),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      for (final (step, behind) in [(3.0, 3.0), (6.0, 6.0), (12.0, 18.0)]) {
        height.value = 0;
        await tester.pumpAndSettle();
        for (var i = 1; i <= 40; i++) {
          height.value = i * step;
          await tester.pump(glassPumpStep);
          final body = tester.probeGlassContainer().bodies.singleWhere(
            (body) => body.isShown,
          );
          expect(
            (_boxOf(tester, 'moving').bottom - body.rect.bottom).abs(),
            lessThanOrEqualTo(i > 30 ? 0.5 : behind),
            reason: '$step a frame, frame $i',
          );
        }
      }
    });
  }

  testWidgets('a bare change after a rest slides the glass from where it '
      'stands, however long the rest and whatever moved the island before '
      'it', (tester) async {
    final height = ValueNotifier<double>(44);
    addTearDown(height.dispose);
    for (final (rest, spring) in [
      (
        const Duration(milliseconds: 200),
        GlassContainerVariant.standard.spring,
      ),
      (const Duration(seconds: 20), GlassContainerVariant.standard.spring),
      (const Duration(seconds: 20), Spring.immediate),
    ]) {
      await tester.pumpWidget(const SizedBox());
      height.value = 44;
      await tester.pumpWidget(
        _app(
          GlassContainer(
            variant: GlassContainerVariant(spring: spring),
            child: ValueListenableBuilder(
              valueListenable: height,
              builder: (context, height, _) => Align(
                alignment: Alignment.topCenter,
                child: GlassIsland(
                  key: const ValueKey('grows'),
                  id: 'grows',
                  child: SizedBox(width: 200, height: height),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      withoutAnimation(() => height.value = 164);
      await tester.pump(glassPumpStep);
      expect(_drawnOf(tester, 'grows'), _boxOf(tester, 'grows'));
      expect(tester.binding.hasScheduledFrame, isFalse);
      height.value = 300;
      await tester.pump(rest);
      expect(
        _drawnOf(tester, 'grows').height,
        moreOrLessEquals(spring.isImmediate ? 300 : 164),
        reason: '$rest, $spring',
      );
      await tester.pumpAndSettle();
      expect(_drawnOf(tester, 'grows'), _boxOf(tester, 'grows'));
    }
  });

  testWidgets('a layout move its controller carries moves islands in flight, '
      'and their union, on their courses: none slides again', (tester) async {
    final controller = GlassContainerController();
    final left = ValueNotifier<double>(0);
    addTearDown(left.dispose);
    await tester.pumpWidget(
      _app(
        GlassContainer(
          spacing: 12,
          controller: controller,
          child: SizedBox(
            width: 400,
            height: 44,
            child: ValueListenableBuilder(
              valueListenable: left,
              builder: (context, left, _) => Padding(
                padding: EdgeInsets.only(left: left),
                child: const Row(
                  children: [
                    GlassIsland(
                      key: ValueKey('a'),
                      id: 'a',
                      union: 'u',
                      child: SizedBox(width: 60, height: 44),
                    ),
                    SizedBox(width: 8),
                    GlassIsland(
                      key: ValueKey('b'),
                      id: 'b',
                      union: 'u',
                      child: SizedBox(width: 60, height: 44),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    controller.animate();
    left.value = 100;
    await tester.pumpMotionFrames(3);
    final union = _bodies(tester).single.rect!;
    expect(union.left, inExclusiveRange(0, 100));
    for (var i = 1; i <= 4; i++) {
      final before = _bodies(tester).single.rect!;
      controller.carry(const Offset(10, 0));
      left.value = 100 + i * 10.0;
      await tester.pump();
      final carried = _bodies(tester).single.rect!;
      expect(carried.left, moreOrLessEquals(before.left + 10));
      expect(carried.width, moreOrLessEquals(before.width));
      await tester.pump(glassPumpStep);
    }
    await tester.pumpMotionFrames(120);
    expect(_bodies(tester).single.rect!.left, moreOrLessEquals(140));
  });

  testWidgets('an island removed from a MotionLayout inside withSpring leaves '
      'by the law on its own body, shrinking into its neighbour with its '
      'content live: no image is taken, the container draws no body of its '
      'own, and the island goes once its leave ends', (tester) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    await tester.pumpWidget(
      IslandRow(ids: const ['ab', 'cdef'], count: count, slides: true),
    );
    await tester.pump();
    final neighbour = _boxOf(tester, 'ab');
    final box = _boxOf(tester, 'cdef');
    final snapshots = debugGlassIslandSnapshots;
    withSpring(Spring.smooth, () => _row(tester).change(['ab']));
    await tester.pump();
    await tester.pumpMotionFrames(6);
    expect(_bodies(tester), isEmpty);
    final drawn = _drawnOf(tester, 'cdef');
    expect(drawn.width, lessThan(box.width - 4));
    expect(drawn.center.dx, lessThan(box.center.dx - 4));
    expect(_frameOf(tester, 'cdef').opacity, 1);
    expect(
      contentOpacityOf(tester, find.byKey(const ValueKey('content-cdef'))),
      inExclusiveRange(0, 1),
    );
    expect(
      _contentCenter(tester) - drawn.center,
      within(distance: 1e-6, from: Offset.zero),
    );
    count.value = 1;
    await tester.pump(glassPumpStep);
    expect(find.text('cdef 1'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cdef')), findsNothing);
    expect(debugGlassIslandSnapshots, snapshots);
    expect(neighbour, _boxOf(tester, 'ab'));
  });

  testWidgets('an island removed from a MotionLayout shrinks its live '
      "content into its neighbour with its presence: about its body's "
      'center toward a fifth of its size, blurring toward 10', (
    tester,
  ) async {
    await tester.pumpWidget(
      const IslandRow(ids: ['ab', 'cdef'], slides: true),
    );
    await tester.pump();
    final box = _boxOf(tester, 'cdef');
    final content = find.byKey(const ValueKey('content-cdef'));
    withSpring(Spring.smooth, () => _row(tester).change(['ab']));
    await tester.pump();
    var shrinking = 0;
    for (var i = 0; i < 60 && content.evaluate().isNotEmpty; i++) {
      final drawn = tester.getRect(content);
      final presence = (drawn.width / box.width - 0.2) / 0.8;
      if (presence > 0 && presence < 1) {
        shrinking++;
        expect(_frameOf(tester, 'cdef').opacity, 1, reason: 'frame $i');
        expect(
          contentOpacityOf(tester, content),
          moreOrLessEquals(presence, epsilon: 1 / 255),
          reason: 'frame $i',
        );
        expect(
          drawn.center - _drawnOf(tester, 'cdef').center,
          within(distance: 1e-6, from: Offset.zero),
          reason: 'frame $i',
        );
        expect(
          contentBlurOf(tester, content),
          moreOrLessEquals(
            GlassFrame.visibleBlur(10 * (1 - presence)),
            epsilon: 1e-3,
          ),
          reason: 'frame $i',
        );
      }
      await tester.pump(glassPumpStep);
    }
    expect(shrinking, greaterThan(3));
  });

  testWidgets('an island with no presence owner keeps its leave in its '
      'container, from an image of its content', (tester) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    await tester.pumpWidget(IslandRow(ids: const ['ab', 'cdef'], count: count));
    await tester.pump();
    final snapshots = debugGlassIslandSnapshots;
    withSpring(Spring.smooth, () => _row(tester).change(['ab']));
    await tester.pump();
    await tester.pumpMotionFrames(2);
    expect(find.byKey(const ValueKey('cdef')), findsNothing);
    expect(_bodies(tester), hasLength(1));
    expect(debugGlassIslandSnapshots, snapshots + 1);
  });

  testWidgets('inside withGlassContainerAnimation an island leaving its '
      'MotionLayout makes its neighbour swell, as any island shrinking into '
      'one does', (tester) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    await tester.pumpWidget(
      IslandRow(ids: const ['ab', 'cdef'], count: count, slides: true),
    );
    await tester.pump();
    withGlassContainerAnimation(() => _row(tester).change(['ab']));
    await tester.pump();
    var swell = 1.0;
    for (var i = 0; i < 40; i++) {
      await tester.pump(glassPumpStep);
      final scale = _frameOf(tester, 'ab').scaleX;
      if (scale > swell) swell = scale;
    }
    expect(swell, greaterThan(1.05));
  });

  testWidgets('an island leaves on its own spring to the end, where it stood, '
      "however fast its MotionLayout's own leave of it ends: the layout "
      'keeps it built until the island ends its leave', (tester) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    await tester.pumpWidget(
      IslandRow(ids: const ['ab', 'cdef'], count: count, slides: true),
    );
    await tester.pump();
    final box = _boxOf(tester, 'cdef');
    withSpring(
      const Spring.response(0.15),
      () => withGlassContainerAnimation(() => _row(tester).change(['ab'])),
    );
    await tester.pump();
    var last = 1.0;
    var frames = 0;
    while (find.byKey(const ValueKey('cdef')).evaluate().isNotEmpty) {
      expect(_boxOf(tester, 'cdef'), box, reason: 'frame $frames');
      last = _frameOf(tester, 'cdef').opacity;
      await tester.pump(glassPumpStep);
      frames++;
      expect(frames, lessThan(300));
    }
    expect(pumpedSeconds(frames), greaterThan(0.8));
    expect(last, lessThan(0.02));
  });

  testWidgets('inside withGlassContainerAnimation an island its MotionLayout '
      'takes back while it shrinks into its neighbour grows again, and the '
      "neighbour is pushed toward it once more, also once the layout's own "
      'leave of it has ended (islands passport, interruption: the partner '
      'pulses and pushes again)', (tester) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    for (final layout in <Spring?>[null, const Spring.response(0.15)]) {
      MotionClock.debugReset();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        IslandRow(ids: const ['ab', 'cdef'], count: count, slides: true),
      );
      await tester.pump();
      final neighbour = _boxOf(tester, 'ab');
      void change(List<String> next) {
        void run() =>
            withGlassContainerAnimation(() => _row(tester).change(next));
        if (layout == null) {
          run();
        } else {
          withSpring(layout, run);
        }
      }

      change(['ab']);
      await tester.pump();
      await tester.pumpMotionFrames(layout == null ? 6 : 30);
      expect(find.byKey(const ValueKey('cdef')), findsOneWidget);
      expect(
        contentOpacityOf(tester, find.byKey(const ValueKey('content-cdef'))),
        lessThan(0.9),
      );
      change(['ab', 'cdef']);
      await tester.pump();
      var pushed = 0.0;
      for (var i = 0; i < 20; i++) {
        await tester.pump(glassPumpStep);
        final frame = _frameOf(tester, 'ab');
        final drawn = _drawnOf(tester, 'ab');
        final left = drawn.center.dx - drawn.width * frame.scaleX / 2;
        if (left - neighbour.left > pushed) pushed = left - neighbour.left;
      }
      expect(pushed, greaterThan(2), reason: '$layout');
      await tester.pumpAndSettle();
      expect(_frameOf(tester, 'cdef').opacity, 1);
    }
  });

  testWidgets('a keyboard inset that lifts the container frame by frame '
      'carries its islands: none slides, and one that comes in as it rises, '
      'inside withSpring, grows out of its neighbour where the inset has it '
      'now', (tester) async {
    final inset = ValueNotifier<double>(0);
    addTearDown(inset.dispose);
    final ids = ValueNotifier(['cdef']);
    addTearDown(ids.dispose);
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 400,
          height: 600,
          child: ValueListenableBuilder(
            valueListenable: inset,
            builder: (context, inset, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(viewInsets: EdgeInsets.only(bottom: inset)),
              child: child!,
            ),
            child: Builder(
              builder: (context) => Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: ValueListenableBuilder(
                    valueListenable: ids,
                    builder: (context, ids, _) => _islands(ids),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    for (var i = 1; i <= 12; i++) {
      inset.value = i * 20.0;
      if (i == 4) {
        withSpring(Spring.smooth, () => ids.value = ['cdef', 'ab']);
      }
      await tester.pump(glassPumpStep);
      expect(_frameOf(tester, 'cdef').rect, isNull, reason: 'frame $i');
      if (i != 4) continue;
      final partner = _boxOf(tester, 'cdef');
      final box = _boxOf(tester, 'ab');
      final drawn = _frameOf(tester, 'ab').rect!.shift(box.topLeft);
      expect(drawn.center.dx, moreOrLessEquals(partner.right - box.width / 2));
      expect(drawn.center.dy, moreOrLessEquals(partner.center.dy));
    }
  });

  testWidgets('a parent that moves the container carries its islands, in '
      'a bare change and inside withSpring: they draw as they do where it '
      'stays, and one that comes in with the move grows out of its neighbour '
      'where it stands now', (tester) async {
    final top = ValueNotifier<double>(0);
    addTearDown(top.dispose);
    final ids = ValueNotifier(['cdef']);
    addTearDown(ids.dispose);
    // Each frame, both islands' bodies in their neighbour's box.
    Future<List<(Rect?, Rect)>> run(
      void Function(VoidCallback) change, {
      required double move,
    }) async {
      MotionClock.debugReset();
      top.value = 0;
      ids.value = ['cdef'];
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          ValueListenableBuilder(
            valueListenable: top,
            builder: (context, top, child) => Padding(
              padding: EdgeInsets.only(top: top, left: top / 2),
              child: child,
            ),
            child: ValueListenableBuilder(
              valueListenable: ids,
              builder: (context, ids, _) => _islands(ids),
            ),
          ),
        ),
      );
      await tester.pump();
      change(() {
        top.value = move;
        ids.value = ['cdef', 'ab'];
      });
      final frames = <(Rect?, Rect)>[];
      for (var i = 0; i < 16; i++) {
        await tester.pump(i == 0 ? Duration.zero : glassPumpStep);
        final partner = _boxOf(tester, 'cdef');
        final box = _boxOf(tester, 'ab');
        final drawn = _frameOf(tester, 'ab').rect ?? Offset.zero & box.size;
        frames.add((
          _frameOf(tester, 'cdef').rect,
          drawn.shift(box.topLeft - partner.topLeft),
        ));
      }
      await tester.pumpAndSettle();
      return frames;
    }

    for (final change in <void Function(VoidCallback)>[
      (change) => change(),
      (change) => withSpring(Spring.smooth, change),
    ]) {
      final stays = await run(change, move: 0);
      final moves = await run(change, move: 80);
      final (_, start) = moves.first;
      expect(start.center.dx, moreOrLessEquals(80 - 40 / 2));
      expect(start.center.dy, moreOrLessEquals(22));
      for (var i = 0; i < stays.length; i++) {
        final (partner, island) = moves[i];
        final (stayingPartner, stayingIsland) = stays[i];
        expect(
          partner,
          stayingPartner == null
              ? isNull
              : rectMoreOrLessEquals(stayingPartner, epsilon: 1e-6),
          reason: 'frame $i',
        );
        expect(
          island,
          rectMoreOrLessEquals(stayingIsland, epsilon: 1e-6),
          reason: 'frame $i',
        );
      }
    }
  });

  testWidgets('a container that grows around its islands, right-aligned as '
      "a bar's trailing side: a capsule an item joins at its start grows "
      'leftward from where its body stood, and an island the growth leaves '
      'in place does not slide', (tester) async {
    final ids = ValueNotifier(['b', 'c']);
    addTearDown(ids.dispose);
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 400,
          height: 100,
          child: Align(
            alignment: Alignment.topRight,
            child: ValueListenableBuilder(
              valueListenable: ids,
              builder: (context, ids, _) => GlassContainer(
                spacing: 12,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final id in ids)
                      GlassIsland(
                        key: ValueKey(id),
                        id: id,
                        union: id == 'z' ? null : 'capsule',
                        child: const SizedBox(width: 44, height: 44),
                      ),
                    const SizedBox(width: 12),
                    const GlassIsland(
                      key: ValueKey('z'),
                      id: 'z',
                      child: SizedBox(width: 44, height: 44),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    // The capsule's body as it draws now, swell included, globally.
    Rect body() {
      final frame = _bodies(tester).single;
      final rect = frame.rect!.shift(
        tester.getRect(find.byType(GlassContainer)).topLeft,
      );
      return Rect.fromCenter(
        center: rect.center,
        width: rect.width * frame.scaleX,
        height: rect.height * frame.scaleY,
      );
    }

    final stood = body();
    final z = _boxOf(tester, 'z');
    ids.value = ['a', 'b', 'c'];
    await tester.pump();
    expect(body(), stood);
    expect(_boxOf(tester, 'z'), z);
    for (var i = 0; i < 20; i++) {
      await tester.pump(glassPumpStep);
      expect(_frameOf(tester, 'z').rect, isNull, reason: 'frame $i');
      final now = body();
      expect(
        now.right,
        moreOrLessEquals(stood.right, epsilon: 1e-6),
        reason: 'frame $i',
      );
      expect(now.left, lessThan(stood.left), reason: 'frame $i');
    }
    await tester.pumpAndSettle();
    expect(body(), _boxOf(tester, 'a').expandToInclude(_boxOf(tester, 'c')));
  });

  testWidgets('an island whose MotionLayout takes it back while it leaves '
      'turns back from where it is drawn, with no jump', (tester) async {
    final count = ValueNotifier(0);
    addTearDown(count.dispose);
    await tester.pumpWidget(
      IslandRow(ids: const ['ab', 'cdef'], count: count, slides: true),
    );
    await tester.pump();
    final box = _boxOf(tester, 'cdef');
    withSpring(Spring.smooth, () => _row(tester).change(['ab']));
    await tester.pump();
    await tester.pumpMotionFrames(6);
    final leaving = _drawnOf(tester, 'cdef');
    final shown = _frameOf(tester, 'cdef').opacity;
    withSpring(Spring.smooth, () => _row(tester).change(['ab', 'cdef']));
    await tester.pump();
    final back = _drawnOf(tester, 'cdef');
    expect(back.center.dx, moreOrLessEquals(leaving.center.dx, epsilon: 1));
    expect(back.width, moreOrLessEquals(leaving.width, epsilon: 1));
    expect(
      _frameOf(tester, 'cdef').opacity,
      moreOrLessEquals(shown, epsilon: 0.05),
    );
    await tester.pumpAndSettle();
    expect(_drawnOf(tester, 'cdef'), box);
    expect(_frameOf(tester, 'cdef').opacity, 1);
  });

  // An island and a box beside it as one child of a MotionLayout, with an
  // island that stays next to them.
  Widget kept(GlassRenderer renderer, ValueNotifier<bool> shown, Widget box) =>
      GlassTestApp(
        renderer: renderer,
        home: Center(
          child: GlassContainer(
            key: const ValueKey('container'),
            spacing: 16,
            child: ValueListenableBuilder(
              valueListenable: shown,
              builder: (_, shown, _) => MotionLayout(
                layoutBuilder: (_, children) =>
                    Row(mainAxisSize: MainAxisSize.min, children: children),
                children: [
                  if (shown)
                    Row(
                      key: const ValueKey('item'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const GlassIsland(
                          key: ValueKey('a'),
                          id: 'a',
                          child: SizedBox(
                            key: ValueKey('content-a'),
                            width: 60,
                            height: 48,
                          ),
                        ),
                        box,
                      ],
                    ),
                  const GlassIsland(
                    key: ValueKey('stays'),
                    id: 'stays',
                    child: SizedBox(width: 60, height: 48),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  double shownOf(WidgetTester tester) => contentOpacityOf(
    tester,
    find.byKey(const ValueKey('content-a')),
  );

  // How much of the island's content shows in the frame that has it back
  // [frames] after it went, and once it rests.
  Future<List<double>> back(
    WidgetTester tester,
    ValueNotifier<bool> shown, {
    required int frames,
  }) async {
    withGlassContainerAnimation(() => shown.value = false);
    await tester.pumpMotionFrames(frames);
    withGlassContainerAnimation(() => shown.value = true);
    await tester.pump(glassPumpStep);
    final first = shownOf(tester);
    await tester.settleMotion();
    return [first, shownOf(tester)];
  }

  for (final renderer in <GlassRenderer>[
    const LiquidGlassRenderer(),
    const FakeGlassRenderer(),
    const FlatGlassRenderer(),
  ]) {
    testWidgets('an island of $renderer that comes back as its leave ends '
        'comes in, in whichever frame that is', (tester) async {
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      await tester.pumpWidget(kept(renderer, shown, const SizedBox()));
      await tester.settleMotion();
      for (var frames = 40; frames < 56; frames++) {
        final [first, rested] = await back(tester, shown, frames: frames);
        expect(first, lessThan(0.1), reason: 'back after $frames frames');
        expect(rested, 1, reason: 'back after $frames frames');
      }
    });

    testWidgets('an island of $renderer whose leave is over comes in when its '
        'MotionLayout, which kept it for another in the same child, takes it '
        'back', (tester) async {
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      await tester.pumpWidget(
        kept(
          renderer,
          shown,
          Builder(
            builder: (context) {
              MotionLayout.holdLeaveOf(context);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.settleMotion();
      for (final frames in [20, 60, 90]) {
        final island = tester.element(find.byKey(const ValueKey('a')));
        final [first, rested] = await back(tester, shown, frames: frames);
        expect(tester.element(find.byKey(const ValueKey('a'))), same(island));
        expect(first, lessThan(0.1), reason: 'back after $frames frames');
        expect(rested, 1, reason: 'back after $frames frames');
      }
    });
  }
}
