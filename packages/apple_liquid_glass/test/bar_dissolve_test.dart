import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';
import 'support/capturing_view.dart';

const _red = Color(0xFFFF0000);
const _green = Color(0xFF00FF00);
const _screen = ValueKey('screen');
const _key = ValueKey('subject');

// The middle of the title item's capsule on every page here.
const _middle = Offset(201, 84);

Widget _box(Color color) => SizedBox(
  width: 60,
  height: 20,
  child: ColoredBox(color: color),
);

GlassBarItem _custom(Color color) => GlassBarItem.custom(
  key: _key,
  child: Center(child: _box(color)),
);

GlassBarItem _button(Color color) => GlassBarItem(
  key: _key,
  icon: _box(color),
  semanticLabel: 'Subject',
  onPressed: () {},
);

Widget _page(
  GlassBarItem titleItem, {
  List<GlassBarEntry> trailing = const [],
}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: const Text('Thread'),
    titleItem: titleItem,
    trailing: trailing,
  ),
  child: const ColoredBox(color: Color(0xFFFFFFFF)),
);

final class _Screen(final WidgetTester tester) {
  final navigator = GlobalKey<NavigatorState>();

  Future<void> pump(
    Widget home, {
    TextDirection textDirection = TextDirection.ltr,
    GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
    GlassRenderer renderer = const FlatGlassRenderer(),
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _screen,
        child: GlassTestApp(
          navigatorKey: navigator,
          textDirection: textDirection,
          traits: traits,
          renderer: renderer,
          home: home,
        ),
      ),
    );
    await tester.settleMotion();
  }

  void push(Widget page) => unawaited(
    navigator.currentState!.push(GlassPageRoute<void>(builder: (_) => page)),
  );

  void replace(Widget page) => unawaited(
    navigator.currentState!.pushReplacement(
      GlassPageRoute<void>(builder: (_) => page),
    ),
  );

  // The capsule of the title item.
  Rect get capsule => tester
      .probeGlassContainers()
      .expand((probe) => probe.unions)
      .where((body) => body.isShown)
      .map((body) => body.scaledRect)
      .firstWhere((rect) => rect.contains(_middle));

  Future<({int r, int g, int b, int a})> at(Offset point) =>
      boundaryPixelAt(tester, find.byKey(_screen), point);

  // How red each point of the line through the middle of the item is.
  Future<List<double>> line() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_screen),
    );
    final image = await imageNextTask(tester, boundary.toImage);
    final bytes = (await tester.runAsync(image.toByteData))!;
    final start = _middle.dy.toInt() * image.width;
    final reds = [
      for (var i = start; i < start + image.width; i++)
        (bytes.getUint8(4 * i) - bytes.getUint8(4 * i + 1)) / 255,
    ];
    image.dispose();
    return reds;
  }

  // The shares of red and green at the middle of the item, frame by frame.
  Future<List<({double red, double green})>> course(int frames) async => [
    for (var i = 0; i < frames; i++)
      await () async {
        await tester.pump(glassPumpStep);
        final (:r, :g, :b, a: _) = await at(_middle);
        // Neither the capsule nor the page shows through the two.
        expect(b, lessThan(4), reason: 'frame $i');
        expect(r + g, inInclusiveRange(250, 260), reason: 'frame $i');
        return (red: r / 255, green: g / 255);
      }(),
  ];
}

void main() {
  for (final (name, first, next) in [
    ('custom content', _custom(_red), _custom(_green)),
    ('custom content and a button', _custom(_red), _button(_green)),
    ('a button and custom content', _button(_red), _custom(_green)),
    ('a button', _button(_red), _button(_green)),
  ]) {
    for (final direction in TextDirection.values) {
      testWidgets('what a title item shows on one page dissolves into what it '
          'shows on the next, on a push and a pop: $name '
          '(${direction.name})', (tester) async {
        final screen = _Screen(tester);
        await screen.pump(_page(first), textDirection: direction);
        screen.push(_page(next));
        await tester.pump();
        final pushed = await screen.course(30);
        expect(pushed.first.red, greaterThan(0.95));
        expect(pushed.last.green, greaterThan(0.99));
        for (var i = 1; i < pushed.length; i++) {
          final step = pushed[i].green - pushed[i - 1].green;
          expect(step, inInclusiveRange(-0.01, 0.2), reason: 'frame $i');
        }
        await tester.settleMotion();

        screen.navigator.currentState!.pop();
        await tester.pump();
        final popped = await screen.course(30);
        expect(popped.first.green, greaterThan(0.95));
        expect(popped.last.red, greaterThan(0.99));
        for (var i = 1; i < popped.length; i++) {
          final step = popped[i].red - popped[i - 1].red;
          expect(step, inInclusiveRange(-0.01, 0.2), reason: 'frame $i');
        }
      });
    }
  }

  for (final (name, renderer) in const [
    ('simplified', FakeGlassRenderer()),
    ('full', LiquidGlassRenderer()),
  ]) {
    testWidgets('it dissolves on $name glass too', (tester) async {
      final screen = _Screen(tester);
      await screen.pump(_page(_custom(_red)), renderer: renderer);
      await loadGlass(tester);
      screen.push(_page(_button(_green)));
      await tester.pump();
      final course = await screen.course(30);
      expect(course.first.red, greaterThan(0.95));
      expect(course.last.green, greaterThan(0.99));
      expect(course.where((at) => at.red > 0.1 && at.green > 0.1), isNotEmpty);
    }, skip: skipWithoutCopies);
  }

  testWidgets('an item that changes its place under Reduce Motion fades out '
      'there with what it showed, and in where it goes with what it shows', (
    tester,
  ) async {
    final screen = _Screen(tester);
    await screen.pump(
      _page(_custom(_red)),
      traits: const GlassTraitsOverrideData(reduceMotion: true),
    );
    screen.push(_page(_button(_green)));
    await tester.pump();
    var (red, green) = (255, 0);
    for (var i = 0; i < 40; i++) {
      await tester.pump(glassPumpStep);
      final (:r, :g, :b, a: _) = await screen.at(_middle);
      // The capsule's white shows through the item.
      expect(math.min(r - b, g - b), lessThan(3), reason: 'frame $i');
      expect(r - b, inInclusiveRange(red - 50, red + 2), reason: 'frame $i');
      expect(g - b, inInclusiveRange(green - 2, green + 50));
      (red, green) = (r - b, g - b);
    }
    expect((red, green), (0, 255));
  });

  testWidgets('and still brings the one and takes the other along where the '
      'bar changes on the way', (tester) async {
    Widget page(List<GlassBarEntry> trailing) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(trailing: trailing),
      child: const ColoredBox(color: Color(0xFFFFFFFF)),
    );

    GlassBarItem other(String name) => GlassBarItem(
      key: ValueKey(name),
      icon: _box(const Color(0xFF0000FF)),
      semanticLabel: name,
      onPressed: () {},
    );

    for (final frames in [8, 11]) {
      final screen = _Screen(tester);
      final more = ValueNotifier(false);
      addTearDown(more.dispose);
      await screen.pump(
        page([_custom(_red)]),
        traits: const GlassTraitsOverrideData(reduceMotion: true),
      );
      screen.push(
        ValueListenableBuilder(
          valueListenable: more,
          builder: (context, more, _) => page([
            _button(_green),
            other('One'),
            if (more) other('Two'),
          ]),
        ),
      );
      await tester.pump();
      // How much of the bar's row each fills, of its whole width.
      var (red, green) = (1.0, 0.0);
      for (var i = 0; i < 60; i++) {
        if (i == frames) more.value = true;
        await tester.pump(glassPumpStep);
        final line = await screen.line();
        double shareOf(double sign) =>
            line.fold<double>(0, (sum, at) => sum + math.max(0, sign * at)) /
            60;
        final now = (shareOf(1), shareOf(-1));
        final reason = 'frame $i, changed at $frames';
        expect(now.$1, closeTo(red, 0.18), reason: reason);
        expect(now.$2, closeTo(green, 0.18), reason: reason);
        expect(math.min(now.$1, now.$2), lessThan(0.01), reason: reason);
        (red, green) = now;
      }
      expect(red, 0);
      expect(green, closeTo(1, 0.01));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('it dissolves under Reduce Motion where it stands', (
    tester,
  ) async {
    final screen = _Screen(tester);
    await screen.pump(
      _page(_custom(_red)),
      traits: const GlassTraitsOverrideData(reduceMotion: true),
    );
    screen.replace(_page(_button(_green)));
    await tester.pump();
    final course = await screen.course(40);
    expect(course.first.red, greaterThan(0.95));
    expect(course.where((at) => at.red > 0.1 && at.green > 0.1), isNotEmpty);
    expect(course.last.green, greaterThan(0.99));
  });

  testWidgets('a pop that turns a push back dissolves from what the item shows '
      'by then', (tester) async {
    final screen = _Screen(tester);
    await screen.pump(_page(_custom(_red)));
    screen.push(_page(_button(_green)));
    await tester.pump();
    final there = await screen.course(9);
    expect(there.last.green, inInclusiveRange(0.3, 0.8));
    screen.navigator.currentState!.pop();
    await tester.pump();
    final back = await screen.course(40);
    expect(back.first.green, closeTo(there.last.green, 0.2));
    for (var i = 1; i < back.length; i++) {
      expect(back[i].red - back[i - 1].red, inInclusiveRange(-0.01, 0.2));
    }
    expect(back.last.red, greaterThan(0.99));
  });

  testWidgets('it dissolves where the next page takes the place of the one '
      'before and nothing of the bar moves', (tester) async {
    final screen = _Screen(tester);
    await screen.pump(_page(_custom(_red)));
    screen.replace(_page(_button(_green)));
    await tester.pump();
    final course = await screen.course(40);
    expect(course.first.red, greaterThan(0.95));
    expect(course.where((at) => at.red > 0.1 && at.green > 0.1), isNotEmpty);
    expect(course.last.green, greaterThan(0.99));
  });

  for (final completes in [true, false]) {
    testWidgets('a swipe back that ${completes ? 'pops' : 'lets go'} never '
        'shows the item go over at once', (tester) async {
      final screen = _Screen(tester);
      await screen.pump(_page(_custom(_red)));
      screen.push(_page(_button(_green)));
      await tester.settleMotion();
      final seen = [(red: 0.0, green: 1.0)];
      final finger = await tester.startGesture(const Offset(3, 500));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(Offset(completes ? 24 : 8, 0));
        seen.addAll(await screen.course(1));
      }
      if (!completes) {
        for (var i = 0; i < 6; i++) {
          await finger.moveBy(const Offset(-10, 0));
          seen.addAll(await screen.course(1));
        }
      }
      await finger.up();
      seen.addAll(await screen.course(40));
      for (var i = 1; i < seen.length; i++) {
        expect(
          (seen[i].red - seen[i - 1].red).abs(),
          lessThan(0.2),
          reason: 'frame $i',
        );
      }
      expect(completes ? seen.last.red : seen.last.green, greaterThan(0.99));
    });
  }

  for (final direction in TextDirection.values) {
    for (final way in ['push', 'pop', 'swipe that pops', 'swipe let go of']) {
      testWidgets('what both pages draw alike at an end of the capsule stays '
          'at that end, whole, in every frame: a $way (${direction.name})', (
        tester,
      ) async {
        const subject = Key('what both draw');
        const item = GlassBarItem.custom(
          key: _key,
          child: Align(
            key: subject,
            alignment: AlignmentDirectional.centerStart,
            child: SizedBox.square(
              dimension: 20,
              child: ColoredBox(color: _red),
            ),
          ),
        );
        final screen = _Screen(tester);
        await screen.pump(_page(item), textDirection: direction);
        final page = _page(item, trailing: [barIcon('a'), barIcon('b')]);
        if (way != 'push') {
          screen.push(page);
          await tester.settleMotion();
        }
        var last = await screen.line();
        final first = last;
        void expectAtTheEnd() {
          var (red, at) = (0.0, 0.0);
          for (final (x, share) in last.indexed) {
            red += share;
            at += share * (x + 0.5);
          }
          expect(red, closeTo(20, 1));
          final box = tester.getRect(find.byKey(subject));
          final capsule = screen.capsule;
          expect(box.left, greaterThan(capsule.left));
          expect(box.right, lessThan(capsule.right));
          expect(
            at / red,
            closeTo(switch (direction) {
              TextDirection.ltr => box.left + 10,
              TextDirection.rtl => box.right - 10,
            }, 0.5),
          );
        }

        expectAtTheEnd();
        Future<void> frames(int count) async {
          for (var i = 0; i < count; i++) {
            await tester.pump(glassPumpStep);
            last = await screen.line();
            expectAtTheEnd();
          }
        }

        switch (way) {
          case 'push':
            screen.push(page);
          case 'pop':
            screen.navigator.currentState!.pop();
          default:
            final (edge, side) = switch (direction) {
              TextDirection.ltr => (3.0, 1.0),
              TextDirection.rtl => (399.0, -1.0),
            };
            final finger = await tester.startGesture(Offset(edge, 500));
            for (var i = 0; i < 10; i++) {
              await finger.moveBy(Offset(20 * side, 0));
              await frames(1);
            }
            if (way == 'swipe let go of') {
              for (var i = 0; i < 6; i++) {
                await finger.moveBy(Offset(-30 * side, 0));
                await frames(1);
              }
            }
            await finger.up();
        }
        await frames(40);
        expect(
          listEquals(
            [for (final red in last) red > 0.5],
            [for (final red in first) red > 0.5],
          ),
          way == 'swipe let go of',
        );
      });
    }
  }

  testWidgets('what both pages draw alike stands still, and a page that '
      'changes its own item changes it at once', (tester) async {
    final screen = _Screen(tester);
    await screen.pump(_page(_custom(_red)));
    screen.push(_page(_button(_red)));
    await tester.pump();
    for (final at in await screen.course(30)) {
      expect(at.red, greaterThan(0.98));
    }
    await tester.settleMotion();

    final color = ValueNotifier(_red);
    addTearDown(color.dispose);
    screen.push(
      ValueListenableBuilder(
        valueListenable: color,
        builder: (context, color, _) => _page(_custom(color)),
      ),
    );
    await tester.settleMotion();
    color.value = _green;
    await tester.pump();
    expect((await screen.course(1)).single.green, greaterThan(0.99));
  });

  testWidgets('what the item showed stays where it stood as its capsule '
      'changes its width, and within the capsule', (tester) async {
    GlassBarItem edges(Color start, Color end) => GlassBarItem.custom(
      key: _key,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final color in [start, end])
            SizedBox.square(dimension: 20, child: ColoredBox(color: color)),
        ],
      ),
    );
    final screen = _Screen(tester);
    await screen.pump(_page(edges(_red, _red)));
    const start = Offset(36, 84);
    expect((await screen.at(start)).g, lessThan(4));
    screen.push(_page(edges(_green, _green), trailing: [barIcon('a')]));
    await tester.pump();
    await tester.pump(glassPumpStep);
    expect((await screen.at(start)).g, lessThan(16));
    await tester.settleMotion();

    final outside = Offset(screen.capsule.left - 6, 84);
    screen.navigator.currentState!.pop();
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.pump(glassPumpStep);
      final (:r, :g, :b, a: _) = await screen.at(outside);
      expect((r - g).abs(), lessThan(8), reason: 'frame $i: $r $g $b');
    }
  });

  for (final direction in TextDirection.values) {
    testWidgets('what a title item as wide as its content showed sets out from '
        'where it stood, for one of another width '
        '(${direction.name})', (tester) async {
      Widget page(Color color, double width) => GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const Text('Thread'),
          leading: [
            for (final name in ['a', 'b', 'c'])
              barIcon(name, key: ValueKey(name)),
          ],
          titleItem: GlassBarItem.custom(
            key: _key,
            child: SizedBox(
              width: width,
              child: ColoredBox(color: color),
            ),
          ),
          titleItemWidth: const GlassTitleItemWidth.fitted(),
        ),
        child: const ColoredBox(color: Color(0xFFFFFFFF)),
      );
      final screen = _Screen(tester);
      await screen.pump(const SizedBox(), textDirection: direction);
      screen.push(page(_red, 40));
      await tester.settleMotion();
      final stood = await screen.line();
      expect(stood.reduce((sum, red) => sum + red), closeTo(40, 2));
      screen.push(page(_green, 100));
      for (var frame = 0; frame < 4; frame++) {
        await tester.pump(glassPumpStep);
        final line = await screen.line();
        for (final (x, red) in line.indexed) {
          expect(red, closeTo(stood[x], 0.1), reason: 'frame $frame at $x');
        }
      }
    });
  }

  testWidgets('assistive technology reads the item of the page that stays in '
      'the frame a page swiped off the screen ends, while what the item showed '
      'there still leaves', (tester) async {
    Widget page(String name) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Thread'),
        titleItem: GlassBarItem.custom(
          key: _key,
          child: MotionContentTransition(
            child: GlassButton(
              key: ValueKey(name),
              onPressed: () {},
              child: Text(name),
            ),
          ),
        ),
      ),
      child: const ColoredBox(color: Color(0xFFFFFFFF)),
    );
    bool shows(String name) => find.text(name).evaluate().isNotEmpty;
    bool reads(String name) =>
        find.semantics.byLabel(name).evaluate().isNotEmpty;

    final semantics = tester.ensureSemantics();
    final screen = _Screen(tester);
    await screen.pump(page('Alpha'));
    screen.push(page('Omega'));
    await tester.settleMotion();
    expect((reads('Alpha'), reads('Omega')), (false, true));

    final finger = await tester.startGesture(const Offset(0.5, 500));
    for (final x in [60.0, 200.0, 330.0, 401.5]) {
      await finger.moveTo(Offset(x, 500));
      await tester.pump(glassPumpStep);
    }
    await finger.up();
    await tester.pump(glassPumpStep);
    expect(screen.navigator.currentState!.canPop(), isFalse);
    expect(shows('Omega'), isTrue);
    while (shows('Omega')) {
      expect(reads('Omega'), isFalse);
      await tester.pump(glassPumpStep);
    }
    await tester.settleMotion();
    expect(reads('Alpha'), isTrue);
    semantics.dispose();
  });

  testWidgets('a bar whose item has dissolved rests', (tester) async {
    final screen = _Screen(tester);
    await screen.pump(_page(_custom(_red)));
    screen.push(_page(_button(_green)));
    await tester.settleMotion();
    await tester.expectFramesRest();
  });

  testWidgets('an item that dissolves may go with the window it stood in', (
    tester,
  ) async {
    final screen = _Screen(tester);
    Widget page(Color color) => Builder(
      builder: (context) => GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const Text('Thread'),
          trailing: [if (MediaQuery.widthOf(context) < 500) _button(color)],
        ),
        child: const SizedBox.expand(),
      ),
    );
    final item = find.byWidgetPredicate(
      (widget) => widget is ColoredBox && widget.color == _green,
    );
    await screen.pump(page(_red));
    screen.push(page(_green));
    await tester.pumpMotionFrames(8);
    expect(item, findsOneWidget);
    GlassTestWindows.iPhoneLandscape.apply(tester);
    await tester.pumpMotionFrames(1);
    expect(item, findsNothing);
    await tester.settleMotion();
    GlassTestWindows.iPhone.apply(tester);
    await tester.settleMotion();
    expect(item, findsOneWidget);
  });
}
