// An item of the bar that two pages have under one identity and draw each in
// its own way: the next look stands whole from the first frame, against the
// leading edge of the capsule that stretches to it, and cut by it.
import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

const _red = Color(0xFFFF0000);
const _green = Color(0xFF00FF00);
const _screen = ValueKey('screen');
const _key = ValueKey('subject');

Widget _box(Color color, double width) => SizedBox(
  width: width,
  height: 20,
  child: ColoredBox(color: color),
);

GlassBarItem _custom(Color color, double width) =>
    GlassBarItem.custom(key: _key, child: _box(color, width));

GlassBarItem _button(Color color, double width) => GlassBarItem(
  key: _key,
  icon: _box(color, width),
  semanticLabel: 'Subject',
  onPressed: () {},
);

enum _Side() {
  leading,
  trailing,
  toolbar,
}

Widget _page(_Side side, List<GlassBarEntry> items) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    leading: side == .leading ? items : const [],
    automaticallyImplyLeading: side != .leading,
    trailing: side == .trailing ? items : const [],
  ),
  toolbar: side == .toolbar ? GlassToolbar(items: items) : null,
  child: const ColoredBox(color: Color(0xFFFFFFFF)),
);

typedef _Frame = ({
  // Where the red and the green show, from left to right.
  (int, int)? red,
  (int, int)? green,
  Rect capsule,
});

final class _Bars(final WidgetTester tester, final _Side side) {
  final navigator = GlobalKey<NavigatorState>();

  Future<void> show(
    GlassBarItem item, {
    TextDirection direction = .ltr,
    GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
    GlassRenderer renderer = const FlatGlassRenderer(),
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _screen,
        child: GlassTestApp(
          navigatorKey: navigator,
          textDirection: direction,
          traits: traits,
          renderer: renderer,
          home: _page(side, [item]),
        ),
      ),
    );
    await tester.settleMotion();
  }

  void push(GlassBarItem item) => unawaited(
    navigator.currentState!.push(
      GlassPageRoute<void>(builder: (_) => _page(side, [item])),
    ),
  );

  bool get _left =>
      (side == .leading) ==
      (Directionality.of(navigator.currentContext!) == .ltr);

  // The glass around the item: the one furthest to its side, or at the bottom.
  Rect get _capsule => tester
      .probeGlassContainers()
      .expand((probe) => probe.unions)
      .where((body) => body.isShown)
      .map((body) => body.scaledRect)
      .reduce(
        (a, b) => switch (side) {
          .toolbar => a.center.dy > b.center.dy ? a : b,
          _ => (a.center.dx < b.center.dx) == _left ? a : b,
        },
      );

  Future<_Frame> frame() async {
    final capsule = _capsule;
    final pixels = await boundaryPixels(tester, find.byKey(_screen));
    final y = capsule.center.dy.round();
    (int, int)? reach(bool Function(int r, int g, int b) shows) {
      final at = [
        for (var x = 0; x < pixels.width; x++)
          if (pixels.rgbaAt(x, y) case (:final r, :final g, :final b, a: _)
              when shows(r, g, b))
            x,
      ];
      return at.isEmpty ? null : (at.first, at.last + 1);
    }

    return (
      red: reach((r, g, b) => r > 40 + g && r > 40 + b),
      green: reach((r, g, b) => g > 40 + r && g > 40 + b),
      capsule: capsule,
    );
  }

  Future<List<_Frame>> frames(int count) async => [
    for (var i = 0; i < count; i++)
      await () async {
        await tester.pump(glassPumpStep);
        return frame();
      }(),
  ];
}

/// How far what shows from [shown] on stands from the leading edge of
/// [capsule].
double _lead((int, int) shown, Rect capsule, TextDirection direction) =>
    switch (direction) {
      TextDirection.ltr => shown.$1 - capsule.left,
      TextDirection.rtl => capsule.right - shown.$2,
    };

void main() {
  // The look that comes, green or red, shows whole in every frame against the
  // leading edge of the glass, which cuts it, and the other in none.
  void expectStandsWhole(
    List<_Frame> frames, {
    required bool green,
    required double width,
    required TextDirection direction,
  }) {
    ((int, int)?, (int, int)?) looks(_Frame frame) =>
        green ? (frame.green, frame.red) : (frame.red, frame.green);
    final rest = _lead(looks(frames.last).$1!, frames.last.capsule, direction);
    for (final (i, frame) in frames.indexed) {
      final (next, last) = looks(frame);
      final capsule = frame.capsule;
      final reason = 'frame $i: $frame';
      expect(last, isNull, reason: reason);
      expect(next, isNotNull, reason: reason);
      expect(
        _lead(next!, capsule, direction),
        closeTo(rest, 1.5),
        reason: reason,
      );
      expect(
        next.$2 - next.$1,
        closeTo(math.min(width, capsule.width - rest), 2),
        reason: reason,
      );
    }
  }

  for (final side in _Side.values) {
    for (final direction in TextDirection.values) {
      testWidgets(
        'the next look of an item stands whole at the leading edge of '
        'its capsule from the first frame, on a push and a pop: '
        '${side.name}, ${direction.name}',
        (tester) async {
          final bars = _Bars(tester, side);
          await bars.show(_custom(_red, 60), direction: direction);
          bars.push(_custom(_green, 120));
          await tester.pump();
          expectStandsWhole(
            await bars.frames(36),
            green: true,
            width: 120,
            direction: direction,
          );
          await tester.settleMotion();
          bars.navigator.currentState!.pop();
          await tester.pump();
          expectStandsWhole(
            await bars.frames(36),
            green: false,
            width: 60,
            direction: direction,
          );
        },
      );
    }
  }

  for (final (name, renderer, traits) in const [
    ('simplified glass', FakeGlassRenderer(), GlassTraitsOverrideData()),
    ('full glass', LiquidGlassRenderer(), GlassTraitsOverrideData()),
    (
      'a dark screen',
      FlatGlassRenderer(),
      GlassTraitsOverrideData(brightness: Brightness.dark),
    ),
    (
      'Reduce Motion',
      FlatGlassRenderer(),
      GlassTraitsOverrideData(reduceMotion: true, prefersCrossFade: false),
    ),
  ]) {
    testWidgets('and with $name', (tester) async {
      final bars = _Bars(tester, .trailing);
      await bars.show(_custom(_red, 60), traits: traits, renderer: renderer);
      await loadGlass(tester);
      bars.push(_button(_green, 24));
      await tester.pump();
      expectStandsWhole(
        await bars.frames(36),
        green: true,
        width: 24,
        direction: .ltr,
      );
      await tester.settleMotion();
      bars.navigator.currentState!.pop();
      await tester.pump();
      expectStandsWhole(
        await bars.frames(36),
        green: false,
        width: 60,
        direction: .ltr,
      );
    }, skip: skipWithoutCopies);
  }

  testWidgets('a pop in the middle of the push brings the look before back at '
      'once, and the glass goes on from where it is', (tester) async {
    final bars = _Bars(tester, .trailing);
    await bars.show(_custom(_red, 60));
    bars.push(_custom(_green, 120));
    await tester.pump();
    final there = await bars.frames(9);
    expect(there.last.capsule.width, inInclusiveRange(76, 120));
    bars.navigator.currentState!.pop();
    await tester.pump();
    final back = await bars.frames(36);
    expect(back.map((frame) => frame.green), everyElement(isNull));
    expect(back.map((frame) => frame.red), everyElement(isNotNull));
    final all = [there.last, ...back];
    for (var i = 1; i < all.length; i++) {
      expect(
        (all[i].capsule.left - all[i - 1].capsule.left).abs(),
        lessThan(12),
        reason: 'frame $i',
      );
    }
  });

  testWidgets('an item that goes on the way goes from where it is', (
    tester,
  ) async {
    final bars = _Bars(tester, .trailing);
    final has = ValueNotifier(true);
    addTearDown(has.dispose);
    await bars.show(_custom(_red, 60));
    unawaited(
      bars.navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => ValueListenableBuilder(
            valueListenable: has,
            builder: (context, has, _) => _page(.trailing, [
              if (has) _custom(_green, 120),
              GlassBarItem(
                key: const ValueKey('other'),
                icon: _box(const Color(0xFF0000FF), 20),
                semanticLabel: 'Other',
                onPressed: () {},
              ),
            ]),
          ),
        ),
      ),
    );
    await tester.pump();
    await bars.frames(5);
    final green = find.byWidgetPredicate(
      (widget) => widget is ColoredBox && widget.color == _green,
    );
    var last = tester.getTopLeft(green).dx;
    await tester.pump(glassPumpStep);
    var step = tester.getTopLeft(green).dx - last;
    has.value = false;
    for (var i = 0; i < 12; i++) {
      last = tester.getTopLeft(green).dx;
      await tester.pump(glassPumpStep);
      final next = tester.getTopLeft(green).dx - last;
      expect(next, closeTo(step, 10), reason: 'frame $i');
      step = next;
    }
  });

  for (final pops in [true, false]) {
    testWidgets(
      'a finger that swipes the page back keeps the look of that page '
      '${pops ? 'until it lets the page go' : 'as it lets it come back'}',
      (
        tester,
      ) async {
        final bars = _Bars(tester, .trailing);
        await bars.show(_custom(_red, 60));
        bars.push(_custom(_green, 120));
        await tester.settleMotion();
        final finger = await tester.startGesture(const Offset(3, 500));
        for (var i = 0; i < 12; i++) {
          await finger.moveBy(Offset(pops ? 24 : 6, 0));
          final frame = (await bars.frames(1)).single;
          expect(frame.red, isNull, reason: 'frame $i');
          expect(frame.green, isNotNull, reason: 'frame $i');
        }
        if (!pops) {
          for (var i = 0; i < 6; i++) {
            await finger.moveBy(const Offset(-10, 0));
            await tester.pump(glassPumpStep);
          }
        }
        await finger.up();
        await tester.pump();
        for (final (i, frame) in (await bars.frames(36)).indexed) {
          final (shows, gone) = pops
              ? (frame.red, frame.green)
              : (frame.green, frame.red);
          expect(gone, isNull, reason: 'frame $i');
          expect(shows, isNotNull, reason: 'frame $i');
        }
      },
    );
  }

  testWidgets('a bar that cross-fades with its page fades the one look into '
      'the other', (tester) async {
    final bars = _Bars(tester, .trailing);
    await bars.show(
      _custom(_red, 60),
      traits: const GlassTraitsOverrideData(
        reduceMotion: true,
        prefersCrossFade: true,
      ),
    );
    bars.push(_custom(_green, 60));
    await tester.pump();
    final reds = <int>[];
    for (var i = 0; i < 40; i++) {
      await tester.pump(glassPumpStep);
      final at = Offset(bars._capsule.center.dx, bars._capsule.center.dy);
      final (:r, :g, :b, a: _) = await boundaryPixelAt(
        tester,
        find.byKey(_screen),
        at,
      );
      expect(b, lessThan(8), reason: 'frame $i');
      expect(r + g, inInclusiveRange(245, 265), reason: 'frame $i');
      reds.add(r);
    }
    expect(reds.first, greaterThan(240));
    expect(reds.last, lessThan(4));
    for (var i = 1; i < reds.length; i++) {
      expect(reds[i - 1] - reds[i], inInclusiveRange(-3, 50));
    }
  });
}
