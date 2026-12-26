import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = Size(800, 600);

/// Up from below, over a page that shrinks to 0.9.
const _rise = ContentTransition.pose(
  insert: MotionPose(offsetFraction: Offset(0, 1)),
  remove: MotionPose(scale: 0.9),
);

/// In from the trailing side by a quarter, the page below out by a tenth.
const _aside = ContentTransition.pose(
  insert: MotionPose(offsetFraction: Offset(0.25, 0), opacity: 0.5),
  remove: MotionPose(offsetFraction: Offset(-0.1, 0)),
);

GlassPageStyle _style(
  ContentTransition? transition, {
  MotionAnimation? open,
  MotionAnimation? close,
}) => GlassPageStyle(
  motion: GlassPresentationMotionStyle(
    transition: transition,
    open: open,
    close: close,
  ),
);

/// A second of even way.
const _even = TimingCurve.linear(duration: 1);

final _navigator = GlobalKey<NavigatorState>();

class const _Kept(final String name) extends StatefulWidget {
  @override
  State<_Kept> createState() => _KeptState();
}

class _KeptState() extends State<_Kept> {
  @override
  Widget build(BuildContext context) => ColoredBox(
    key: ValueKey(widget.name),
    color: const Color(0xFFEEEEEE),
    child: const SizedBox.expand(),
  );
}

/// Reads where it stands as it lays out alone, as a text field whose text or
/// edit menu changes does.
class const _Standing(final int turn) extends LeafRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderStanding();

  @override
  void updateRenderObject(BuildContext context, _RenderStanding renderObject) =>
      renderObject.markNeedsLayout();
}

class _RenderStanding() extends RenderBox {
  Offset stands = Offset.zero;

  @override
  void performLayout() {
    size = constraints.biggest;
    stands = localToGlobal(Offset.zero);
  }
}

Future<void> _pump(
  WidgetTester tester, {
  GlassPageStyle? theme,
  TextDirection direction = TextDirection.ltr,
  bool reduceMotion = false,
}) => tester.pumpWidget(
  WidgetsApp(
    navigatorKey: _navigator,
    color: const Color(0xFF000000),
    pageRouteBuilder: <T>(settings, builder) =>
        GlassPageRoute<T>(builder: builder, settings: settings),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: Directionality(
        textDirection: direction,
        child: GlassTestScope(
          theme: GlassThemeData(styles: [?theme]),
          child: child!,
        ),
      ),
    ),
    home: const _Kept('home'),
  ),
);

void _push([GlassPageStyle? style]) => unawaited(
  _navigator.currentState!.push(
    GlassPageRoute<void>(style: style, builder: (_) => const _Kept('page')),
  ),
);

Rect _at(WidgetTester tester, String name) =>
    tester.getRect(find.byKey(ValueKey(name), skipOffstage: false));

double _opacity(WidgetTester tester, String name) => tester
    .widgetList<MotionTransition>(
      find.ancestor(
        of: find.byKey(ValueKey(name), skipOffstage: false),
        matching: find.byType(MotionTransition, skipOffstage: false),
      ),
    )
    .fold(1, (all, fade) => all * (fade.pose?.value.opacity ?? 1));

Matcher _rect(Rect rect) => rectMoreOrLessEquals(rect, epsilon: 10);

/// Pumps [seconds] of frames.
Future<void> _run(WidgetTester tester, double seconds) async {
  final step = glassPumpStep.inMicroseconds / Duration.microsecondsPerSecond;
  for (var i = 0; i < (seconds / step).round(); i++) {
    await tester.pump(glassPumpStep);
  }
}

void main() {
  testWidgets('a page comes in by a transition of its own, with the page '
      'below, and goes back the same way', (tester) async {
    await _pump(tester);
    _push(_style(_rise, open: _even, close: _even));
    await tester.pump();
    expect(_at(tester, 'page').top, greaterThan(580));
    await _run(tester, 0.5);
    expect(_at(tester, 'page'), _rect(const Offset(0, 300) & _size));
    expect(
      _at(tester, 'home'),
      _rect(
        Rect.fromCenter(
          center: _size.center(Offset.zero),
          width: 760,
          height: 570,
        ),
      ),
    );
    await _run(tester, 0.6);
    expect(_at(tester, 'page'), Offset.zero & _size);
    _navigator.currentState!.pop();
    await _run(tester, 0.75);
    expect(_at(tester, 'page'), _rect(const Offset(0, 450) & _size));
    await _run(tester, 0.4);
    expect(find.byKey(const ValueKey('page')), findsNothing);
    expect(_at(tester, 'home'), Offset.zero & _size);
  });

  testWidgets('the page below keeps its state as a page with a transition '
      'comes and goes', (tester) async {
    await _pump(tester);
    final state = tester.state(find.byType(_Kept));
    for (final style in [_style(_rise), null, _style(_aside)]) {
      _push(style);
      await tester.settleMotion();
      _navigator.currentState!.pop();
      await tester.settleMotion();
      expect(tester.state(find.byType(_Kept)), same(state));
    }
  });

  for (final (name, next) in [('the same', _aside), ('another', _rise)]) {
    testWidgets('a page that comes in by $name transition while one leaves '
        'takes the page below from where it is', (tester) async {
      await _pump(tester);
      _push(_style(_aside, open: _even, close: _even));
      await _run(tester, 1.1);
      expect(_at(tester, 'home').left, moreOrLessEquals(-80, epsilon: 1));
      _navigator.currentState!.pop();
      await _run(tester, 0.4);
      expect(_at(tester, 'home').left, moreOrLessEquals(-48, epsilon: 4));

      var at = _at(tester, 'home');
      _push(_style(next, open: _even, close: _even));
      for (var i = 0; i < 120; i++) {
        await tester.pump(glassPumpStep);
        final now = _at(tester, 'home');
        // Two frames' way at most: a push goes on from its call as its page has
        // drawn once.
        expect((now.topLeft - at.topLeft).distance, lessThan(6));
        expect((now.bottomRight - at.bottomRight).distance, lessThan(6));
        at = now;
      }
      _navigator.currentState!.pop();
      await _run(tester, 1.1);
      expect(_at(tester, 'home'), Offset.zero & _size);
    });
  }

  testWidgets('a page that comes in by a transition with a pivot of its own '
      'while one leaves takes the page below from where it is', (tester) async {
    await _pump(tester);
    const pivots = [Alignment.topLeft, Alignment.bottomRight];
    final [first, second] = [
      for (final alignment in pivots)
        _style(
          ContentTransition.pose(
            insert: const MotionPose(offsetFraction: Offset(0, 1)),
            remove: const MotionPose(scale: 0.5, rotation: 0.5),
            alignment: alignment,
          ),
          open: _even,
          close: _even,
        ),
    ];
    _push(first);
    await _run(tester, 1.1);
    Offset corner([Offset at = Offset.zero]) => tester
        .renderObject<RenderBox>(
          find.byKey(const ValueKey('home'), skipOffstage: false),
        )
        .localToGlobal(at);
    expect(corner(), offsetMoreOrLessEquals(Offset.zero, epsilon: 0.01));
    _navigator.currentState!.pop();
    await _run(tester, 0.4);

    var at = corner();
    _push(second);
    await tester.pump(glassPumpStep);
    for (var i = 0; i < 60; i++) {
      final now = corner();
      expect((now - at).distance, lessThan(30));
      at = now;
      await tester.pump(glassPumpStep);
    }
    await _run(tester, 0.6);
    // Turned about its last corner alone.
    final last = _size.bottomRight(Offset.zero);
    expect(corner(last), offsetMoreOrLessEquals(last, epsilon: 0.01));
  });

  testWidgets('a page popped while one above it still leaves takes the page '
      'below back alone', (tester) async {
    await _pump(tester);
    final slide = _style(null, open: _even, close: _even);
    final rise = _style(_rise, open: _even, close: _even);
    for (final style in [slide, rise, rise]) {
      _push(style);
      await tester.settleMotion();
    }
    for (var i = 0; i < 3; i++) {
      _navigator.currentState!.pop();
      if (i < 2) await _run(tester, 0.2);
    }
    // Aside under the page that slides, at its own size.
    var left = _at(tester, 'home').left;
    expect(left, moreOrLessEquals(-240, epsilon: 1));
    for (var i = 0; i < 65; i++) {
      await tester.pump(glassPumpStep);
      final home = _at(tester, 'home');
      expect(home.size, _size);
      expect(home.top, 0);
      expect(home.left, inInclusiveRange(left, left + 10));
      left = home.left;
    }
    expect(left, 0);
  });

  testWidgets('a pop to the first page takes it back by the page that shows', (
    tester,
  ) async {
    await _pump(tester);
    final rise = _style(_rise, open: _even, close: _even);
    for (final style in [null, null, rise]) {
      _push(style);
      await tester.settleMotion();
    }
    _navigator.currentState!.popUntil((route) => route.isFirst);
    await _run(tester, 0.5);
    expect(
      _at(tester, 'home'),
      _rect(
        Rect.fromCenter(
          center: _size.center(Offset.zero),
          width: 760,
          height: 570,
        ),
      ),
    );
    await _run(tester, 0.6);
    expect(_at(tester, 'home'), Offset.zero & _size);
  });

  for (final above in [true, false]) {
    testWidgets('what lays out on ${above ? 'a page' : 'the page below one'} '
        'with a transition finds where it stands', (tester) async {
      final turn = ValueNotifier(0);
      addTearDown(turn.dispose);
      final standing = Center(
        child: SizedBox.square(
          dimension: 100,
          child: ValueListenableBuilder(
            valueListenable: turn,
            builder: (_, turn, _) => _Standing(turn),
          ),
        ),
      );
      await _pump(tester);
      GlassPageRoute<void> page(Widget child, [GlassPageStyle? style]) =>
          GlassPageRoute(style: style, builder: (_) => child);
      unawaited(
        _navigator.currentState!.push(
          page(above ? const SizedBox() : standing),
        ),
      );
      await tester.settleMotion();
      unawaited(
        _navigator.currentState!.push(
          page(above ? standing : const SizedBox(), _style(_rise)),
        ),
      );
      await tester.pump();
      for (var i = 0; i < 12; i++) {
        turn.value++;
        await tester.pump(glassPumpStep);
        expect(tester.takeException(), isNull);
        final box = find.byType(_Standing, skipOffstage: false);
        expect(
          tester.renderObject<_RenderStanding>(box).stands,
          offsetMoreOrLessEquals(tester.getTopLeft(box)),
        );
      }
      await tester.settleMotion();
    });
  }

  testWidgets('a page taken off without a pop leaves the one below in place', (
    tester,
  ) async {
    await _pump(tester);
    final route = GlassPageRoute<void>(
      style: _style(_aside),
      builder: (_) => const _Kept('page'),
    );
    unawaited(_navigator.currentState!.push(route));
    await tester.settleMotion();
    expect(_at(tester, 'home').left, moreOrLessEquals(-80, epsilon: 1));
    _navigator.currentState!.removeRoute(route);
    await tester.settleMotion();
    expect(_at(tester, 'home'), Offset.zero & _size);
  });

  testWidgets('a pop asked on the way in turns the page around where it is', (
    tester,
  ) async {
    await _pump(tester);
    _push(_style(_rise, open: _even, close: _even));
    await _run(tester, 0.5);
    final before = _at(tester, 'page').top;
    _navigator.currentState!.pop();
    await tester.pump(glassPumpStep);
    expect(_at(tester, 'page').top, moreOrLessEquals(before, epsilon: 12));
    await tester.settleMotion();
    expect(find.byKey(const ValueKey('page')), findsNothing);
  });

  for (final direction in TextDirection.values) {
    final rtl = direction == TextDirection.rtl;
    final sign = rtl ? -1.0 : 1.0;
    testWidgets('a swipe takes a page back along its transition and lets it '
        'return, ${direction.name}', (tester) async {
      await _pump(tester, direction: direction);
      _push(_style(_aside));
      await tester.settleMotion();
      // The edge swipe takes 15 points to begin.
      final finger = await tester.startGesture(Offset(rtl ? 798 : 2, 300));
      Future<void> to(double travel) async {
        final step = sign * travel / 40;
        for (var i = 0; i < 40; i++) {
          await finger.moveBy(Offset(step, 0));
          await tester.pump(glassPumpStep);
        }
      }

      await to(400);
      // Half way out: an eighth of the width aside, and 0.75 clear.
      final page = _at(tester, 'page');
      expect(page.left, moreOrLessEquals(sign * 98, epsilon: 5));
      expect(_opacity(tester, 'page'), moreOrLessEquals(0.75, epsilon: 0.03));
      expect(
        _at(tester, 'home').left,
        moreOrLessEquals(-sign * 40, epsilon: 3),
      );
      await to(-300);
      await _run(tester, 0.2);
      await finger.up();
      await tester.settleMotion();
      expect(_at(tester, 'page'), Offset.zero & _size);

      await tester.flingFrom(
        Offset(rtl ? 798 : 2, 300),
        Offset(sign * 500, 0),
        1500,
      );
      await tester.settleMotion();
      expect(find.byKey(const ValueKey('page')), findsNothing);
      expect(_at(tester, 'home'), Offset.zero & _size);
    });
  }

  testWidgets("Android's back gesture takes the page back along its "
      'transition', (tester) async {
    await _pump(tester);
    _push(_style(_rise));
    await tester.settleMotion();
    Future<void> back(String method, [double progress = 0]) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.backGesture.name,
        const StandardMethodCodec().encodeMethodCall(
          MethodCall(method, <String, Object?>{
            'touchOffset': const <double>[5, 300],
            'progress': progress,
            'swipeEdge': 0,
          }),
        ),
        (_) {},
      );
      await tester.pump(glassPumpStep);
    }

    await back('startBackGesture');
    await back('updateBackGestureProgress', 0.5);
    expect(_at(tester, 'page').top, moreOrLessEquals(300, epsilon: 5));
    await back('commitBackGesture');
    await tester.settleMotion();
    expect(find.byKey(const ValueKey('page')), findsNothing);
  });

  testWidgets('under Reduce Motion the pages fade in place', (tester) async {
    await _pump(tester, reduceMotion: true);
    _push(_style(_rise));
    final seen = <double>{};
    for (var i = 0; i < 90; i++) {
      await tester.pump(glassPumpStep);
      expect(_at(tester, 'page'), Offset.zero & _size);
      expect(_at(tester, 'home'), Offset.zero & _size);
      seen.add(_opacity(tester, 'page'));
    }
    expect(seen.where((o) => o > 0.1 && o < 0.9), isNotEmpty);
    expect(_opacity(tester, 'page'), 1);
  });

  testWidgets("a page's transition is its own, then the theme's, then iOS's "
      'slide', (tester) async {
    Future<Rect> halfway(GlassPageStyle? theme, GlassPageStyle? own) async {
      await _pump(tester, theme: theme);
      await tester.settleMotion();
      _push(own);
      await _run(tester, 0.05);
      final at = _at(tester, 'page');
      await tester.settleMotion();
      _navigator.currentState!.pop();
      await tester.settleMotion();
      return at;
    }

    final native = await halfway(null, null);
    expect(native.top, 0);
    expect(native.left, greaterThan(0));
    final themed = await halfway(_style(_rise), null);
    expect(themed.left, 0);
    expect(themed.top, greaterThan(0));
    final own = await halfway(_style(_rise), _style(_aside));
    expect(own.top, 0);
    expect(own.left, inExclusiveRange(0, 200));
    // A spring alone keeps the theme's transition, field by field.
    final merged = await halfway(_style(_rise), _style(null, open: _even));
    expect(merged.left, 0);
    expect(merged.top, moreOrLessEquals(570, epsilon: 12));
  });

  testWidgets('a full-screen page takes the same transitions', (tester) async {
    await _pump(tester);
    unawaited(
      showGlassFullScreen<void>(
        context: _navigator.currentContext!,
        transition: const GlassFullScreenTransition.content(
          _aside,
          animation: _even,
        ),
        builder: (_) => const _Kept('page'),
      ),
    );
    await _run(tester, 0.5);
    expect(_at(tester, 'page').left, moreOrLessEquals(100, epsilon: 4));
    expect(_opacity(tester, 'page'), moreOrLessEquals(0.75, epsilon: 0.02));
    await tester.settleMotion();
    expect(_at(tester, 'page'), Offset.zero & _size);
  });
}
