import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/frames.dart';

Widget _list(
  MotionScroll scroll, {
  ScrollController? controller,
  int count = 50,
  ScrollPhysics? physics,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: NotificationListener<Notification>(
    onNotification: scroll.handle,
    child: ListView(
      controller: controller,
      physics: physics,
      children: [
        for (var i = 0; i < count; i++) SizedBox(height: 50, child: Text('$i')),
      ],
    ),
  ),
);

// Settles on the hundred below where a finger lets go, from the speed it
// lets go at: a release toward the end springs on, turns and comes back.
class const _SnapBack({super.parent}) extends ScrollPhysics {
  @override
  _SnapBack applyTo(ScrollPhysics? ancestor) =>
      _SnapBack(parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final target = (position.pixels / 100).floorToDouble() * 100;
    if (position.pixels == target && velocity == 0) return null;
    return ScrollSpringSimulation(
      SpringDescription.withDampingRatio(mass: 1, stiffness: 200),
      position.pixels,
      target,
      velocity,
      tolerance: toleranceFor(position),
    );
  }
}

// The phases a render listener over [scroll] hears, as the bars hear them:
// once a frame, each change once.
List<MotionScrollPhase> _hear(MotionScroll scroll, {List<double?>? targets}) {
  final heard = <MotionScrollPhase>[];
  final phase = scroll.select((s) => (s.phase, s.glideTarget));
  void listener() {
    final (value, target) = phase.value;
    if (heard.isEmpty || heard.last != value) {
      heard.add(value);
      targets?.add(target);
    }
  }

  phase.addRenderListener(listener);
  addTearDown(() => phase.removeRenderListener(listener));
  return heard;
}

// Reads the layout of [scroll]'s scroll view in the frame of it.
class const _Reads({
  required final MotionScroll scroll,
  required final void Function({required bool behind}) read,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderReads(scroll, read);
}

class _RenderReads(
  final MotionScroll _scroll,
  final void Function({required bool behind}) _read,
) extends RenderProxyBox with MotionResolveHost {
  @override
  bool get resolvesEveryFrame => true;

  @override
  void resolve() {
    final behind = _scroll.isBehindLayout;
    _scroll.catchUpWithLayout();
    _read(behind: behind);
  }
}

void main() {
  testWidgets('knows in the frame a list grows, shrinks or gets another room '
      'what that left past its ends', (tester) async {
    final scroll = MotionScroll();
    final read = <(bool, double?)>[];
    Widget list(int count, {double height = 600}) => Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        height: height,
        child: _Reads(
          scroll: scroll,
          read: ({required behind}) =>
              read.add((behind, scroll.metrics?.maxScrollExtent)),
          child: _list(scroll, count: count),
        ),
      ),
    );
    await tester.pumpWidget(list(5));
    await tester.pump();
    read.clear();
    await tester.pumpWidget(list(50));
    await tester.pump();
    await tester.pumpWidget(list(50, height: 200));
    await tester.pumpWidget(list(5));
    expect(read, [(true, 1900), (false, 1900), (true, 2300), (true, 0)]);
  });

  // A frame's stamp and a touch's count from other moments: under a test the
  // one from 1970 and the other from zero, on an iPhone they are apart by the
  // time it slept.
  testWidgets('what a tap started goes on as a list is laid out in the frame '
      'after it', (tester) async {
    final scroll = MotionScroll();
    final shown = ValueNotifier(false);
    addTearDown(shown.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: InputRegion(
          interactions: [TapInteraction(onTap: (_, _) => shown.value = true)],
          child: ValueListenableBuilder(
            valueListenable: shown,
            builder: (context, shown, _) => shown
                ? MotionPosed(
                    pose: const MotionPose(offset: Offset(100, 0)),
                    from: MotionPose.identity,
                    child: _list(scroll),
                  )
                : const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.tapAt(const Offset(200, 200));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(scroll.metrics, isNotNull);
    expect(
      tester.getTopLeft(find.byType(ListView)).dx,
      inExclusiveRange(0, 50),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('a drag reads as dragging, its fling as decelerating, then '
      'idle, and a selection hears each frame', (tester) async {
    final scroll = MotionScroll();
    await tester.pumpWidget(_list(scroll));
    await tester.pump();
    expect(scroll.phase, MotionScrollPhase.idle);
    expect(scroll.metrics!.pixels, 0);
    final phase = scroll.select((s) => s.phase);
    final phases = <MotionScrollPhase>[];
    void heard() => phases.add(phase.value);
    phase.addListener(heard);
    addTearDown(() => phase.removeListener(heard));
    await tester.timedDrag(
      find.byType(ListView),
      const Offset(0, -300),
      const Duration(milliseconds: 100),
    );
    await tester.pumpAndSettle();
    expect(phases, [
      MotionScrollPhase.dragging,
      MotionScrollPhase.decelerating,
      MotionScrollPhase.idle,
    ]);
    expect(scroll.metrics!.pixels, greaterThan(200));
    expect(scroll.metrics!.hasContentDimensions, isTrue);
  });

  testWidgets('a glide knows where it comes to rest from its first step, '
      'and only while it glides', (tester) async {
    final scroll = MotionScroll();
    await tester.pumpWidget(_list(scroll, count: 200));
    await tester.pump();
    final targets = <double?>[];
    final phase = scroll.select((s) => s.phase);
    void heard() {
      if (phase.value == MotionScrollPhase.decelerating) {
        targets.add(scroll.glideTarget);
      }
    }

    phase.addListener(heard);
    addTearDown(() => phase.removeListener(heard));
    final target = scroll.select((s) => s.glideTarget);
    final seen = <double>[];
    void glides() {
      if (target.value case final value?) seen.add(value);
    }

    target.addListener(glides);
    addTearDown(() => target.removeListener(glides));
    await tester.timedDrag(
      find.byType(ListView),
      const Offset(0, -300),
      const Duration(milliseconds: 100),
    );
    for (var i = 0; i < 300; i++) {
      await tester.pump(frame);
    }
    expect(targets, hasLength(1));
    expect(seen.toSet(), hasLength(1), reason: 'set once per glide');
    final rest = scroll.metrics!.pixels;
    expect(rest, greaterThan(600));
    expect(seen.single, closeTo(rest, rest * 0.05));
    expect(scroll.glideTarget, isNull);
  });

  testWidgets('a render listener hears a scroll before the frame paints', (
    tester,
  ) async {
    final scroll = MotionScroll();
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_list(scroll, controller: controller));
    final pixels = scroll.select((s) => s.metrics?.pixels ?? 0);
    final heard = <double>[];
    void listener() => heard.add(pixels.value);
    pixels.addRenderListener(listener);
    addTearDown(() => pixels.removeRenderListener(listener));
    controller.jumpTo(120);
    await tester.pump();
    expect(heard, [120]);
  });

  testWidgets('a drag released without a fling goes idle', (tester) async {
    final scroll = MotionScroll();
    await tester.pumpWidget(_list(scroll));
    final gesture = await tester.startGesture(const Offset(400, 300));
    await gesture.moveBy(const Offset(0, -40));
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump();
    expect(scroll.phase, MotionScrollPhase.dragging);
    await tester.pump(const Duration(milliseconds: 500));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(scroll.phase, MotionScrollPhase.idle);
  });

  testWidgets('the app moving the content reads as programmatic', (
    tester,
  ) async {
    final scroll = MotionScroll();
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_list(scroll, controller: controller));
    controller
        .animateTo(
          300,
          duration: const Duration(milliseconds: 200),
          curve: Curves.linear,
        )
        .ignore();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(scroll.phase, MotionScrollPhase.programmatic);
    await tester.pumpAndSettle();
    expect(scroll.phase, MotionScrollPhase.idle);
    expect(scroll.metrics!.pixels, 300);
    expect(scroll.position, same(controller.position));
  });

  testWidgets('only depth 0 is heard unless the predicate says otherwise', (
    tester,
  ) async {
    final outer = MotionScroll();
    final inner = MotionScroll(
      predicate: (notification) => notification.depth == 1,
    );
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: NotificationListener<Notification>(
          onNotification: (n) => outer.handle(n) || inner.handle(n),
          child: SingleChildScrollView(
            child: SizedBox(
              height: 300,
              child: ListView(
                controller: controller,
                children: [
                  for (var i = 0; i < 50; i++) const SizedBox(height: 50),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final before = outer.metrics;
    controller.jumpTo(120);
    await tester.pump();
    expect(inner.metrics!.pixels, 120);
    expect(outer.metrics, same(before));
  });

  testWidgets('new content reports its extents without a scroll', (
    tester,
  ) async {
    final scroll = MotionScroll();
    Widget page(double height) => Directionality(
      textDirection: TextDirection.ltr,
      child: NotificationListener<Notification>(
        onNotification: scroll.handle,
        child: SingleChildScrollView(child: SizedBox(height: height)),
      ),
    );
    await tester.pumpWidget(page(1000));
    await tester.pump();
    expect(scroll.metrics!.maxScrollExtent, 400);
    await tester.pumpWidget(page(1400));
    await tester.pump();
    expect(scroll.metrics!.maxScrollExtent, 800);
    expect(scroll.phase, MotionScrollPhase.idle);
  });

  for (final physics in const [
    ClampingScrollPhysics(),
    BouncingScrollPhysics(),
  ]) {
    testWidgets('a finger that lets go toward the end the content touches '
        'glides it into that end (${physics.runtimeType})', (tester) async {
      final scroll = MotionScroll();
      final controller = ScrollController(initialScrollOffset: 120);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _list(scroll, controller: controller, physics: physics),
      );
      await tester.pump();
      final targets = <double?>[];
      final heard = _hear(scroll, targets: targets);
      await tester.timedDragFrom(
        const Offset(400, 300),
        const Offset(0, 300),
        const Duration(milliseconds: 60),
      );
      await pumpFrames(tester, 120);
      expect(heard, [
        MotionScrollPhase.dragging,
        MotionScrollPhase.decelerating,
        MotionScrollPhase.idle,
      ]);
      expect(controller.offset, 0);
      if (physics is ClampingScrollPhysics) expect(targets[1], 0);
    });
  }

  testWidgets('a glide that bounces off an end reads as one glide', (
    tester,
  ) async {
    final scroll = MotionScroll();
    final controller = ScrollController(initialScrollOffset: 300);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _list(
        scroll,
        controller: controller,
        physics: const BouncingScrollPhysics(),
      ),
    );
    await tester.pump();
    final heard = _hear(scroll);
    final lowest = <double>[];
    controller.addListener(() => lowest.add(controller.offset));
    await tester.timedDragFrom(
      const Offset(400, 300),
      const Offset(0, 200),
      const Duration(milliseconds: 50),
    );
    await pumpFrames(tester, 180);
    expect(lowest.reduce((a, b) => a < b ? a : b), lessThan(-10));
    expect(heard, [
      MotionScrollPhase.dragging,
      MotionScrollPhase.decelerating,
      MotionScrollPhase.idle,
    ]);
  });

  testWidgets("an app's jump in the middle of a glide reads as the app's "
      'scroll for a frame', (tester) async {
    final scroll = MotionScroll();
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_list(scroll, controller: controller, count: 200));
    await tester.pump();
    final heard = _hear(scroll);
    await tester.timedDrag(
      find.byType(ListView),
      const Offset(0, -300),
      const Duration(milliseconds: 100),
    );
    await pumpFrames(tester, 3);
    expect(scroll.phase, MotionScrollPhase.decelerating);
    controller.jumpTo(0);
    await tester.pumpAndSettle();
    expect(heard, [
      MotionScrollPhase.dragging,
      MotionScrollPhase.decelerating,
      MotionScrollPhase.programmatic,
      MotionScrollPhase.idle,
    ]);
    expect(controller.offset, 0);
  });

  for (final physics in const [
    ClampingScrollPhysics(),
    BouncingScrollPhysics(),
  ]) {
    testWidgets("an app's scroll back in the middle of a glide reads as the "
        "app's scroll (${physics.runtimeType})", (tester) async {
      final scroll = MotionScroll();
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _list(scroll, controller: controller, count: 200, physics: physics),
      );
      await tester.pump();
      final heard = _hear(scroll);
      await tester.timedDrag(
        find.byType(ListView),
        const Offset(0, -300),
        const Duration(milliseconds: 100),
      );
      await pumpFrames(tester, 3);
      expect(scroll.phase, MotionScrollPhase.decelerating);
      controller
          .animateTo(
            0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
          )
          .ignore();
      await pumpFrames(tester, 60);
      expect(heard, [
        MotionScrollPhase.dragging,
        MotionScrollPhase.decelerating,
        MotionScrollPhase.programmatic,
        MotionScrollPhase.idle,
      ]);
      expect(controller.offset, 0);
    });
  }

  testWidgets('a glide that springs back toward where it rests reads as one '
      'glide', (tester) async {
    final scroll = MotionScroll();
    final controller = ScrollController(initialScrollOffset: 120);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _list(scroll, controller: controller, physics: const _SnapBack()),
    );
    await tester.pump();
    final heard = _hear(scroll);
    var peak = 0.0;
    controller.addListener(() {
      if (controller.offset > peak) peak = controller.offset;
    });
    await tester.timedDragFrom(
      const Offset(400, 300),
      const Offset(0, -30),
      const Duration(milliseconds: 60),
    );
    final released = controller.offset;
    await pumpFrames(tester, 120);
    expect(peak, greaterThan(released + 2), reason: 'it springs on first');
    expect(controller.offset, 100);
    expect(heard, [
      MotionScrollPhase.dragging,
      MotionScrollPhase.decelerating,
      MotionScrollPhase.idle,
    ]);
  });

  for (final pull in [15, 8]) {
    testWidgets('a release past the start that springs through it and back '
        'reads as one glide ($pull moves past it)', (tester) async {
      final scroll = MotionScroll();
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _list(
          scroll,
          controller: controller,
          physics: const BouncingScrollPhysics(),
        ),
      );
      await tester.pump();
      final heard = _hear(scroll);
      final gesture = await tester.createGesture();
      var time = Duration.zero;
      await gesture.down(const Offset(400, 200), timeStamp: time);
      for (var i = 0; i < pull; i++) {
        time += frame;
        await gesture.moveBy(const Offset(0, 10), timeStamp: time);
        await tester.pump(frame);
      }
      for (var i = 0; i < 5; i++) {
        time += const Duration(milliseconds: 8);
        await gesture.moveBy(const Offset(0, -10), timeStamp: time);
      }
      expect(controller.offset, lessThan(0));
      var peak = 0.0;
      controller.addListener(() {
        if (controller.offset > peak) peak = controller.offset;
      });
      await gesture.up(timeStamp: time);
      await pumpFrames(tester, 120);
      expect(peak, greaterThan(1), reason: 'it springs into the content');
      expect(controller.offset, 0);
      expect(heard, [
        MotionScrollPhase.dragging,
        MotionScrollPhase.decelerating,
        MotionScrollPhase.idle,
      ]);
    });
  }

  testWidgets('a scroll view of one box counts as a list does, whichever way '
      'it scrolls', (tester) async {
    for (final direction in AxisDirection.values) {
      final axis = axisDirectionToAxis(direction);
      final reverse = axisDirectionIsReversed(direction);
      for (final list in [true, false]) {
        final controller = ScrollController();
        final content = SizedBox(
          key: const Key('content'),
          width: axis == Axis.horizontal ? 900 : 100,
          height: axis == Axis.vertical ? 1000 : 100,
        );
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: list
                ? ListView(
                    key: UniqueKey(),
                    controller: controller,
                    scrollDirection: axis,
                    reverse: reverse,
                    children: [content],
                  )
                : SingleChildScrollView(
                    key: UniqueKey(),
                    controller: controller,
                    scrollDirection: axis,
                    reverse: reverse,
                    child: content,
                  ),
          ),
        );
        final node = tester.renderObject(find.byKey(const Key('content')));
        final sign = reverse ? -1.0 : 1.0;
        for (final pixels in [0.0, 70.0, 40.0]) {
          controller.jumpTo(pixels);
          await tester.pump();
          expect(
            scrollOffsetOf(node),
            axis == Axis.vertical
                ? Offset(0, sign * pixels)
                : Offset(sign * pixels, 0),
            reason: '$direction, ${list ? 'a list' : 'a box'}',
          );
        }
        controller.dispose();
      }
    }
  });

  testWidgets('what shows a part of a box scrolls to that part alone, clear of '
      'the bars, whichever way the view scrolls', (tester) async {
    for (final direction in AxisDirection.values) {
      final axis = axisDirectionToAxis(direction);
      final reverse = axisDirectionIsReversed(direction);
      final controller = ScrollController();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ListView(
            key: UniqueKey(),
            controller: controller,
            scrollDirection: axis,
            reverse: reverse,
            children: const [
              SizedBox.square(key: Key('content'), dimension: 3000),
            ],
          ),
        ),
      );
      final box = tester.renderObject<RenderBox>(
        find.byKey(const Key('content')),
      );
      // From 1000 to 1040 along the scroll.
      final start = reverse ? 3000.0 - 1040 : 1000.0;
      final part = axis == Axis.vertical
          ? Rect.fromLTWH(0, start, 10, 40)
          : Rect.fromLTWH(start, 0, 40, 10);
      const covered = EdgeInsets.fromLTRB(10, 20, 30, 40);
      final (before, after) = switch (direction) {
        AxisDirection.down => (20.0, 40.0),
        AxisDirection.up => (40.0, 20.0),
        AxisDirection.right => (10.0, 30.0),
        AxisDirection.left => (30.0, 10.0),
      };
      double to(double from) => revealOffsetOf(
        controller.position,
        box,
        rect: part,
        covered: covered,
        from: from,
      );
      final extent = controller.position.viewportDimension;
      expect(to(0), 1040 - extent + after, reason: '$direction');
      expect(to(2000), 1000 - before, reason: '$direction');
      expect(to(900), 900, reason: '$direction');
      controller.dispose();
    }
  });

  testWidgets('what scrolls under a header that pins shows clear of the header '
      'and whole at the end of the view', (tester) async {
    for (final direction in AxisDirection.values) {
      final controller = ScrollController();
      final vertical = axisDirectionToAxis(direction) == Axis.vertical;
      Widget room(double length, {Key? key}) => SizedBox(
        key: key,
        width: vertical ? null : length,
        height: vertical ? length : null,
      );
      Widget section(List<Widget> slivers) =>
          SliverMainAxisGroup(slivers: slivers);
      Widget header(double length) => PinnedHeaderSliver(child: room(length));
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: CustomScrollView(
            key: UniqueKey(),
            controller: controller,
            scrollDirection: axisDirectionToAxis(direction),
            reverse: axisDirectionIsReversed(direction),
            slivers: [
              section([header(30), SliverToBoxAdapter(child: room(470))]),
              section([
                header(50),
                SliverToBoxAdapter(child: room(450)),
                section([
                  header(10),
                  SliverToBoxAdapter(
                    child: room(40, key: const Key('content')),
                  ),
                ]),
                SliverToBoxAdapter(child: room(2000)),
              ]),
            ],
          ),
        ),
      );
      final box = tester.renderObject<RenderBox>(
        find.byKey(const Key('content'), skipOffstage: false),
      );
      double to(double from) =>
          revealOffsetOf(controller.position, box, from: from);
      final extent = controller.position.viewportDimension;
      expect(to(0), 1050 - extent, reason: '$direction');
      expect(to(2000), 1010 - 60, reason: '$direction');
      expect(to(900), 900, reason: '$direction');
      controller.dispose();
    }
  });
}
