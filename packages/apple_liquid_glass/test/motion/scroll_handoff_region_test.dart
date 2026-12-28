import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

/// What a pull told its drag: `start`, `by` a translation, `end` at a
/// velocity, `cancel`.
typedef _Told = List<(String, Offset)>;

ScrollHandoff _handoff(_Told told, {bool Function()? isAway}) =>
    ScrollHandoff.drag(
      DragInteraction(
        onStart: (drag) => told.add(('start', drag.translation)),
        onUpdate: (drag) => told.add(('by', drag.translation)),
        onEnd: (drag) => told.add(('end', drag.velocity)),
        onCancel: (_) => told.add(('cancel', Offset.zero)),
      ),
      isAway: isAway,
    );

/// A list of 40 rows of 50 points.
Widget _list({
  ScrollController? controller,
  bool reverse = false,
  Axis axis = Axis.vertical,
  int rows = 40,
  ScrollPhysics physics = const ClampingScrollPhysics(),
}) => ListView.builder(
  controller: controller,
  reverse: reverse,
  scrollDirection: axis,
  physics: physics,
  itemExtent: 50,
  itemCount: rows,
  itemBuilder: (context, i) => const SizedBox.expand(),
);

/// [child] in a window of 800 by 600.
Widget _window(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    Directionality(
      textDirection: direction,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(800, 600)),
        child: child,
      ),
    );

ScrollController _controller() {
  final controller = ScrollController();
  addTearDown(controller.dispose);
  return controller;
}

/// One finger, a step a frame, its events stamped as they come.
final class _Finger(final WidgetTester _tester, final TestGesture _gesture) {
  Duration _at = Duration.zero;

  static Future<_Finger> lands(
    WidgetTester tester, [
    Offset at = const Offset(400, 300),
  ]) async => _Finger(tester, await tester.startGesture(at));

  Future<void> move(List<Offset> steps) async {
    for (final step in steps) {
      await _gesture.moveBy(step, timeStamp: _at += _frame);
      await _tester.pump(_frame);
    }
  }

  Future<void> down(double dy, {int steps = 1}) =>
      move(List.filled(steps, Offset(0, dy / steps)));

  Future<void> up({Duration after = _frame}) async {
    if (after > _frame) await _tester.pump(after);
    await _gesture.up(timeStamp: _at += after);
    await _tester.pump();
  }

  Future<void> cancel() async {
    await _gesture.cancel(timeStamp: _at += _frame);
    await _tester.pump();
  }
}

List<String> _kinds(_Told told) => [
  for (final (what, _) in told)
    if (what != 'by') what,
];

void main() {
  for (final (name, from, steps, reverse, away) in const [
    (
      'down from the start and back past it',
      0.0,
      [20.0, 30.0, 10.0, -15.0, -25.0, -30.0, -40.0],
      false,
      false,
    ),
    (
      'down through the start, back and down again',
      50.0,
      [20.0, 30.0, 25.0, 15.0, -60.0, -30.0, 40.0, 40.0],
      false,
      false,
    ),
    ('up first', 0.0, [-20.0, -30.0, 60.0, 40.0, -10.0], false, false),
    (
      'down a list that grows from the bottom',
      30.0,
      [-20.0, -30.0, -25.0, -15.0, 30.0, 40.0],
      true,
      false,
    ),
    (
      'while the container is away',
      300.0,
      [-20.0, -30.0, 10.0, 60.0],
      false,
      true,
    ),
  ]) {
    testWidgets('a finger $name moves the container and the content step by '
        'step as under a controller that hands on', (tester) async {
      Future<(_Told, List<double>)> heard({required bool region}) async {
        final told = <(String, Offset)>[];
        final handoff = _handoff(told, isAway: () => away);
        final scroll = region
            ? ScrollController()
            : ScrollHandoffController(handoff);
        addTearDown(scroll.dispose);
        final list = _list(controller: scroll, reverse: reverse);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _window(
            region ? ScrollHandoffRegion(handoff: handoff, child: list) : list,
          ),
        );
        scroll.jumpTo(from);
        await tester.pump();
        final finger = await _Finger.lands(tester);
        final offsets = <double>[];
        for (final step in steps) {
          await finger.down(step);
          offsets.add(scroll.offset);
        }
        final before = [...told];
        await finger.up();
        await tester.pump(const Duration(seconds: 2));
        return (before, offsets);
      }

      final (told, offsets) = await heard(region: true);
      expect(told, isNotEmpty);
      final (hands, stands) = await heard(region: false);
      expect(told, hands);
      expect(offsets, stands);
    });
  }

  testWidgets("a release has the finger's own velocity along every axis", (
    tester,
  ) async {
    for (final (axis, reverse, direction, way) in const [
      (Axis.vertical, false, TextDirection.ltr, Offset(0, 1)),
      (Axis.vertical, true, TextDirection.ltr, Offset(0, -1)),
      (Axis.horizontal, false, TextDirection.ltr, Offset(1, 0)),
      (Axis.horizontal, false, TextDirection.rtl, Offset(-1, 0)),
    ]) {
      final told = <(String, Offset)>[];
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _window(
          direction: direction,
          ScrollHandoffRegion(
            handoff: _handoff(told),
            axis: axis,
            child: _list(axis: axis, reverse: reverse),
          ),
        ),
      );
      final finger = await _Finger.lands(tester);
      await finger.move([for (var i = 0; i < 8; i++) way * 16]);
      expect(told.last, ('by', way * (16 * 8)));
      await finger.up();
      final (what, velocity) = told.last;
      expect(what, 'end');
      expect(velocity.dx, moreOrLessEquals(way.dx * 1000, epsilon: 1));
      expect(velocity.dy, moreOrLessEquals(way.dy * 1000, epsilon: 1));
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('a finger that rested, and one that is cancelled, lets go of the '
      'container at no speed', (tester) async {
    for (final cancelled in [false, true]) {
      final told = <(String, Offset)>[];
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _window(ScrollHandoffRegion(handoff: _handoff(told), child: _list())),
      );
      final finger = await _Finger.lands(tester);
      await finger.down(80, steps: 8);
      await (cancelled
          ? finger.cancel()
          : finger.up(after: const Duration(milliseconds: 300)));
      expect(told.last, ('end', Offset.zero));
      expect(_kinds(told), ['start', 'end']);
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('content the finger got back glides on at its release', (
    tester,
  ) async {
    final told = <(String, Offset)>[];
    final scroll = _controller();
    await tester.pumpWidget(
      _window(
        ScrollHandoffRegion(
          handoff: _handoff(told),
          child: _list(controller: scroll),
        ),
      ),
    );
    final finger = await _Finger.lands(tester);
    await finger.down(40, steps: 4);
    await finger.down(-140, steps: 14);
    expect(told.last, ('end', Offset.zero));
    expect(scroll.offset, 100);
    final ended = told.length;
    await finger.up();
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(150));
    expect(told, hasLength(ended));

    // The next finger is the content's again, and pulls at the start.
    final next = await _Finger.lands(tester);
    final before = scroll.offset;
    await next.down(50, steps: 5);
    expect(scroll.offset, before - 50);
    expect(told, hasLength(ended));
    await next.up(after: const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  });

  testWidgets('the container goes with the finger from its first point under '
      'physics that sit out the start of a drag', (tester) async {
    final told = <(String, Offset)>[];
    final scroll = _controller();
    await tester.pumpWidget(
      _window(
        ScrollHandoffRegion(
          handoff: _handoff(told),
          child: _list(
            controller: scroll,
            rows: 2,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
          ),
        ),
      ),
    );
    final finger = await _Finger.lands(tester);
    await finger.down(60, steps: 6);
    expect(told.last, ('by', const Offset(0, 60)));
    expect(scroll.offset, 0);
    await finger.up();
    await tester.pumpAndSettle();
    expect(_kinds(told), ['start', 'end']);
  });

  testWidgets('a list the app scrolls or takes away under the finger cancels '
      'the pull', (tester) async {
    for (final goes in [true, false]) {
      final told = <(String, Offset)>[];
      final scroll = _controller();
      await tester.pumpWidget(const SizedBox());
      Widget page(Widget child) => _window(
        ScrollHandoffRegion(handoff: _handoff(told), child: child),
      );
      await tester.pumpWidget(page(_list(controller: scroll)));
      final finger = await _Finger.lands(tester);
      await finger.move(const [Offset(0, 20), Offset(0, 30)]);
      expect(told.last, ('by', const Offset(0, 50)));
      if (goes) {
        await tester.pumpWidget(page(const SizedBox.expand()));
      } else {
        scroll.jumpTo(100);
      }
      await tester.pump();
      expect(told.last, ('cancel', Offset.zero));
      final ended = told.length;
      await finger.down(30);
      if (!goes) expect(scroll.offset, 100);
      await finger.up();
      await tester.pump(const Duration(seconds: 1));
      expect(told, hasLength(ended));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a region that goes under the finger with its list cancels the '
      'pull', (tester) async {
    final told = <(String, Offset)>[];
    await tester.pumpWidget(
      _window(ScrollHandoffRegion(handoff: _handoff(told), child: _list())),
    );
    final finger = await _Finger.lands(tester);
    await finger.down(50);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(_kinds(told), ['start', 'cancel']);
    await finger.up();
    expect(_kinds(told), ['start', 'cancel']);
  });

  testWidgets('a pull goes on under the finger in a list given another '
      'controller and other physics, and in a region given another handoff', (
    tester,
  ) async {
    final told = <(String, Offset)>[];
    final other = <(String, Offset)>[];
    Widget page(_Told told, ScrollController scroll, ScrollPhysics physics) =>
        _window(
          ScrollHandoffRegion(
            handoff: _handoff(told),
            child: _list(controller: scroll, physics: physics),
          ),
        );
    await tester.pumpWidget(
      page(told, _controller(), const ClampingScrollPhysics()),
    );
    final finger = await _Finger.lands(tester);
    await finger.down(50);
    final scroll = _controller();
    await tester.pumpWidget(page(other, scroll, const BouncingScrollPhysics()));
    await finger.down(20);
    expect(told.last, ('by', const Offset(0, 70)));
    await finger.down(-10);
    expect(told.last, ('by', const Offset(0, 60)));
    expect(scroll.offset, 0);
    await finger.up();
    await tester.pumpAndSettle();
    expect(_kinds(told), ['start', 'end']);
    expect(other, isEmpty);

    final next = await _Finger.lands(tester);
    await next.down(50);
    await next.up();
    await tester.pumpAndSettle();
    expect(_kinds(other), ['start', 'end']);
    expect(_kinds(told), ['start', 'end']);
  });

  testWidgets('a nested scroll view pulls once both its parts are at their '
      'start', (tester) async {
    final told = <(String, Offset)>[];
    final outer = _controller();
    late ScrollController inner;
    await tester.pumpWidget(
      _window(
        ScrollHandoffRegion(
          handoff: _handoff(told),
          child: NestedScrollView(
            controller: outer,
            physics: const ClampingScrollPhysics(),
            headerSliverBuilder: (_, _) => const [
              SliverToBoxAdapter(child: SizedBox(height: 50)),
            ],
            body: Builder(
              builder: (context) {
                inner = PrimaryScrollController.of(context);
                return _list(controller: inner);
              },
            ),
          ),
        ),
      ),
    );
    var finger = await _Finger.lands(tester);
    await finger.down(-80, steps: 8);
    await finger.up(after: const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect((outer.offset, inner.offset), (50, 30));
    expect(told, isEmpty);

    finger = await _Finger.lands(tester);
    await finger.down(80, steps: 8);
    expect((outer.offset, inner.offset), (0, 0));
    expect(told, isEmpty);
    await finger.down(40, steps: 4);
    expect((outer.offset, inner.offset), (0, 0));
    expect(told.last, ('by', const Offset(0, 40)));
    await finger.down(-60, steps: 6);
    expect(told.last, ('end', Offset.zero));
    expect((outer.offset, inner.offset), (20, 0));
    await finger.up(after: const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  });

  for (final region in [true, false]) {
    for (final (name, reverse, axis, direction, tellsAway) in const [
      ('', false, Axis.vertical, TextDirection.ltr, false),
      (
        ' whose container says when it is away',
        false,
        Axis.vertical,
        TextDirection.ltr,
        true,
      ),
      (
        ' that grows from the bottom',
        true,
        Axis.vertical,
        TextDirection.ltr,
        false,
      ),
      (' to the right', false, Axis.horizontal, TextDirection.ltr, false),
      (' to the left', false, Axis.horizontal, TextDirection.rtl, false),
    ]) {
      testWidgets(
        'every move of a finger goes to the container and to a list$name, and '
        'none of it is lost or told twice ${region ? 'in a region' : 'under a '
                  'controller'}',
        (tester) async {
          final told = <(String, Offset)>[];
          Offset toStart(double by) => switch ((axis, direction)) {
            (Axis.vertical, _) => Offset(0, reverse ? -by : by),
            (_, TextDirection.ltr) => Offset(by, 0),
            (_, TextDirection.rtl) => Offset(-by, 0),
          };
          double pulled() {
            final (what, by) = told.lastOrNull ?? ('end', Offset.zero);
            final along = toStart(1);
            return what == 'end' ? 0 : by.dx * along.dx + by.dy * along.dy;
          }

          final handoff = _handoff(
            told,
            isAway: tellsAway ? () => pulled() > 0 : null,
          );
          final scroll = region
              ? ScrollController()
              : ScrollHandoffController(handoff);
          addTearDown(scroll.dispose);
          final list = _list(
            controller: scroll,
            reverse: reverse,
            axis: axis,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
          );
          await tester.pumpWidget(
            _window(
              region
                  ? ScrollHandoffRegion(
                      handoff: handoff,
                      axis: axis,
                      child: list,
                    )
                  : list,
              direction: direction,
            ),
          );
          scroll.jumpTo(100);
          await tester.pump();

          final finger = await _Finger.lands(tester);
          await finger.move([toStart(20)]);
          var at = pulled() - scroll.offset;
          for (final step in const [
            // Through the start by a part of a move, and back by another.
            37.0, 37.0, 37.0, 37.0, -31.0, -31.0, -31.0, 45.0, 45.0,
            // By a move that ends at the start.
            -38.0, -40.0, 40.0, 10.0,
            // Back and forth over it.
            -70.0, 90.0, -110.0,
          ]) {
            await finger.move([toStart(step)]);
            final now = pulled() - scroll.offset;
            expect(now - at, moreOrLessEquals(step), reason: 'moved by $step');
            expect(scroll.offset, greaterThanOrEqualTo(0));
            expect(pulled() == 0 || scroll.offset == 0, isTrue);
            at = now;
          }
          await finger.up();
        },
      );
    }
  }

  testWidgets('a wheel, a list across the axis and a list in a region that '
      'hands on nothing keep their drags', (tester) async {
    for (final (what, child, by) in [
      (
        'wheel',
        ListWheelScrollView(
          itemExtent: 50,
          children: List.filled(20, const SizedBox.expand()),
        ),
        const Offset(0, 20),
      ),
      ('across', _list(axis: Axis.horizontal), const Offset(20, 0)),
      (
        'none',
        ScrollHandoffRegion(handoff: ScrollHandoff.none, child: _list()),
        const Offset(0, 20),
      ),
    ]) {
      final told = <(String, Offset)>[];
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _window(ScrollHandoffRegion(handoff: _handoff(told), child: child)),
      );
      final finger = await _Finger.lands(tester);
      await finger.move([by, by, by]);
      await finger.up();
      await tester.pumpAndSettle();
      expect(told, isEmpty, reason: what);
    }
  });

  testWidgets('the region nearest to a list has its drags, and a controller '
      'that hands on goes before both', (tester) async {
    final around = <(String, Offset)>[];
    final near = <(String, Offset)>[];
    final own = <(String, Offset)>[];
    final hands = ScrollHandoffController(_handoff(own));
    addTearDown(hands.dispose);
    for (final (controller, heard) in [
      (_controller(), near),
      (hands, own),
    ]) {
      await tester.pumpWidget(
        _window(
          ScrollHandoffRegion(
            handoff: _handoff(around),
            child: ScrollHandoffRegion(
              handoff: _handoff(near),
              // One across the list has none of its drags.
              child: ScrollHandoffRegion(
                handoff: ScrollHandoff.none,
                axis: Axis.horizontal,
                child: _list(controller: controller),
              ),
            ),
          ),
        ),
      );
      final finger = await _Finger.lands(tester);
      await finger.down(50);
      await finger.up();
      await tester.pumpAndSettle();
      expect(_kinds(heard), ['start', 'end']);
      heard.clear();
      expect([...around, ...near, ...own], isEmpty);
    }
  });

  testWidgets('one finger pulls, whatever another one on the list does', (
    tester,
  ) async {
    final told = <(String, Offset)>[];
    final scroll = _controller();
    await tester.pumpWidget(
      _window(
        ScrollHandoffRegion(
          handoff: _handoff(told),
          child: _list(controller: scroll),
        ),
      ),
    );
    final first = await _Finger.lands(tester);
    await first.down(40);
    final second = await _Finger.lands(tester, const Offset(200, 200));
    await second.down(-30);
    expect(told.last, ('by', const Offset(0, 40)));
    expect(scroll.offset, 0);
    await first.down(10);
    expect(told.last, ('by', const Offset(0, 50)));
    await first.up();
    expect(_kinds(told), ['start', 'end']);
    await second.up();
    await tester.pumpAndSettle();
    expect(_kinds(told), ['start', 'end']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('two fingers on a trackpad pull as one on the screen does', (
    tester,
  ) async {
    final told = <(String, Offset)>[];
    final scroll = _controller();
    await tester.pumpWidget(
      _window(
        ScrollHandoffRegion(
          handoff: _handoff(told),
          child: _list(controller: scroll),
        ),
      ),
    );
    final pan = await tester.createGesture(kind: PointerDeviceKind.trackpad);
    await pan.panZoomStart(const Offset(400, 300));
    for (var i = 1; i <= 5; i++) {
      await pan.panZoomUpdate(
        const Offset(400, 300),
        pan: Offset(0, i * 10),
        timeStamp: _frame * i,
      );
      await tester.pump(_frame);
    }
    expect(told.last, ('by', const Offset(0, 50)));
    expect(scroll.offset, 0);
    await pan.panZoomEnd(timeStamp: _frame * 6);
    await tester.pumpAndSettle();
    expect(_kinds(told), ['start', 'end']);
  });

  testWidgets('a list drawn at a scale pulls by its own points', (
    tester,
  ) async {
    final told = <(String, Offset)>[];
    await tester.pumpWidget(
      _window(
        ScrollHandoffRegion(
          handoff: _handoff(told),
          child: Transform.scale(scale: 0.5, child: _list()),
        ),
      ),
    );
    final finger = await _Finger.lands(tester);
    await finger.down(30);
    expect(told.last, ('by', const Offset(0, 60)));
    await finger.up();
    await tester.pumpAndSettle();
  });
}
