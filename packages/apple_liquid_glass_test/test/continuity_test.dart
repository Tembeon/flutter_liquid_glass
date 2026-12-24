import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A label [left] from the view's left edge at [opacity].
Widget _label(double left, {double opacity = 1}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      Positioned(
        left: left,
        child: Opacity(opacity: opacity, child: const Text('label')),
      ),
    ],
  ),
);

void main() {
  Future<List<GlassJump>> run(
    WidgetTester tester,
    List<Widget> frames, {
    double driven = 0,
  }) async {
    final probe = GlassContinuityProbe(tester);
    for (final frame in frames) {
      await tester.pumpWidget(frame, duration: glassPumpStep);
      probe.sample(driven: driven);
    }
    return probe.takeJumps();
  }

  testWidgets('names what jumps, the frame and how far', (tester) async {
    final jumps = await run(tester, [
      for (final left in [0.0, 2.0, 4.0, 60.0, 62.0, 64.0]) _label(left),
    ]);
    expect(jumps.map((jump) => (jump.frame, jump.value)), [
      (3, 'left'),
      (3, 'right'),
    ]);
    expect(jumps.first.widget, startsWith('"label"'));
    expect(jumps.first.toString(), contains("2.00 4.00 60.00 62.00"));
  });

  testWidgets('names what comes, goes or changes its opacity at once', (
    tester,
  ) async {
    const gone = SizedBox();
    final jumps = await run(tester, [
      gone,
      gone,
      for (final opacity in [1.0, 1.0, 1.0, 0.4, 0.4, 0.4])
        _label(0, opacity: opacity),
      gone,
      gone,
    ]);
    expect(jumps.map((jump) => (jump.frame, jump.value)), [
      (2, 'appears'),
      (5, 'opacity'),
      (8, 'vanishes'),
    ]);
  });

  testWidgets('leaves alone what is fast from its start to its end, fades '
      'in and out, or goes with a finger', (tester) async {
    expect(
      await run(tester, [
        for (var i = 0; i < 4; i++) _label(0),
        for (var i = 0; i < 6; i++) _label(i * 60),
      ]),
      isEmpty,
    );
    expect(
      await run(tester, [
        for (var i = 0; i <= 5; i++) _label(0, opacity: i / 5),
        for (var i = 5; i >= 0; i--) _label(0, opacity: i / 5),
      ]),
      isEmpty,
    );
    expect(
      await run(
        tester,
        [_label(0), _label(200), _label(200), _label(200)],
        driven: 200,
      ),
      isEmpty,
    );
  });

  testWidgets('leaves alone rows that the edge of a clip passes, however fast, '
      'and names those that a clip lets go of at once', (tester) async {
    // Rows of 50 points, cut off [at] points down.
    Widget cut(double at) => Directionality(
      textDirection: TextDirection.ltr,
      child: ClipRect(
        clipper: _Above(at),
        child: Column(
          children: [
            for (var i = 0; i < 10; i++)
              SizedBox(
                height: 50,
                child: ColoredBox(
                  color: Color(0xFF000000 + 0x080808 * i),
                  child: const SizedBox.expand(),
                ),
              ),
          ],
        ),
      ),
    );

    final passed = await run(tester, [
      for (final at in [500.0, 500.0, 480.0, 435.0, 375.0, 305.0, 245.0, 200.0])
        cut(at),
      for (final at in [180.0, 175.0, 175.0]) cut(at),
    ]);
    expect(passed, isEmpty);

    final dropped = await run(tester, [
      for (final at in [500.0, 498.0, 496.0, 220.0, 218.0, 216.0, 216.0])
        cut(at),
    ]);
    expect(dropped, isNotEmpty);
    expect(dropped.map((jump) => (jump.frame, jump.value)).toSet(), {
      (3, 'reveal'),
    });
  });

  testWidgets('leaves alone what a clip lets go of under something solid', (
    tester,
  ) async {
    // The ground behind a row, cut off [at] points down, the row over what is
    // past the first 40 of it, or nothing over it.
    Widget cut(double at, {required bool hidden}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            clipper: _Above(at),
            child: const ColoredBox(color: Color(0xFF202020)),
          ),
          if (hidden)
            const Positioned.fill(
              top: 40,
              child: ColoredBox(color: Color(0xFFE0E0E0)),
            ),
        ],
      ),
    );

    for (final hidden in [true, false]) {
      final jumps = await run(tester, [
        for (final at in [500.0, 500.0, 500.0, 40.0, 40.0, 40.0, 500.0])
          cut(at, hidden: hidden),
        for (final at in [500.0, 500.0]) cut(at, hidden: hidden),
      ]);
      expect(
        jumps.map((jump) => (jump.frame, jump.value)),
        hidden ? isEmpty : [(3, 'reveal'), (6, 'reveal')],
      );
    }
  });

  testWidgets('names a law of the package broken on purpose: an island '
      'moved without the animation that slides it', (tester) async {
    final left = ValueNotifier<double>(0);
    addTearDown(left.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassContainer(
          child: ValueListenableBuilder(
            valueListenable: left,
            builder: (context, left, child) => Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: EdgeInsets.only(left: left),
                child: child,
              ),
            ),
            child: const GlassIsland(
              id: 'one',
              child: SizedBox(width: 60, height: 48),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    left.value = 80;
    await probe.pump(40);
    expect(probe.takeJumps(), isEmpty);
    withoutAnimation(() => left.value = 0);
    await probe.pump(10);
    final jumps = probe.takeJumps();
    expect(jumps.map((jump) => jump.value).toSet(), {'left', 'right'});
    expect(jumps.map((jump) => jump.frame).toSet(), {43});
    expect(jumps.first.widget, contains('GlassIsland'));
  });

  testWidgets('follows what sets off from under another like it that stays to '
      'fade, and names a jump of it', (tester) async {
    Widget two(double left, double shown) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          for (final (at, opacity) in [(left, 0.6), (100.0, shown)])
            Positioned(
              left: at,
              child: ColoredBox(
                color: Color.fromRGBO(200, 0, 0, opacity),
                child: const SizedBox.square(dimension: 20),
              ),
            ),
        ],
      ),
    );
    Future<List<GlassJump>> way(List<double> lefts) => run(tester, [
      for (final (i, left) in lefts.indexed) two(left, 0.5 - 0.05 * i),
    ]);
    expect(await way([100, 100, 100, 85, 45, 0]), isEmpty);
    expect((await way([100, 100, 100, 0, 0, 0])).map((jump) => jump.value), [
      'left',
      'right',
    ]);
  });

  testWidgets("holds a bar's title that is cut to less room by the side its "
      'words start at', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Widget bar(TextDirection direction, {required bool cut, double at = 0}) =>
        GlassTestApp(
          textDirection: direction,
          home: Align(
            alignment: Alignment.topLeft,
            child: Transform.translate(
              offset: Offset(at, 0),
              child: GlassNavigationBar(
                title: SizedBox(
                  width: cut ? 80 : null,
                  child: const Text('Letter'),
                ),
              ),
            ),
          ),
        );
    for (final direction in TextDirection.values) {
      // The words stay at the side they start at, or go 40 points aside.
      final probe = GlassContinuityProbe(tester);
      Rect title() => tester.getRect(find.text('Letter'));
      await tester.pumpWidget(bar(direction, cut: false));
      await tester.settleMotion();
      await probe.pump(3);
      final whole = title();
      double start(Rect rect) =>
          direction == TextDirection.ltr ? rect.left : rect.right;
      for (final aside in [0.0, 40.0]) {
        await tester.pumpWidget(bar(direction, cut: false));
        await tester.settleMotion();
        probe.sample(cut: true);
        await probe.pump(3);
        probe.takeJumps();
        await tester.pumpWidget(bar(direction, cut: true));
        final by = start(whole) - start(title());
        await tester.pumpWidget(bar(direction, cut: true, at: by + aside));
        probe.sample();
        await probe.pump(3);
        expect(
          [
            for (final jump in probe.takeJumps())
              if (jump.widget.startsWith('"Letter"')) jump.value,
          ],
          aside == 0
              ? isEmpty
              : [if (direction == TextDirection.ltr) 'left' else 'right'],
          reason: '$direction, $aside',
        );
      }
    }
  });

  testWidgets('leaves out what the test says the app cuts: one frame, or a '
      'widget in every one', (tester) async {
    final left = ValueNotifier<double>(0);
    addTearDown(left.dispose);
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: left,
        builder: (context, left, _) => _label(left),
      ),
    );
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    left.value = 100;
    await probe.pump(5, cut: true);
    expect(probe.takeJumps(), isEmpty);
    left.value = 0;
    await probe.pump(5);
    final jump = probe.takeJumps().first;
    expect((jump.value, jump.from, jump.to, jump.size), ('left', 100, 0, 100));
    probe.cuts = (jump) => jump.widget.startsWith('"label"');
    left.value = 100;
    await probe.pump(5);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('names a color the app cuts and not one a control switches', (
    tester,
  ) async {
    final on = ValueNotifier(false);
    addTearDown(on.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: ValueListenableBuilder(
            valueListenable: on,
            builder: (context, on, _) => Column(
              children: [
                GlassButton.prominent(
                  onPressed: on ? () {} : null,
                  child: const Text('Go'),
                ),
                SizedBox.square(
                  dimension: 40,
                  child: ColoredBox(
                    color: on
                        ? const Color(0xFFFF0000)
                        : const Color(0xFF000000),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    on.value = true;
    await probe.pump(5);
    final jump = probe.takeJumps().single;
    expect((jump.value, jump.size), ('red', 1));
    expect(jump.widget, contains('ColoredBox'));
  });
}

class const _Above(final double at) extends CustomClipper<Rect> {
  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width, at);

  @override
  bool shouldReclip(_Above old) => old.at != at;
}
