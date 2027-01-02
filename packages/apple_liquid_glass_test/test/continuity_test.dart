import 'dart:async';
import 'dart:ui';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' hide Image;
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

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

// Named as the glass and the wash of a button.
class const _RawGlassButton({required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => child;
}

class const _PressedFill({required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => child;
}

// Named as what a container draws its leaving islands in.
class const _Bodies({required final Widget child}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => child;
}

class const _ItemPainter(
  final Image image, {
  required final double shown,
  required final double left,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => canvas.drawImage(
    image,
    size.center(Offset(left - 10, -10)),
    Paint()..color = Color.fromRGBO(0, 0, 0, shown),
  );

  @override
  bool shouldRepaint(_ItemPainter oldDelegate) => shown != oldDelegate.shown;
}

// Named as what draws a page on its way out of a photo or back.
class const _ZoomBox({required final Widget child}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => child;
}

class const _Zoomed() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: Color(0xFFF0E0D0),
    child: Center(child: Text('zoomed')),
  );
}

// Named as what draws the look of a source in a page on its way out of it.
class const _LookPicture({required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => child;
}

// Named as what draws all of such a page.
class _RenderZoom() extends RenderProxyBox;

class const _Zoom({required super.child})
    extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderZoom();
}

// Named as what lights a row of a list up.
class const GlassListRowBody({required final Widget child, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => child;
}

class const GlassHighlightPaint({required final Widget child, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => child;
}

// Named as what holds a handle of a selection in Flutter's own fields.
class const _SelectionHandleOverlay({required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => child;
}

// Named as what draws the handles of a field of glass.
class const _HandlesWithText() extends LeafRenderObjectWidget {
  @override
  _RenderHandlesWithText createRenderObject(BuildContext context) =>
      _RenderHandlesWithText();
}

class _RenderHandlesWithText() extends RenderBox {
  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(const Size(12, 24));

  @override
  void performLayout() => size = getDryLayout(constraints);

  @override
  void paint(PaintingContext context, Offset offset) => context.canvas.drawRect(
    offset & size,
    Paint()..color = const Color(0xFF0088FF),
  );
}

// Named as what draws the spinner of a refresh.
class const _RefreshLook({required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => child;
}

class _Filled(final Path path) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawPath(path, Paint()..color = const Color(0xFF008800));

  @override
  bool shouldRepaint(_Filled old) => old.path != path;
}

/// A square at each [draws]' left edge and opacity, all by one object.
class _Glyphs(final List<(double, double)> draws) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    for (final (left, opacity) in draws) {
      canvas.drawRect(
        Rect.fromLTWH(left, 0, 20, 20),
        Paint()..color = const Color(0xFF102030).withValues(alpha: opacity),
      );
    }
  }

  @override
  bool shouldRepaint(_Glyphs old) => true;
}

// Draws a square [from] where its place is, and hears [heard].
class const _Drawn(
  final ValueGetter<double> from, {
  required final Listenable heard,
}) extends CustomPainter {
  this : super(repaint: heard);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Rect.fromLTWH(from(), 0, 20, 20),
    Paint()..color = const Color(0xFF102030),
  );

  @override
  bool shouldRepaint(_Drawn old) => false;
}

/// An oval stroked in each of [rects], all by one object.
class _Strokes(final List<Rect> rects) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    for (final rect in rects) {
      canvas.drawOval(
        rect,
        Paint()
          ..color = const Color(0xFF204060)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_Strokes old) => true;
}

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

  testWidgets('names a painter that hears a frame late that it was put '
      'elsewhere, whose picture stood there, and not one that hears it at '
      'once', (tester) async {
    for (final late in [true, false]) {
      var place = 0.0;
      final heard = ChangeNotifier();
      addTearDown(heard.dispose);
      Widget at() => Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Positioned(
              left: place,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _Drawn(() => 20 - place, heard: heard),
                  size: const Size.square(20),
                ),
              ),
            ),
          ],
        ),
      );
      final probe = GlassContinuityProbe(tester);
      await tester.pumpWidget(at());
      probe.sample();
      await probe.pump(3);
      place = 40;
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      if (!late) heard.notifyListeners();
      await tester.pumpWidget(at(), duration: glassPumpStep);
      probe.sample();
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      heard.notifyListeners();
      await probe.pump(4);
      final jumps = probe.takeJumps();
      expect(jumps.map((jump) => jump.value).toSet(), {
        if (late) ...{'left', 'right'},
      });
    }
  });

  testWidgets('reads what a host paints twice to lift it once, where it was '
      'painted last', (tester) async {
    Widget at(double left) => Directionality(
      textDirection: TextDirection.ltr,
      child: MotionLayout(
        raised: const ValueKey('raised'),
        layoutBuilder: (context, children) => Stack(children: children),
        children: [
          Padding(
            key: const ValueKey('raised'),
            padding: EdgeInsets.only(left: left),
            child: const ColoredBox(
              color: Color(0xFF102030),
              child: SizedBox.square(dimension: 40),
            ),
          ),
        ],
      ),
    );
    final probe = GlassContinuityProbe(tester);
    await tester.pumpWidget(at(100));
    probe.sample();
    expect(probe.drawn, hasLength(1));
    await probe.pump(3);
    await tester.pumpWidget(at(200), duration: glassPumpStep);
    probe.sample();
    await probe.pump(3);
    expect(probe.takeJumps().map((jump) => jump.value).toSet(), {
      'left',
      'right',
    });
  });

  testWidgets('a number that rolls is no jump, and one put elsewhere is', (
    tester,
  ) async {
    Widget price(String text, {double top = 100}) => GlassTestApp(
      home: Stack(
        children: [
          Positioned(left: 40, top: top, child: MotionNumericText(text)),
        ],
      ),
    );
    await tester.pumpWidget(price('€142'));
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    for (final text in ['€143', '€71', '€1,071']) {
      await tester.pumpWidget(price(text));
      probe.sample();
      await probe.pump(50);
      expect(probe.takeJumps(), isEmpty, reason: 'to $text');
    }
    await probe.pump(3);
    await tester.pumpWidget(price('€1,071', top: 200));
    probe.sample();
    await probe.pump(5);
    expect(probe.takeJumps(), isNotEmpty);
  });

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

  testWidgets('names a flash of one frame, and a place left and taken again', (
    tester,
  ) async {
    final flash = await run(tester, [
      for (final opacity in [0.3, 0.25, 0.2, 1.0, 0.1, 0.05, 0.05])
        _label(0, opacity: opacity),
    ]);
    expect(flash.map((jump) => (jump.frame, jump.value)), [
      (3, 'opacity'),
      (4, 'opacity'),
    ]);
    final away = await run(tester, [
      for (final left in [0.0, 1.0, 2.0, 40.0, 4.0, 5.0, 6.0]) _label(left),
    ]);
    expect(away.map((jump) => (jump.frame, jump.value)), [
      (3, 'left'),
      (3, 'right'),
      (4, 'left'),
      (4, 'right'),
    ]);
  });

  testWidgets('leaves alone what comes under a page all but opaque, and names '
      'it under one that is not', (tester) async {
    Widget pages(double opacity, {required bool below}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (below) const Align(child: Text('below')),
          Opacity(
            key: const ValueKey('page'),
            opacity: opacity,
            child: const ColoredBox(color: Color(0xFFFFFFFF)),
          ),
        ],
      ),
    );
    for (final (opacity, seen) in [(0.95, false), (0.5, true)]) {
      expect(
        (await run(tester, [
          for (var i = 0; i < 8; i++) pages(opacity, below: i > 3),
        ])).map((jump) => jump.value),
        [if (seen) 'appears'],
      );
    }
  });

  testWidgets('leaves alone what moves under a page all but opaque, and names '
      'it under one that is not', (tester) async {
    Widget pages(double opacity, {required double left}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(left: left, top: 0, child: const Text('below')),
          Opacity(
            opacity: opacity,
            child: const ColoredBox(color: Color(0xFFFFFFFF)),
          ),
        ],
      ),
    );
    for (final (opacity, seen) in [(0.95, false), (0.5, true)]) {
      expect(
        (await run(tester, [
          for (var i = 0; i < 8; i++) pages(opacity, left: i > 3 ? 40 : 0),
        ])).map((jump) => jump.value),
        [
          if (seen) ...['left', 'right'],
        ],
      );
    }
  });

  testWidgets('leaves alone a spring that sets off within a long frame, and '
      'names what jumps in one', (tester) async {
    Future<Iterable<String>> way(List<double> course) async {
      final probe = GlassContinuityProbe(tester);
      for (final (i, left) in course.indexed) {
        final step = i == 4 ? const Duration(milliseconds: 100) : glassPumpStep;
        await tester.pumpWidget(_label(left), duration: step);
        probe.sample(step: step);
      }
      return {for (final jump in probe.takeJumps()) jump.value};
    }

    // A page below as another comes over it, in 100 ms and as each 16 of them
    // would have it.
    expect(await way([120, 120, 120, 120, 25, 19, 14, 11]), isEmpty);
    expect(await way([120, 120, 120, 120, 25, 24, 23, 22]), {'left', 'right'});
  });

  testWidgets('leaves alone a fade that a long frame brings most of the way, '
      'and names what stands there at once after it', (tester) async {
    for (final (first, cut) in [(0.85, false), (1.0, true)]) {
      final probe = GlassContinuityProbe(tester);
      for (final at in [null, null, null, first, 0.95, 1.0, 1.0]) {
        final step = glassPumpStep * (at == first ? 6 : 1);
        await tester.pumpWidget(
          at == null ? const SizedBox() : _label(0, opacity: cut ? 1 : at),
          duration: step,
        );
        probe.sample(step: step);
      }
      expect(probe.takeJumps().map((jump) => jump.value), [
        if (cut) 'appears',
      ]);
    }
  });

  testWidgets(
    'leaves alone a fade that ends within a long frame or a far step of a '
    'finger, and names what goes in one before it set off',
    (tester) async {
      for (final (opacity, long, gone) in [
        (0.9, true, false),
        (1.0, true, true),
        (0.85, false, false),
        (1.0, false, true),
      ]) {
        final probe = GlassContinuityProbe(tester);
        for (final at in [1.0, 1.0, opacity, null, null, null]) {
          final step = glassPumpStep * (at == null && long ? 6 : 1);
          await tester.pumpWidget(
            at == null ? const SizedBox() : _label(0, opacity: at),
            duration: step,
          );
          probe.sample(step: step, driven: at == null && !long ? 12 : 0);
        }
        expect(probe.takeJumps().map((jump) => jump.value), [
          if (gone) 'vanishes',
        ]);
      }
      // All but its end: a field that folds away under the finger.
      for (final (opacity, driven, named) in [
        (0.85, 12.0, false),
        (1.0, 12.0, true),
        (0.85, 0.0, true),
      ]) {
        final probe = GlassContinuityProbe(tester);
        for (final (i, at) in [1.0, 1.0, opacity, 0.02, 0.0, 0.0].indexed) {
          await tester.pumpWidget(
            _label(0, opacity: at),
            duration: glassPumpStep,
          );
          probe.sample(driven: i > 1 ? driven : 0);
        }
        expect(probe.takeJumps().map((jump) => jump.value), [
          if (named) 'opacity',
        ]);
      }
    },
  );

  testWidgets('a path that is the same outline of other curves stands still', (
    tester,
  ) async {
    // Curves with their control points far outside, then the outline cut into
    // sides, as a shape on its way into another one is.
    final curves = Path()
      ..moveTo(100, 200)
      ..cubicTo(-60, 100, 20, -40, 100, 40)
      ..cubicTo(180, -40, 260, 100, 100, 200)
      ..close();
    final contour = curves.computeMetrics().single;
    final sides = Path()
      ..addPolygon([
        for (var i = 0; i < 300; i++)
          contour.getTangentForOffset(contour.length * i / 300)!.position,
      ], true);
    expect(
      (curves.getBounds().width - sides.getBounds().width).abs(),
      greaterThan(100),
    );
    expect(
      await run(tester, [
        for (final path in [curves, curves, curves, sides, sides, sides])
          CustomPaint(painter: _Filled(path)),
      ]),
      isEmpty,
    );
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

    // Taken in two parts, the frames before the second still tell the speed.
    Future<Set<(int, String)>> taken(
      List<double> first,
      List<double> then,
    ) async {
      final probe = GlassContinuityProbe(tester);
      for (final part in [first, then]) {
        for (final at in part) {
          await tester.pumpWidget(cut(at), duration: glassPumpStep);
          probe.sample();
        }
        if (part == first) expect(probe.takeJumps(), isEmpty);
      }
      return {
        for (final jump in probe.takeJumps()) (jump.frame, jump.value),
      };
    }

    expect(
      await taken([500, 500, 480, 435, 375], [305, 245, 200, 180, 175]),
      isEmpty,
    );
    expect(await taken([500, 498, 496], [220, 218, 216, 216]), {(3, 'reveal')});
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

    // A button that grows under a row, of which a clip leaves two points beside
    // where it was in place of the row that hid it.
    Widget button(double at, {required bool hidden}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRect(
              clipper: _Above(at),
              child: Stack(
                children: [
                  Positioned(
                    top: at == 500 ? 100 : 97,
                    left: 0,
                    width: 60,
                    height: at == 500 ? 60 : 66,
                    child: const ColoredBox(color: Color(0xFF202020)),
                  ),
                ],
              ),
            ),
          ),
          if (hidden)
            const Positioned(
              top: 99,
              left: 0,
              width: 300,
              height: 400,
              child: ColoredBox(color: Color(0xFFE0E0E0)),
            ),
        ],
      ),
    );
    for (final hidden in [true, false]) {
      final jumps = await run(tester, [
        for (final at in [500.0, 500.0, 500.0, 99.0, 99.0, 99.0])
          button(at, hidden: hidden),
      ]);
      expect(
        jumps.map((jump) => (jump.frame, jump.value)),
        hidden ? isEmpty : [(3, 'reveal')],
      );
    }

    // A row that a list moves, whose ground opens as another comes over it.
    Widget row(int frame, {required bool hidden}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned(
            top: 200 - 8.0 * frame,
            width: frame < 3 ? 13 : 300,
            height: 53,
            child: const ClipRect(
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: 300,
                maxWidth: 300,
                child: ColoredBox(color: Color(0xFF202020)),
              ),
            ),
          ),
          if (hidden && frame >= 3)
            Positioned(
              top: 200 - 8.0 * frame,
              left: 12,
              width: 300,
              height: 53,
              child: const ColoredBox(color: Color(0xFFE0E0E0)),
            ),
        ],
      ),
    );
    for (final hidden in [true, false]) {
      final jumps = await run(tester, [
        for (var i = 0; i < 6; i++) row(i, hidden: hidden),
      ]);
      expect(
        jumps.where((jump) => jump.value == 'reveal').map((jump) => jump.frame),
        hidden ? isEmpty : [3],
      );
    }
  });

  testWidgets('leaves alone a label that goes from under two rows that hide it '
      'between them, and names one that a row leaves in sight', (tester) async {
    Widget at({required bool label, required int rows}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          if (label) const Positioned(top: 13, child: Text('label')),
          for (var row = 0; row < rows; row++)
            Positioned(
              top: 20.0 * row,
              child: const ColoredBox(
                color: Color(0xFFFFFFFF),
                child: SizedBox(width: 200, height: 20),
              ),
            ),
        ],
      ),
    );
    for (final (rows, named) in [
      (2, const <(int, String)>[]),
      (1, const [(3, 'vanishes')]),
    ]) {
      final jumps = await run(tester, [
        for (var i = 0; i < 6; i++) at(label: i < 3, rows: rows),
      ]);
      expect(jumps.map((jump) => (jump.frame, jump.value)), named);
    }
  });

  testWidgets('leaves alone what jumps under the keyboard and what one '
      'uncovers, and names what jumps over it', (tester) async {
    Widget at(double top) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [Positioned(top: top, child: const Text('label'))],
      ),
    );
    addTearDown(tester.view.resetViewInsets);
    tester.setGlassKeyboardInset(300);
    const gone = SizedBox();
    // The window is 600 points high.
    expect(
      await run(tester, [
        for (final top in [310.0, 310.0, 310.0, 450.0, 450.0, 450.0]) at(top),
        gone,
        gone,
        at(400),
        at(400),
      ]),
      isEmpty,
    );
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    tester.setGlassKeyboardInset(0);
    await probe.pump(3);
    expect(probe.takeJumps(), isEmpty);
    // The keyboard goes 30 points in a frame, and the label with it or further.
    for (final by in [22.0, 60.0]) {
      final probe = GlassContinuityProbe(tester);
      for (var i = 0; i < 6; i++) {
        tester.setGlassKeyboardInset(i < 3 ? 100 : 70);
        await tester.pumpWidget(
          at(i < 3 ? 10 : 10 + by),
          duration: glassPumpStep,
        );
        probe.sample();
      }
      expect(
        probe.takeJumps().map((jump) => jump.value),
        by == 22 ? isEmpty : ['top', 'bottom'],
      );
    }
    tester.setGlassKeyboardInset(300);
    expect(
      (await run(tester, [
        for (final top in [10.0, 10.0, 10.0, 150.0, 150.0, 150.0]) at(top),
        gone,
        gone,
      ])).map((jump) => (jump.frame, jump.value)),
      [(3, 'top'), (3, 'bottom'), (6, 'vanishes')],
    );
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

  testWidgets(
    'leaves alone the glass of an island that starts out whole in its '
    "neighbour's, and names one that is there at once beside it",
    (
      tester,
    ) async {
      final two = ValueNotifier(false);
      addTearDown(two.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassContainer(
            spacing: 40,
            child: Align(
              alignment: Alignment.topLeft,
              child: ValueListenableBuilder(
                valueListenable: two,
                builder: (context, two, _) => Row(
                  spacing: 12,
                  children: [
                    for (final id in ['one', if (two) 'two'])
                      GlassIsland(
                        key: ValueKey(id),
                        id: id,
                        child: const SizedBox(width: 90, height: 60),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final probe = GlassContinuityProbe(tester);
      await probe.pump(3);
      withGlassContainerAnimation(() => two.value = true);
      await probe.pump(60);
      expect(probe.takeJumps(), isEmpty);
      withGlassContainerAnimation(() => two.value = false);
      await probe.pump(80);
      expect(probe.takeJumps(), isEmpty);
      withoutAnimation(() => two.value = true);
      await probe.pump(10);
      final jumps = probe.takeJumps();
      expect(jumps.map((jump) => jump.value).toSet(), {'appears'});
      expect(jumps.first.widget, contains('GlassIsland'));
    },
  );

  testWidgets(
    'leaves alone what the next page shows in an item of its bar, and '
    'names what goes from one at once',
    (tester) async {
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      Widget page(String name, Widget look) => GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: Text(name),
          trailing: [
            GlassBarItem.custom(key: const ValueKey('item'), child: look),
          ],
        ),
        child: const SizedBox.expand(),
      );
      await tester.pumpWidget(
        GlassTestApp(home: page('One', const Text('Edit'))),
      );
      await tester.settleMotion();
      final probe = GlassContinuityProbe(tester);
      await probe.pump(3);
      unawaited(
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .push(
              GlassPageRoute<void>(
                builder: (_) => page(
                  'Two',
                  ValueListenableBuilder(
                    valueListenable: shown,
                    builder: (context, shown, _) => SizedBox(
                      width: 90,
                      child: shown ? const Text('Done') : null,
                    ),
                  ),
                ),
              ),
            ),
      );
      await probe.pump(90);
      expect(find.text('Done'), findsOneWidget);
      expect(probe.takeJumps(), isEmpty);
      shown.value = false;
      await probe.pump(3);
      final jump = probe.takeJumps().single;
      expect(jump.value, 'vanishes');
      expect(jump.widget, startsWith('"Done"'));
    },
  );

  for (final (name, why, open, jumps) in [
    ('leaves alone', 'as the menu of one had their glass', true, isEmpty),
    ('names', 'with no menu open', false, ['appears', 'appears']),
  ]) {
    testWidgets(
      '$name what the next page shows in two items of a bar that showed '
      'nothing $why',
      (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        Widget look(Color? color) => SizedBox.square(
          dimension: 20,
          child: color == null ? null : ColoredBox(color: color),
        );
        Widget page(Color? one, Color? other) => GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            trailing: [
              for (final (i, color) in [one, other].indexed)
                GlassBarItem(
                  key: ValueKey(i),
                  icon: look(color),
                  semanticLabel: 'Item $i',
                  menuChildren: const [GlassMenuItem(title: 'Entry')],
                ),
            ],
          ),
          child: const SizedBox.expand(),
        );
        const red = Color(0xFFCC0000);
        const blue = Color(0xFF0000CC);
        await tester.pumpWidget(
          GlassTestApp(home: open ? page(red, blue) : page(null, null)),
        );
        await tester.settleMotion();
        final probe = GlassContinuityProbe(tester)
          // The menu goes with its page.
          ..cuts = (jump) =>
              jump.value == 'vanishes' && jump.widget.contains('GlassMenuRow');
        await probe.pump(3);
        if (open) {
          await tester.tap(find.bySemanticsLabel('Item 0'));
          await probe.pump(60);
          expect(find.text('Entry'), findsOneWidget);
        }
        unawaited(
          tester
              .state<NavigatorState>(find.byType(Navigator))
              .push(
                GlassPageRoute<void>(
                  builder: (_) =>
                      page(const Color(0xFF00CC00), const Color(0xFFCCCC00)),
                ),
              ),
        );
        await probe.pump(90);
        expect(find.text('Entry'), findsNothing);
        expect([for (final jump in probe.takeJumps()) jump.value], jumps);
      },
    );
  }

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

  testWidgets('leaves alone a body that parts in two side by side, and names '
      'one that comes beside it', (tester) async {
    Widget boxes(List<(Object, Rect)> boxes, {double alpha = 0.5}) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              for (final (key, rect) in boxes)
                Positioned.fromRect(
                  key: ValueKey(key),
                  rect: rect,
                  child: ColoredBox(
                    color: const Color(0xFF204060).withValues(alpha: alpha),
                  ),
                ),
            ],
          ),
        );
    const whole = Rect.fromLTRB(0, 0, 60, 66);
    const first = Rect.fromLTRB(0, 0, 60, 54);
    const second = Rect.fromLTRB(0, 54, 60, 68);
    Future<Iterable<String>> way(Rect came) async => [
      for (final jump in await run(tester, [
        for (var i = 0; i < 3; i++) boxes(const [('a', whole)]),
        for (var i = 0; i < 3; i++) boxes([('a', first), ('b', came)]),
      ]))
        jump.value,
    ];
    expect(await way(second), isEmpty);
    // On its way across, 40 points a frame, into two that go on.
    Future<Iterable<String>> moving({required double apart}) async => [
      for (final jump in await run(tester, [
        for (var i = 0; i < 3; i++)
          boxes([('a', whole.shift(Offset(40.0 * i, 0)))]),
        for (var i = 3; i < 6; i++)
          boxes([
            ('b', first.shift(Offset(40.0 * i, 0))),
            ('c', second.shift(Offset(40.0 * i + apart, 0))),
          ]),
      ]))
        jump.value,
    ];
    expect(await moving(apart: 0), isEmpty);
    expect(await moving(apart: 100), contains('appears'));
    // Growing by 7 points a frame at one end and 4 at the other, into two that
    // go on.
    Future<Iterable<String>> growing({required double by}) async => [
      for (final jump in await run(tester, [
        for (final rect in const [
          Rect.fromLTWH(71, 63, 60, 48),
          Rect.fromLTWH(69.4, 62.8, 62.6, 48.4),
          Rect.fromLTWH(65.2, 62.3, 69.8, 49.3),
          Rect.fromLTWH(58.7, 61.6, 80.3, 50.7),
        ])
          boxes([('a', rect)]),
        for (final (one, other) in const [
          (
            Rect.fromLTWH(50.9, 60.9, 75.1, 52.3),
            Rect.fromLTWH(126, 60.9, 17.9, 52.3),
          ),
          (
            Rect.fromLTWH(50.2, 60.9, 75.7, 52.2),
            Rect.fromLTWH(126.1, 60.9, 18.7, 52.2),
          ),
          (
            Rect.fromLTWH(48.3, 61, 77.4, 52),
            Rect.fromLTWH(126.3, 61, 20.7, 52),
          ),
        ])
          boxes([('b', one), ('c', other.shift(Offset(by, 0)))]),
      ]))
        jump.value,
    ];
    expect(await growing(by: 0), isEmpty);
    expect(await growing(by: 80), contains('appears'));
    // On its way in, by 0.08 a frame, into two that go on.
    Future<Iterable<String>> fading({required double by}) async => [
      for (final jump in await run(tester, [
        for (var i = 0; i < 3; i++)
          boxes(const [('a', whole)], alpha: 0.2 + 0.08 * i),
        for (var i = 3; i < 6; i++)
          boxes(const [
            ('b', first),
            ('c', second),
          ], alpha: 0.2 + 0.08 * i + by),
      ]))
        jump.value,
    ];
    expect(await fading(by: 0), isEmpty);
    expect(await fading(by: 0.2), contains('appears'));
    // The body gave up 12 points of its height to nothing.
    expect(await way(second.shift(const Offset(0, 40))), {
      'appears',
      'bottom',
    });
  });

  testWidgets('leaves alone what one object draws twice for a while, and names '
      'it where the second lies elsewhere', (tester) async {
    Widget glyph(List<(double, double)> draws) => Directionality(
      textDirection: TextDirection.ltr,
      child: CustomPaint(size: const Size(400, 40), painter: _Glyphs(draws)),
    );
    Future<Iterable<String>> walk(double second) async => (await run(tester, [
      for (var i = 0; i < 3; i++) glyph(const [(100, 1)]),
      glyph([(100, 0.5), (second, 1)]),
      glyph([(second - 5, 1)]),
      glyph([(second - 10, 1)]),
      glyph([(second - 15, 1)]),
    ])).map((jump) => jump.value);
    expect(await walk(95), isEmpty);
    expect(await walk(300), isNotEmpty);
  });

  testWidgets('leaves alone a row that enters the band of its wheel, and names '
      'one that lights up in it', (tester) async {
    final wheel = FixedExtentScrollController();
    addTearDown(wheel.dispose);
    final dim = ValueNotifier(0.45);
    addTearDown(dim.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            height: 200,
            child: ValueListenableBuilder(
              valueListenable: dim,
              builder: (_, dim, _) => ListWheelScrollView(
                controller: wheel,
                itemExtent: 32,
                useMagnifier: true,
                magnification: 1.12,
                overAndUnderCenterOpacity: dim,
                children: [for (var i = 0; i < 9; i++) Text('row $i')],
              ),
            ),
          ),
        ),
      ),
    );
    final probe = GlassContinuityProbe(tester);
    Iterable<GlassJump> lit() =>
        probe.takeJumps().where((jump) => jump.value == 'opacity');
    await probe.pump(3);
    for (var i = 0; i < 40; i++) {
      wheel.jumpTo(wheel.offset + 2);
      await probe.pump(1);
    }
    expect(lit(), isEmpty);
    dim.value = 1;
    await probe.pump(3);
    expect(lit(), isNotEmpty);
  });

  testWidgets('follows each image an object draws, and names a jump of one', (
    tester,
  ) async {
    Image image(int width) {
      final recorder = PictureRecorder();
      Canvas(recorder).drawPaint(Paint());
      final picture = recorder.endRecording();
      addTearDown(picture.dispose);
      final image = picture.toImageSync(width, 20);
      addTearDown(image.dispose);
      return image;
    }

    final (going, staying) = (image(20), image(21));
    Widget images(double? opacity, double left) => Center(
      child: CustomPaint(
        size: const Size(300, 100),
        painter: _Images([
          if (opacity != null) (going, 100, opacity),
          (staying, left, 1),
        ]),
      ),
    );
    Future<Iterable<String>> way(List<double> lefts) async => [
      for (final jump in await run(tester, [
        for (final (i, left) in lefts.indexed)
          images(i < 3 ? 0.06 - 0.02 * i : null, left),
      ]))
        jump.value,
    ];
    // Where the other one was as it went.
    expect(await way([118, 114, 110, 105, 100, 96]), isEmpty);
    expect(await way([118, 118, 118, 58, 58, 58]), {'left', 'right'});
  });

  testWidgets('leaves alone a look that dissolves from an image of the one '
      'before it, turned back on its way too, and names one that goes at '
      'once', (tester) async {
    Image image() {
      final recorder = PictureRecorder();
      Canvas(recorder).drawPaint(Paint());
      final picture = recorder.endRecording();
      addTearDown(picture.dispose);
      final image = picture.toImageSync(80, 20);
      addTearDown(image.dispose);
      return image;
    }

    final (first, second) = (image(), image());
    Widget look(double opacity, {Image? over, double left = 0}) => Align(
      alignment: Alignment.topLeft,
      child: CustomPaint(
        foregroundPainter: _Images([
          if (over != null) (over, left, 1 - opacity),
        ]),
        child: _label(0, opacity: opacity),
      ),
    );
    Future<Iterable<String>> way(List<Widget> frames) async => [
      for (final jump in await run(tester, [
        for (var i = 0; i < 3; i++) look(1),
        ...frames,
      ]))
        jump.value,
    ];
    final goes = [
      for (var i = 0; i < 6; i++) look(0.05 + 0.1 * i, over: first),
    ];
    expect(await way(goes), isEmpty);
    expect(
      await way([
        ...goes,
        for (var i = 0; i < 6; i++) look(0.05 + 0.1 * i, over: second),
      ]),
      isEmpty,
    );
    expect(await way([for (var i = 0; i < 6; i++) look(0.05 + 0.1 * i)]), [
      'opacity',
    ]);
    expect(
      await way([
        for (var i = 0; i < 6; i++)
          look(0.05 + 0.1 * i, over: first, left: 200),
      ]),
      contains('opacity'),
    );
  });

  testWidgets('leaves alone what an island that turns to leave shows at its '
      'full strength, and names what it loses', (tester) async {
    final recorder = PictureRecorder();
    Canvas(recorder).drawPaint(Paint());
    final picture = recorder.endRecording();
    addTearDown(picture.dispose);
    final image = picture.toImageSync(80, 20);
    addTearDown(image.dispose);
    Widget leaves(double opacity) => Align(
      alignment: Alignment.topLeft,
      child: _Bodies(
        child: CustomPaint(
          size: const Size(80, 20),
          painter: _Images([(image, 0, opacity)]),
        ),
      ),
    );
    Future<Iterable<String>> way(double opacity) async => [
      for (final jump in await run(tester, [
        for (final opacity in [0.5, 0.6, 0.7]) _label(0, opacity: opacity),
        for (var i = 0; i < 3; i++) leaves(opacity),
      ]))
        jump.value,
    ];
    expect(await way(1), isEmpty);
    expect(await way(0.2), ['vanishes']);
  });

  testWidgets('follows a wide body that another object draws on, and names a '
      'jump of it', (tester) async {
    Widget body(Object owner, double left) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned(
            key: ValueKey(owner),
            left: left,
            child: const ColoredBox(
              color: Color(0x80204060),
              child: SizedBox(width: 400, height: 48),
            ),
          ),
        ],
      ),
    );
    Future<Iterable<String>> way(double to) async => [
      for (final jump in await run(tester, [
        for (var i = 0; i < 3; i++) body('a', 0),
        for (var i = 0; i < 3; i++) body('b', to),
      ]))
        jump.value,
    ];
    expect(await way(9), isNot(contains('appears')));
    expect(await way(80), contains('appears'));
  });

  testWidgets(
    'leaves alone a body that is gone in another as a third comes out '
    'of that, and names one that jumps, in it, beside it and alone',
    (
      tester,
    ) async {
      Widget frame(Object owner, double left, double side, Rect? neighbour) =>
          Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: [
                for (final (key, rect) in [
                  if (neighbour != null) ('neighbour', neighbour),
                  (owner, Rect.fromLTWH(left, 25 - side / 2, side, side)),
                ])
                  Positioned.fromRect(
                    key: ValueKey(key),
                    rect: rect,
                    child: const ColoredBox(color: Color(0xEB2B2B2E)),
                  ),
              ],
            ),
          );
      Future<Iterable<String>> way(
        Rect? neighbour, {
        required Object goesOnAs,
      }) async => [
        for (final jump in await run(tester, [
          for (final side in [18.0, 16.0, 14.0, 12.0])
            frame('one', 106, side, neighbour),
          for (final side in [12.0, 13.0, 14.0, 15.0])
            frame(goesOnAs, 98, side, neighbour),
        ]))
          jump.value,
      ];
      const around = Rect.fromLTWH(80, 0, 70, 50);
      const beside = Rect.fromLTWH(126, 0, 70, 50);
      expect(await way(around, goesOnAs: 'other'), isEmpty);
      for (final (neighbour, goesOnAs) in [
        (around, 'one'),
        (beside, 'one'),
        (beside, 'other'),
        (null, 'one'),
        (null, 'other'),
      ]) {
        expect(
          await way(neighbour, goesOnAs: goesOnAs),
          ['left', 'right'],
          reason: '$goesOnAs, neighbour $neighbour',
        );
      }
    },
  );

  testWidgets('follows content into the image of it that was drawn unseen, and '
      'names one that shows elsewhere', (tester) async {
    final recorder = PictureRecorder();
    Canvas(recorder).drawRect(
      const Rect.fromLTWH(0, 0, 20, 20),
      Paint()..color = const Color(0xFF305070),
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(20, 20);
    addTearDown(() {
      image.dispose();
      picture.dispose();
    });
    Widget frame({required double shown, double left = 0}) => Directionality(
      textDirection: TextDirection.ltr,
      child: CustomPaint(
        key: const ValueKey('item'),
        painter: _ItemPainter(image, shown: shown, left: left),
        child: Center(
          child: shown == 0
              ? const ColoredBox(
                  color: Color(0xFF305070),
                  child: SizedBox.square(dimension: 20),
                )
              : null,
        ),
      ),
    );
    Future<Iterable<String>> way(double left) async => [
      for (final jump in await run(tester, [
        for (var i = 0; i < 3; i++) frame(shown: 0, left: left),
        for (var i = 0; i < 3; i++) frame(shown: 1, left: left),
      ]))
        jump.value,
    ];
    expect(await way(0), isEmpty);
    expect(await way(200), isNotEmpty);
  });

  testWidgets('follows a body that another object draws on as what lies on it '
      'sets off with it', (tester) async {
    Widget frame(Object owner, double body, double mark) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned(
            key: ValueKey(owner),
            left: body,
            child: const ColoredBox(
              color: Color(0x80204060),
              child: SizedBox(width: 96, height: 44),
            ),
          ),
          Positioned(
            key: const ValueKey('mark'),
            left: 12 + mark,
            top: 12,
            child: const ColoredBox(
              color: Color(0xffffffff),
              child: SizedBox(width: 20, height: 20),
            ),
          ),
        ],
      ),
    );
    Future<Iterable<String>> way({required bool along}) async => [
      for (final jump in await run(tester, [
        for (var i = 0; i < 3; i++) frame('a', 200, 200),
        for (final by in [11.0, 25.0, 38.0, 50.0])
          frame('b', 200 - by, along ? 200 - by : 200),
      ]))
        jump.value,
    ];
    expect(await way(along: true), isNot(contains('appears')));
    expect(await way(along: false), contains('appears'));
  });

  testWidgets('follows a body that another object draws on as its tint mixes, '
      'and names one of another color', (tester) async {
    Widget body(Object owner, double left, double red) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned(
            key: ValueKey(owner),
            left: left,
            child: ColoredBox(
              color: Color.from(alpha: 0.5, red: red, green: 0.5, blue: 0),
              child: const SizedBox(width: 90, height: 40),
            ),
          ),
        ],
      ),
    );
    Future<Iterable<String>> way(double to) async => [
      for (final jump in await run(tester, [
        for (var i = 0; i < 4; i++) body('a', i * 3, 0.9 - 0.1 * i),
        for (var i = 4; i < 8; i++) body('b', i * 3, to - 0.1 * (i - 4)),
      ]))
        jump.value,
    ];
    expect(await way(0.5), isEmpty);
    expect(await way(0.3), containsAll(['appears', 'vanishes']));
  });

  testWidgets('follows a body whose content came back from an image as another '
      'object draws it on, and names a jump of it', (tester) async {
    final recorder = PictureRecorder();
    Canvas(recorder).drawPaint(Paint());
    final picture = recorder.endRecording();
    addTearDown(picture.dispose);
    final image = picture.toImageSync(40, 20);
    addTearDown(image.dispose);
    Widget body(int i, {double off = 0}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned(
            key: ValueKey(i < 5),
            left: 4.0 * i + (i < 5 ? 0 : off),
            child: SizedBox(
              width: 100,
              height: 40,
              child: ColoredBox(
                color: const Color(0xE0204060),
                child: Center(
                  child: i < 4 ? RawImage(image: image) : const Text('ab'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    Future<Iterable<String>> way(double off) async => [
      for (final jump in await run(tester, [
        for (var i = 0; i < 9; i++) body(i, off: off),
      ]))
        if (jump.widget.startsWith('fill')) jump.value,
    ];
    expect(await way(0), isEmpty);
    expect(await way(120), containsAll(['appears', 'vanishes']));
  });

  testWidgets('follows a glyph of two strokes that another object draws on, '
      'and names a stroke that goes', (tester) async {
    // A search field's icon: a ring, and its handle beside it.
    const ring = Rect.fromLTWH(40, 40, 12, 12);
    const handle = Rect.fromLTWH(49, 49, 6, 6);
    Widget icon(Object owner, List<Rect> strokes) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        key: ValueKey(owner),
        children: [
          for (final stroke in strokes)
            Positioned.fromRect(
              rect: stroke,
              child: const ColoredBox(color: Color(0xFF204060)),
            ),
        ],
      ),
    );
    Future<Iterable<String>> way(List<Rect> to) async => [
      for (final jump in await run(tester, [
        for (var i = 0; i < 3; i++) icon('a', const [ring, handle]),
        for (var i = 0; i < 3; i++) icon('b', to),
      ]))
        jump.value,
    ];
    const by = Offset(0.3, 0);
    expect(await way([ring.shift(by), handle.shift(by)]), isEmpty);
    expect(await way([ring.shift(by)]), contains('vanishes'));

    // On its way and growing, a long frame on.
    const course = [
      (Rect.fromLTWH(47.9, 14.6, 11, 11), Rect.fromLTWH(56.4, 23.2, 6, 6.3)),
      (
        Rect.fromLTWH(47.2, 14.6, 11.1, 11.1),
        Rect.fromLTWH(55.8, 23.2, 6.1, 6.4),
      ),
      (
        Rect.fromLTWH(46.3, 14.5, 11.2, 11.2),
        Rect.fromLTWH(55, 23.2, 6.2, 6.5),
      ),
      (
        Rect.fromLTWH(42.9, 14.2, 11.6, 11.6),
        Rect.fromLTWH(51.9, 23.2, 6.4, 6.7),
      ),
      (
        Rect.fromLTWH(41.9, 14.5, 11.6, 11.6),
        Rect.fromLTWH(50.9, 23.5, 6.4, 6.7),
      ),
      (
        Rect.fromLTWH(39.9, 14.8, 11.6, 11.6),
        Rect.fromLTWH(48.9, 23.8, 6.4, 6.7),
      ),
    ];
    Future<Iterable<String>> on({required bool handled}) async {
      final probe = GlassContinuityProbe(tester);
      for (final (i, (ring, handle)) in course.indexed) {
        final step = i == 3 ? const Duration(milliseconds: 100) : glassPumpStep;
        await tester.pumpWidget(
          CustomPaint(
            key: ValueKey(i < 3),
            size: const Size(100, 100),
            painter: _Strokes([ring, if (handled || i < 3) handle]),
          ),
          duration: step,
        );
        probe.sample(step: step);
      }
      return [for (final jump in probe.takeJumps()) jump.value];
    }

    expect(await on(handled: true), isEmpty);
    expect(await on(handled: false), contains('vanishes'));
  });

  testWidgets('takes no line for the unseen one that passed there, and names '
      'one that comes', (tester) async {
    Widget lines({double? passes, double? stands}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          for (final (name, top, alpha) in [
            ('passes', passes, 0.0),
            ('stands', stands, 0.5),
          ])
            if (top != null)
              Positioned(
                key: ValueKey(name),
                top: top,
                width: 300,
                height: 30,
                child: ColoredBox(
                  color: const Color(0xFF545458).withValues(alpha: alpha),
                ),
              ),
        ],
      ),
    );
    final jumps = await run(tester, [
      for (final passes in [100.0, 104.0, 108.0]) lines(passes: passes),
      for (var i = 0; i < 3; i++) lines(stands: 112),
    ]);
    expect(jumps.map((jump) => (jump.frame, jump.value)), [(3, 'appears')]);
  });

  testWidgets('leaves alone a text that fades into itself in another look, and '
      'names one that fades by itself', (tester) async {
    Widget texts(double bold, double regular, {double top = 0}) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              for (final (opacity, weight) in [
                (bold, FontWeight.w600),
                (regular, FontWeight.w400),
              ])
                if (opacity > 0)
                  Positioned(
                    key: ValueKey(weight),
                    top: top,
                    child: Opacity(
                      opacity: opacity,
                      child: Text(
                        'label',
                        style: TextStyle(fontWeight: weight),
                      ),
                    ),
                  ),
            ],
          ),
        );
    Future<Iterable<String>> way(double bold, double regular) async => [
      for (final jump in await run(tester, [
        for (var i = 0; i < 3; i++) texts(1, 0),
        for (var i = 0; i < 3; i++) texts(bold, regular),
      ]))
        jump.value,
    ];
    expect(await way(0.5, 0.5), isEmpty);
    expect(await way(0, 1), isEmpty);
    expect(await way(0.5, 0), contains('opacity'));
    expect(await way(0, 0), contains('vanishes'));
    // On their way, 26 points a frame.
    Future<Iterable<String>> moving(double regular) async => [
      for (final jump in await run(tester, [
        for (var i = 0; i < 3; i++) texts(0.99, 0.01, top: 26.0 * i),
        for (var i = 3; i < 6; i++) texts(0, regular, top: 26.0 * i),
      ]))
        jump.value,
    ];
    expect(await moving(1), isEmpty);
    expect(await moving(0.2), contains('vanishes'));
  });

  testWidgets('leaves a shadow to what casts it', (tester) async {
    Widget card({required bool there, required bool lit}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: there
            ? PhysicalModel(
                color: const Color(0xFF204060),
                elevation: lit ? 8 : 0,
                child: const SizedBox.square(dimension: 60),
              )
            : null,
      ),
    );
    Future<Iterable<String>> way({
      required bool there,
      required bool lit,
    }) async => [
      for (final jump in await run(tester, [
        for (var i = 0; i < 3; i++) card(there: true, lit: true),
        for (var i = 0; i < 3; i++) card(there: there, lit: lit),
      ]))
        '${jump.widget.split(' ').first} ${jump.value}',
    ];
    expect(await way(there: true, lit: false), isEmpty);
    expect(await way(there: false, lit: false), ['fill vanishes']);
  });

  testWidgets('names a fade no longer than its first step, and not one that a '
      'long frame takes further', (tester) async {
    Future<Iterable<String>> way(Duration first) async {
      final probe = GlassContinuityProbe(tester);
      for (final (i, opacity) in const [0.0, 0.0, 0.7, 0.8, 0.9].indexed) {
        final step = i == 2 ? first : glassPumpStep;
        await tester.pumpWidget(_label(0, opacity: opacity), duration: step);
        probe.sample(step: step);
      }
      return [for (final jump in probe.takeJumps()) jump.value];
    }

    Future<Iterable<String>> goes(Duration last) async {
      final probe = GlassContinuityProbe(tester);
      for (final (i, opacity) in const [1.0, 0.89, 0.75, 0.0, 0.0].indexed) {
        final step = i == 3 ? last : glassPumpStep;
        await tester.pumpWidget(
          opacity == 0 ? const SizedBox() : _label(0, opacity: opacity),
          duration: step,
        );
        probe.sample(step: step);
      }
      return [for (final jump in probe.takeJumps()) jump.value];
    }

    expect(await way(glassPumpStep), ['appears']);
    expect(await way(const Duration(milliseconds: 100)), isEmpty);
    // The rest of it in the frame after.
    Future<Iterable<String>> comes(Duration first) async {
      final probe = GlassContinuityProbe(tester);
      for (final (i, opacity) in const [0.0, 0.0, 0.7, 1.0, 1.0].indexed) {
        final step = i == 2 ? first : glassPumpStep;
        await tester.pumpWidget(
          opacity == 0 ? const SizedBox() : _label(0, opacity: opacity),
          duration: step,
        );
        probe.sample(step: step);
      }
      return [for (final jump in probe.takeJumps()) jump.value];
    }

    expect(await comes(glassPumpStep), contains('opacity'));
    expect(await comes(const Duration(milliseconds: 100)), isEmpty);
    expect(await goes(glassPumpStep), ['vanishes']);
    expect(await goes(const Duration(milliseconds: 100)), isEmpty);
  });

  testWidgets('names a blur that goes at once and what it leaves in one frame, '
      'not one through which nothing showed yet', (tester) async {
    Widget blurred(double by) => Directionality(
      textDirection: TextDirection.ltr,
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: by, sigmaY: by),
        child: const Text('label'),
      ),
    );
    Future<List<GlassJump>> way(
      List<double> blurs, {
      Duration step = glassPumpStep,
    }) async {
      final probe = GlassContinuityProbe(tester);
      for (final by in blurs) {
        await tester.pumpWidget(blurred(by), duration: step);
        probe.sample(step: step);
      }
      return probe.takeJumps();
    }

    for (final course in [
      [20.0, 20.0, 20.0, 3.0, 3.0, 3.0],
      [75.0, 75.0, 75.0, 0.0, 0.0, 0.0],
    ]) {
      expect((await way(course)).map((jump) => (jump.frame, jump.value)), [
        (3, 'blur'),
      ]);
    }
    expect(
      await way([
        75,
        75,
        75,
        3,
        2,
        1,
      ], step: const Duration(milliseconds: 100)),
      isEmpty,
    );
  });

  testWidgets(
    "leaves alone the strike of a menu that closes, and names a row's "
    'jump in one',
    (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final menu = GlassMenuController();
      final aside = ValueNotifier<double>(0);
      addTearDown(aside.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          builder: (_, child) => ValueListenableBuilder(
            valueListenable: aside,
            builder: (_, aside, _) =>
                Transform.translate(offset: Offset(aside, 0), child: child),
          ),
          home: Align(
            alignment: const Alignment(-0.5, -0.4),
            child: GlassMenuAnchor(
              controller: menu,
              menuChildren: [
                for (var i = 0; i < 7; i++)
                  GlassMenuItem(title: 'Entry $i', onPressed: () {}),
              ],
              builder: (_, menu, _) =>
                  GlassButton(onPressed: menu.open, child: const Text('Menu')),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      for (final (:jumps, :step) in const [
        (jumps: false, step: glassPumpStep),
        (jumps: false, step: Duration(milliseconds: 48)),
        (jumps: true, step: glassPumpStep),
      ]) {
        final probe = GlassContinuityProbe(tester);
        menu.open();
        await probe.pump(18);
        if (!jumps) menu.close();
        await probe.pump(1, step: step);
        await probe.pump(1);
        if (jumps) aside.value = 40;
        await probe.pump(40);
        expect(
          {
            for (final jump in probe.takeJumps())
              if (jump.widget.startsWith('"Entry')) jump.value,
          },
          jumps ? {'left', 'right'} : isEmpty,
        );
        menu.close();
        await tester.settleMotion();
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('leaves alone what slides out over an edge or in over it, and '
      'names what goes on its way or beside the edge', (tester) async {
    Future<Set<String>> course(List<double?> lefts) async => {
      for (final jump in await run(tester, [
        for (final left in lefts)
          if (left == null) const SizedBox() else _label(left),
      ]))
        jump.value,
    };

    expect(await course([540, 580, 620, 660, 700, 740, null, null]), isEmpty);
    expect(await course([null, null, 740, 700, 660, 620, 580, 540]), isEmpty);
    expect(await course([100, 140, 180, 220, 260, 300, null, null]), {
      'vanishes',
    });
    expect(await course([700, 700, 700, 700, null, null]), {'vanishes'});
  });

  testWidgets('leaves alone the row a scroll takes out of view, '
      'and names it where the scroll view jumps', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(
          controller: scroll,
          scrollCacheExtent: const ScrollCacheExtent.pixels(0),
          itemExtent: 40,
          children: [for (var i = 0; i < 60; i++) Text('row $i')],
        ),
      ),
    );
    Future<Set<String>> way(List<double> course) async {
      final probe = GlassContinuityProbe(tester);
      for (final to in course) {
        scroll.jumpTo(to);
        await probe.pump(1);
      }
      return {
        for (final jump in probe.takeJumps())
          if (jump.widget.startsWith('"row 1"')) jump.value,
      };
    }

    expect(await way([0, 0, 0, 17, 95, 168]), isEmpty);
    expect(await way([0, 0, 0, 17, 17, 17]), {'top', 'bottom'});
  });

  testWidgets(
    'leaves alone the copy that stays as the other one goes, and names '
    'one that shows at once',
    (tester) async {
      Widget copies({required double stays, double? goes}) => Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            for (final (key, opacity) in [('stays', stays), ('goes', goes)])
              if (opacity != null)
                Positioned(
                  key: ValueKey(key),
                  left: 40,
                  top: 40,
                  child: CustomPaint(
                    painter: _Glyphs([(0, opacity)]),
                    size: const Size.square(20),
                  ),
                ),
          ],
        ),
      );
      expect(
        await run(tester, [
          copies(stays: 0.02, goes: 0.93),
          copies(stays: 0.01, goes: 0.94),
          copies(stays: 0.95),
          copies(stays: 0.96),
          copies(stays: 0.97),
        ]),
        isEmpty,
      );
      expect(
        await run(tester, [
          for (final at in [0.02, 0.01, 0.95, 0.96, 0.97]) copies(stays: at),
        ]),
        isNotEmpty,
      );
    },
  );

  testWidgets(
    'leaves alone a line that a scroll takes past the edge as it sets '
    'off, and names one that is gone where it stood',
    (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      Widget list({bool line = true}) => Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(
          controller: scroll,
          children: [
            SizedBox(
              height: 4,
              child: line ? const ColoredBox(color: Color(0xFF008800)) : null,
            ),
            const SizedBox(height: 2000),
          ],
        ),
      );
      await tester.pumpWidget(list());
      final probe = GlassContinuityProbe(tester);
      await probe.pump(3);
      scroll.jumpTo(6);
      await probe.pump(1);
      scroll.jumpTo(12);
      await probe.pump(3);
      expect(probe.takeJumps(), isEmpty);
      scroll.jumpTo(0);
      await probe.pump(1, cut: true);
      await probe.pump(3);
      await tester.pumpWidget(list(line: false));
      probe.sample();
      await probe.pump(3);
      expect(probe.takeJumps().single.value, 'vanishes');
    },
  );

  testWidgets(
    'leaves alone the last row of a list that sets off over the edge with it, '
    'and names one that goes from a list that stays',
    (tester) async {
      Widget list(double top, {int rows = 5}) => Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 432 + top,
              height: 168 - top,
              child: ListView(
                itemExtent: 40,
                padding: EdgeInsets.zero,
                children: [for (var i = 0; i < rows; i++) Text('row $i')],
              ),
            ),
          ],
        ),
      );
      expect(
        await run(tester, [
          for (final top in [0.0, 0.0, 0.0, 24.0, 60.0, 96.0, 130.0, 160.0])
            list(top),
        ]),
        isEmpty,
      );
      expect(
        await run(tester, [
          for (final rows in [5, 5, 5, 4, 4, 4]) list(0, rows: rows),
        ]),
        isNotEmpty,
      );
    },
  );

  testWidgets(
    'leaves alone a zoom that rides on a scroll that stands for a frame '
    'as a finger lets go, and names it where the scroll does not',
    (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      Widget page(double top) => Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            ListView(
              controller: scroll,
              children: const [SizedBox(height: 2000)],
            ),
            Positioned(
              top: top,
              child: const _ZoomBox(child: Text('rides')),
            ),
          ],
        ),
      );
      await tester.pumpWidget(page(0));
      Future<List<GlassJump>> way(List<double> offsets) async {
        final probe = GlassContinuityProbe(tester);
        for (final (i, top) in [0.0, 3.6, 7.2, 5.7, 14.9, 16.9].indexed) {
          scroll.jumpTo(offsets[i]);
          await tester.pumpWidget(page(top), duration: glassPumpStep);
          probe.sample();
        }
        return probe.takeJumps();
      }

      expect(await way([0, 6, 12, 12, 22, 24]), isEmpty);
      expect(await way([0, 6, 12, 18, 24, 30]), isNotEmpty);
      expect(await way([0, 0, 0, 0, 0, 0]), isNotEmpty);
    },
  );

  for (final (what, route)
      in <
        (
          String,
          Route<void> Function(BuildContext context, MotionSource source),
        )
      >[
        (
          'page',
          (context, source) => GlassPageRoute<void>(
            source: source,
            builder: (_) => const _Zoomed(),
          ),
        ),
        (
          'sheet',
          (context, source) => glassSheetRoute<void>(
            context: context,
            source: source,
            builder: (_) => const _Zoomed(),
          ),
        ),
      ]) {
    testWidgets('leaves alone a $what that is gone as it is opened again on '
        'its way back, and as it lands where nothing shows its source, and '
        'names one that goes on its way', (tester) async {
      final (source, shown) = (MotionSource(), ValueNotifier(true));
      addTearDown(shown.dispose);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          home: Center(
            child: ValueListenableBuilder(
              valueListenable: shown,
              builder: (context, shown, _) => shown
                  ? GlassZoomSource(
                      source: source,
                      child: const SizedBox(
                        width: 120,
                        height: 80,
                        child: Text('source'),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      );
      Route<void> open() {
        final pushed = route(navigator.currentContext!, source);
        unawaited(navigator.currentState!.push(pushed));
        return pushed;
      }

      final probe = GlassContinuityProbe(tester);
      open();
      await probe.pump(90);
      navigator.currentState!.pop();
      await probe.pump(8);
      open();
      await probe.pump(90);
      expect(probe.takeJumps(), isEmpty, reason: 'opened again');

      navigator.currentState!.pop();
      await probe.pump(8);
      shown.value = false;
      await probe.pump(90);
      expect(probe.takeJumps(), isEmpty, reason: 'nothing shows its source');

      shown.value = true;
      await probe.pump(3, cut: true);
      final last = open();
      await probe.pump(8);
      navigator.currentState!.removeRoute(last);
      await probe.pump(3);
      expect(
        probe.takeJumps().map((jump) => jump.value),
        contains('vanishes'),
        reason: 'gone on its way',
      );
    });
  }

  testWidgets(
    'leaves alone the look of a source that its page covers in a frame of '
    '100 ms after it sets off, and names one that jumps under a page that '
    'stands',
    (tester) async {
      final source = MotionSource();
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          home: Align(
            alignment: const Alignment(-0.7, -0.5),
            child: GestureDetector(
              onTap: () => unawaited(
                navigator.currentState!.push(
                  GlassPageRoute<void>(
                    source: source,
                    builder: (_) => const _Zoomed(),
                  ),
                ),
              ),
              child: GlassZoomSource(
                source: source,
                child: const SizedBox(
                  width: 150,
                  height: 100,
                  child: ColoredBox(
                    color: Color(0xFF406030),
                    child: Center(child: Text('source')),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      const long = Duration(milliseconds: 100);
      for (var before = 1; before < 8; before++) {
        final probe = GlassContinuityProbe(tester);
        await probe.pump(3);
        await tester.tap(find.text('source'));
        await probe.pump(before);
        await probe.pump(1, step: long);
        await probe.pump(60);
        navigator.currentState!.pop();
        await probe.pump(90);
        expect(probe.takeJumps(), isEmpty, reason: 'after $before frames');
      }

      await tester.pumpWidget(const SizedBox());
      Widget zoom({double? page, double? look}) => Directionality(
        textDirection: TextDirection.ltr,
        child: _Zoom(
          child: Stack(
            children: [
              if (look != null)
                Positioned(
                  left: look,
                  child: const _LookPicture(child: Text('look')),
                ),
              if (page != null)
                Positioned(
                  left: page,
                  width: 200,
                  height: 200,
                  child: const _Zoomed(),
                ),
            ],
          ),
        ),
      );
      Future<Iterable<String>> way(double end) async {
        final probe = GlassContinuityProbe(tester);
        for (final frame in [
          for (var i = 0; i < 4; i++) zoom(look: 60),
          zoom(look: 30, page: 30),
          zoom(page: end),
          zoom(page: end),
        ]) {
          await tester.pumpWidget(frame, duration: glassPumpStep);
          probe.sample();
        }
        return {for (final jump in probe.takeJumps()) jump.widget};
      }

      expect(await way(0), isNot(contains(startsWith('"look"'))));
      expect(await way(30), contains(startsWith('"look"')));
    },
  );

  testWidgets('leaves alone the highlight that goes from a row to the one that '
      'comes under the pointer, and names one that jumps with its row', (
    tester,
  ) async {
    Widget lit(String row, double top) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned(
            key: ValueKey(row),
            top: top,
            left: 0,
            right: 0,
            height: 63,
            child: const GlassListRowBody(
              child: GlassHighlightPaint(
                child: ColoredBox(color: Color(0x80D1D1D6)),
              ),
            ),
          ),
        ],
      ),
    );
    Future<List<GlassJump>> way(String next) => run(tester, [
      for (final top in [34.0, 40.2, 46.4, 52.6]) lit('row', top),
      for (final top in [15.0, 17.8, 24.2]) lit(next, top),
    ]);
    expect(await way('another'), isEmpty);
    await tester.pumpWidget(const SizedBox());
    expect((await way('row')).map((jump) => jump.value), {'top', 'bottom'});
  });

  testWidgets('leaves alone a row that sets off past an edge with the others, '
      'and names one that is gone as they jump', (tester) async {
    // Two rows in a box of 100 points, the second out of it once it has gone
    // 20 points.
    Widget rows(double by) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: ClipRect(
          child: SizedBox(
            width: 200,
            height: 100,
            child: Stack(
              children: [
                Positioned(top: by, child: const Text('first')),
                if (76 + by < 100)
                  Positioned(top: 76 + by, child: const Text('last')),
              ],
            ),
          ),
        ),
      ),
    );
    expect(
      await run(tester, [
        for (final by in <double>[0, 0, 0, 20, 60, 100, 140]) rows(by),
      ]),
      isEmpty,
    );
    expect(
      (await run(tester, [
        for (final by in <double>[0, 0, 0, 20, 20, 20, 60]) rows(by),
      ])).map((jump) => (jump.frame, jump.widget.substring(0, 6))),
      contains((3, '"last"')),
    );
  });

  testWidgets('follows each of a row of lines past a long frame, and names one '
      'that jumps after it', (tester) async {
    // Lines 63 points apart, each of its own object every frame.
    Widget lines(int frame, double at, {double off = 0}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          for (var i = 0; i < 6; i++)
            Positioned(
              key: ValueKey((frame, i)),
              left: 0,
              top: at + 63 * i + (i == 0 ? off : 0),
              width: 300,
              height: 10,
              child: const ColoredBox(color: Color(0xFF888888)),
            ),
        ],
      ),
    );
    Future<List<GlassJump>> walk({double off = 0}) async {
      final probe = GlassContinuityProbe(tester);
      for (final (i, at) in <double>[
        300,
        297,
        290,
        278,
        238,
        232,
        227,
      ].indexed) {
        final step = glassPumpStep * (i == 4 ? 6 : 1);
        await tester.pumpWidget(
          lines(i, at, off: i > 4 ? off : 0),
          duration: step,
        );
        probe.sample(step: step);
      }
      return probe.takeJumps();
    }

    expect(await walk(), isEmpty);
    expect(await walk(off: -60), isNotEmpty);
  });

  testWidgets("leaves alone a segment's lens that Reduce Motion switches, and "
      'names it where it slides', (tester) async {
    final segment = ValueNotifier(0);
    addTearDown(segment.dispose);
    for (final reduced in [true, false]) {
      await tester.pumpWidget(
        GlassTestApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: Center(
            child: ValueListenableBuilder(
              valueListenable: segment,
              builder: (_, value, _) => Transform.translate(
                // Without Reduce Motion the control itself is moved.
                offset: Offset(reduced ? 0 : value * 90, 0),
                child: GlassSegmentedControl<int>(
                  segments: const [
                    GlassSegment(value: 0, label: Text('One')),
                    GlassSegment(value: 1, label: Text('Two')),
                  ],
                  value: reduced ? value : 0,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final probe = GlassContinuityProbe(tester);
      await probe.pump(3);
      segment.value = 1;
      await probe.pump(4);
      expect(
        probe.takeJumps().where((jump) => jump.widget.contains('Lens')),
        reduced ? isEmpty : isNotEmpty,
      );
      segment.value = 0;
    }
  });

  testWidgets('leaves alone a selection that Reduce Motion cuts in a look of '
      "an app's own, and names the control that jumps under it", (
    tester,
  ) async {
    final state = ValueNotifier((segment: 0, top: 0.0));
    addTearDown(state.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Center(
          child: ValueListenableBuilder(
            valueListenable: state,
            builder: (_, state, _) => Transform.translate(
              offset: Offset(0, state.top),
              child: GlassSegmentedControl<int>(
                style: GlassSegmentedControlStyle(
                  builder: (context, details) => CustomPaint(
                    painter: _Mark(details.lens),
                    child: details.items(),
                  ),
                ),
                segments: const [
                  GlassSegment(value: 0, label: Text('One')),
                  GlassSegment(value: 1, label: Text('Two')),
                ],
                value: state.segment,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    state.value = (segment: 1, top: 0);
    await probe.pump(6);
    expect(probe.takeJumps(), isEmpty);
    state.value = (segment: 1, top: 90);
    await probe.pump(6);
    expect(
      {for (final jump in probe.takeJumps()) jump.value},
      {'top', 'bottom'},
    );
  });

  testWidgets('leaves alone a source that a sheet gives back under Reduce '
      'Motion, and names one that comes otherwise', (tester) async {
    final hidden = ValueNotifier(true);
    addTearDown(hidden.dispose);
    final source = MotionSource();
    for (final reduced in [true, false]) {
      hidden.value = true;
      await tester.pumpWidget(
        GlassTestApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: Center(
            child: GlassZoomSource(
              source: source,
              child: GlassButton(
                onPressed: () {},
                child: ValueListenableBuilder(
                  valueListenable: hidden,
                  builder: (_, hidden, _) => Opacity(
                    opacity: hidden ? 0 : 1,
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final probe = GlassContinuityProbe(tester);
      await probe.pump(3);
      hidden.value = false;
      await probe.pump(4);
      expect(probe.takeJumps(), reduced ? isEmpty : isNotEmpty);
    }
  });

  testWidgets('leaves alone a popover that stands elsewhere and larger at once '
      'under Reduce Motion, and names one that is scaled', (tester) async {
    final state = ValueNotifier((top: 400.0, body: 1.0, scale: 1.0));
    addTearDown(state.dispose);
    final source = MotionSource();
    late BuildContext page;
    await tester.pumpWidget(
      GlassTestApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: ValueListenableBuilder(
          valueListenable: state,
          builder: (_, state, child) => Padding(
            padding: EdgeInsets.only(top: state.top),
            child: child,
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: GlassZoomSource(
              source: source,
              child: Builder(
                builder: (context) {
                  page = context;
                  return const SizedBox(width: 90, height: 44);
                },
              ),
            ),
          ),
        ),
      ),
    );
    unawaited(
      showGlassPopover<void>(
        context: page,
        anchor: GlassAnchor.source(source),
        adaptation: GlassPopoverAdaptation.none,
        builder: (_) => ValueListenableBuilder(
          valueListenable: state,
          builder: (_, state, _) => SizedBox(
            width: 280 * state.body,
            height: 240 * state.body,
            child: Transform.scale(
              scale: state.scale,
              child: const ColoredBox(color: Color(0xFF204060)),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester);
    Future<Iterable<GlassJump>> after(
      ({double top, double body, double scale}) next,
    ) async {
      await probe.pump(3);
      state.value = next;
      await probe.pump(4);
      return probe.takeJumps().where(
        (jump) => jump.widget.contains('RawGlassPopover'),
      );
    }

    expect(await after((top: 550, body: 1.05, scale: 1)), isEmpty);
    expect(await after((top: 550, body: 1.05, scale: 1.1)), isNotEmpty);
  });

  testWidgets('lets what comes back to the screen find its place in three '
      'frames, and holds it from there', (tester) async {
    Widget at(double left) => Directionality(
      textDirection: TextDirection.ltr,
      child: VisibleTickerMode(child: _label(left)),
    );
    Future<Iterable<String>> way(List<double> lefts) async => [
      for (final jump in await run(tester, [
        const SizedBox(),
        for (final left in lefts) at(left),
      ]))
        if (jump.value == 'left') '${jump.frame}',
    ];
    expect(await way([0, 0, 60, 60, 60, 60]), isEmpty);
    expect(await way([0, 0, 0, 0, 60, 60, 60]), ['5']);
  });

  testWidgets("leaves alone a stepper's sign that reaches its end, and names a "
      'stepper that jumps', (tester) async {
    Future<Iterable<String>> way(List<(double, double)> course) async {
      final jumps = await run(tester, [
        for (final (value, left) in course)
          GlassTestApp(
            home: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: EdgeInsets.only(left: left),
                child: GlassStepper(value: value, max: 1, onChanged: (_) {}),
              ),
            ),
          ),
      ]);
      return {
        for (final jump in jumps)
          if (jump.widget.contains('GlassStepperSign')) jump.value,
      };
    }

    expect(
      await way([(0, 0), (0, 0), (0, 0), (1, 0), (1, 0), (1, 0)]),
      isEmpty,
    );
    expect(
      await way([(0, 0), (0, 0), (0, 0), (0, 60), (0, 60), (0, 60)]),
      containsAll(['left', 'right']),
    );
  });

  testWidgets('leaves alone the edge of a body that sets off as it grows, and '
      'names one that jumps', (tester) async {
    Widget box(Rect rect) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: rect,
            child: const ColoredBox(color: Color(0xFF204060)),
          ),
        ],
      ),
    );
    Future<Iterable<String>> way(List<Rect> course) async => [
      for (final jump in await run(tester, course.map(box).toList()))
        jump.value,
    ];
    const at = Rect.fromLTRB(8, 70, 168, 160);
    // As a page that zooms out of a row near the top of the screen.
    expect(
      await way(const [
        at,
        at,
        at,
        Rect.fromLTRB(7, 47, 199, 212),
        Rect.fromLTRB(6, 43, 226, 275),
        Rect.fromLTRB(5, 43, 253, 345),
        Rect.fromLTRB(4, 43, 278, 419),
      ]),
      isEmpty,
    );
    const jumped = Rect.fromLTRB(8, 47, 168, 160);
    expect(await way(const [at, at, at, jumped, jumped, jumped]), ['top']);
    // The window is 600 points high: a side below it is not seen to move.
    const low = Rect.fromLTRB(8, 500, 168, 1000);
    const cut = Rect.fromLTRB(8, 500, 168, 700);
    const risen = Rect.fromLTRB(8, 500, 168, 540);
    expect(await way(const [low, low, low, cut, cut, cut]), isEmpty);
    expect(
      await way(const [low, low, low, risen, risen, risen]),
      contains('bottom'),
    );
  });

  testWidgets('leaves alone a look that sets off as it grows out of a row that '
      'a scroll carries, and names one that jumps', (tester) async {
    Future<Set<String>> way(List<Rect> looks) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final probe = GlassContinuityProbe(tester);
      Future<void> frame(double offset, {Rect? look}) async {
        const box = ColoredBox(color: Color(0xFF204060));
        if (scroll.hasClients) scroll.jumpTo(offset);
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: [
                ListView(
                  controller: scroll,
                  children: [
                    const SizedBox(height: 259),
                    Container(
                      height: 89,
                      padding: const EdgeInsets.only(left: 10, right: 632),
                      child: look == null ? box : null,
                    ),
                    const SizedBox(height: 3000),
                  ],
                ),
                if (look != null) Positioned.fromRect(rect: look, child: box),
              ],
            ),
          ),
          duration: glassPumpStep,
        );
        probe.sample();
      }

      await frame(0);
      await frame(15);
      await frame(30);
      for (final (i, look) in looks.indexed) {
        await frame(45 + i * 15, look: look);
      }
      await tester.pumpWidget(const SizedBox());
      return {for (final jump in probe.takeJumps()) jump.value};
    }

    // It goes with the row for one frame more, and then it zooms as a photo of
    // a row does.
    const taken = Rect.fromLTRB(10, 214, 168, 303);
    expect(
      await way(const [
        taken,
        Rect.fromLTWH(8.8, 202.3, 190.7, 107.3),
        Rect.fromLTWH(7.6, 189.1, 218.3, 122.8),
        Rect.fromLTWH(6.5, 172.7, 246.5, 138.6),
        Rect.fromLTWH(5.4, 154.6, 272.9, 153.5),
      ]),
      isEmpty,
    );
    const jumped = Rect.fromLTRB(10, 199, 168, 320);
    expect(
      await way(const [taken, jumped, jumped, jumped, jumped]),
      contains('bottom'),
    );
  });

  testWidgets('names what leaps out of its clip, and not what slides out of '
      'it', (tester) async {
    Future<Set<String>> way(List<double> course) async => {
      for (final jump in await run(tester, [
        for (final left in course)
          Align(
            alignment: Alignment.topLeft,
            child: ClipRect(
              child: SizedBox(width: 200, height: 40, child: _label(left)),
            ),
          ),
      ]))
        jump.value,
    };
    expect(await way([80, 80, 80, -200, -196, -186]), {'left', 'right'});
    expect(await way([80, 78, 60, 10, -60, -130, -196]), isEmpty);
  });

  testWidgets(
    'leaves alone what sets off before a frame of 100 ms, and names a '
    'jump before one',
    (tester) async {
      Future<Iterable<String>> way(List<double> course) async {
        final probe = GlassContinuityProbe(tester);
        for (final (i, left) in course.indexed) {
          final step = i == 4
              ? const Duration(milliseconds: 100)
              : glassPumpStep;
          await tester.pumpWidget(_label(left), duration: step);
          probe.sample(step: step);
        }
        return {for (final jump in probe.takeJumps()) jump.value};
      }

      expect(await way([0, 0, 0, 35, 101, 105, 108]), isEmpty);
      expect(await way([0, 0, 0, 60, 90, 95, 98]), {'left', 'right'});
    },
  );

  testWidgets('leaves alone a button whose glass turns into its menu, a row '
      'that lights up and a text that is typed, and names each that goes for '
      'no such reason', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final menu = GlassMenuController();
    final text = TextEditingController();
    addTearDown(text.dispose);
    final gone = ValueNotifier(false);
    addTearDown(gone.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          child: ValueListenableBuilder(
            valueListenable: gone,
            builder: (_, gone, _) => ListView(
              children: [
                if (!gone)
                  Align(
                    child: GlassMenuAnchor(
                      controller: menu,
                      menuChildren: [
                        GlassMenuItem(title: 'Entry', onPressed: () {}),
                      ],
                      builder: (_, menu, _) => GlassButton(
                        onPressed: menu.open,
                        child: const Text('Menu'),
                      ),
                    ),
                  ),
                GlassTextField(controller: text, placeholder: 'Name'),
                GlassListRow(title: const Text('Row'), onPressed: () {}),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    menu.open();
    await probe.pump(60);
    menu.close();
    await probe.pump(60);
    text.text = 'words';
    await probe.pump(3);
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Row')),
    );
    await probe.pump(20);
    await finger.up();
    await probe.pump(60);
    expect(probe.takeJumps(), isEmpty);
    gone.value = true;
    await probe.pump(3);
    final jumps = probe.takeJumps();
    expect(
      [
        for (final jump in jumps)
          if (jump.value == 'vanishes') jump.widget.split(' (').first,
      ],
      ['fill', '"Menu"'],
    );
    // The rows below take the place of the button at once.
    expect(
      jumps.where((jump) => jump.widget.startsWith('"words"')),
      isNotEmpty,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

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

  testWidgets('sees what has left the tree in the layer that is kept of it, '
      'beside the same words that come elsewhere', (tester) async {
    Widget frame({required bool there, double comes = 0}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          _Kept(
            child: there ? const RepaintBoundary(child: Text('label')) : null,
          ),
          Positioned(
            top: 200,
            child: Opacity(
              opacity: comes,
              child: comes == 0 ? null : const Text('label'),
            ),
          ),
        ],
      ),
    );
    final jumps = await run(tester, [
      for (var i = 0; i < 4; i++) frame(there: true),
      for (var i = 1; i <= 10; i++) frame(there: false, comes: i / 10),
      for (var i = 0; i < 3; i++) frame(there: false, comes: 1),
    ]);
    expect(jumps, isEmpty);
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

  testWidgets('a press that dims a button at once is no jump, a label that '
      'vanishes or a button that moves is', (tester) async {
    Widget button({double left = 40, bool shown = true}) => GlassTestApp(
      home: Stack(
        children: [
          Positioned(
            left: left,
            top: 100,
            child: GlassButton.tinted(
              onPressed: () {},
              child: shown ? const Text('Save') : const SizedBox(width: 40),
            ),
          ),
        ],
      ),
    );
    await tester.pumpWidget(button());
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(GlassButton)),
    );
    await probe.pump(8);
    await finger.up();
    await probe.pump(30);
    expect(probe.takeJumps(), isEmpty);
    await tester.pumpWidget(button(left: 90));
    probe.sample();
    await probe.pump(4);
    expect(
      probe.takeJumps().map((jump) => jump.value),
      containsAll(['left', 'right']),
    );
    await tester.pumpWidget(button(left: 90, shown: false));
    probe.sample();
    await probe.pump(4);
    expect(probe.takeJumps().map((jump) => jump.value), contains('vanishes'));
  });

  testWidgets("a press that dims a button of an alert at once is no jump, a "
      'button that moves is', (tester) async {
    Widget alert({double left = 40}) => GlassTestApp(
      home: Stack(
        children: [
          Positioned(
            left: left,
            top: 100,
            width: 280,
            child: GlassAlertActions<bool>(
              actions: const [
                GlassAlertAction(
                  value: true,
                  isDefaultAction: true,
                  child: Text('Keep'),
                ),
              ],
              onChosen: (_) {},
            ),
          ),
        ],
      ),
    );
    await tester.pumpWidget(alert());
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Keep')),
    );
    await probe.pump(8);
    await finger.up();
    await probe.pump(30);
    expect(probe.takeJumps(), isEmpty);
    await tester.pumpWidget(alert(left: 90));
    probe.sample();
    await probe.pump(4);
    expect(
      probe.takeJumps().map((jump) => jump.value),
      containsAll(['left', 'right']),
    );
  });

  testWidgets('a day marked at once is no jump, a calendar that moves is', (
    tester,
  ) async {
    Widget calendar(DateTime day, {double top = 40}) => GlassTestApp(
      home: Stack(
        children: [
          Positioned(
            left: 20,
            top: top,
            width: 340,
            child: GlassDatePicker(
              value: day,
              onChanged: (_) {},
            ),
          ),
        ],
      ),
    );
    await tester.pumpWidget(calendar(DateTime(2026, 5, 12)));
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    await tester.pumpWidget(calendar(DateTime(2026, 5, 20)));
    probe.sample();
    await probe.pump(4);
    expect(probe.takeJumps(), isEmpty);
    await tester.pumpWidget(calendar(DateTime(2026, 5, 20), top: 90));
    probe.sample();
    await probe.pump(4);
    expect(
      probe.takeJumps().where((jump) => jump.widget.contains('DayCell')),
      isNotEmpty,
    );
  });

  testWidgets('a spoke that lights up beside another is no jump, a spinner '
      'that moves away is', (tester) async {
    Widget spinner(double left) => Center(
      child: SizedBox(
        width: 300,
        height: 40,
        child: _RefreshLook(
          child: CustomPaint(painter: _Glyphs([(left, 1)])),
        ),
      ),
    );
    await tester.pumpWidget(spinner(40));
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    await tester.pumpWidget(spinner(54));
    probe.sample();
    await probe.pump(3);
    expect(probe.takeJumps(), isEmpty);
    await tester.pumpWidget(spinner(120));
    probe.sample();
    await probe.pump(3);
    expect(probe.takeJumps().map((jump) => jump.value), contains('left'));
  });

  testWidgets('leaves alone a row of draws that slides by its pitch, and names '
      'the one of them that jumps', (tester) async {
    Future<Set<String>> way(List<List<double>> course) async => {
      for (final jump in await run(tester, [
        for (final row in course) _row(row),
      ]))
        jump.value,
    };
    expect(
      await way([
        for (var i = 0; i < 8; i++)
          [for (var j = 0; j < 5; j++) i * 40.0 + j * 40],
      ]),
      isEmpty,
    );
    expect(
      await way([
        for (var i = 0; i < 8; i++) [0, 40, if (i < 4) 80 else 230, 400],
      ]),
      isNotEmpty,
    );
  });

  testWidgets('leaves alone draws that fly over and shrink as one, and names '
      'one that goes as another comes to its place', (tester) async {
    // As the items of a bar in a window that turned to the other direction: on
    // the way each stands about where the one before it was going, and one that
    // grows comes after them.
    const leaving = [
      (21.4, 1.0),
      (20.4, 0.9),
      (18.9, 0.79),
      (17.2, 0.67),
      (15.4, 0.56),
      (13.7, 0.45),
      (12.1, 0.37),
      (10.7, 0.29),
      (9.5, 0.24),
    ];
    const coming = [
      (5.0, 0.04),
      (6.8, 0.13),
      (9.0, 0.24),
      (11.4, 0.36),
      (13.7, 0.47),
      (15.8, 0.56),
      (17.6, 0.65),
      (19.0, 0.71),
      (20.2, 0.77),
    ];
    const ways = [
      (
        coming,
        [625.9, 571.0, 503.7, 434.6, 369.6, 311.5, 261.3, 219.0, 184.0],
      ),
      (
        leaving,
        [575.4, 500.5, 428.3, 362.7, 305.6, 257.1, 216.7, 183.6, 156.8],
      ),
      (
        leaving,
        [599.3, 518.1, 441.2, 372.3, 312.6, 262.2, 220.5, 186.4, 158.8],
      ),
      (
        leaving,
        [551.4, 482.9, 415.3, 353.2, 298.6, 251.9, 212.9, 180.8, 154.8],
      ),
    ];
    Future<List<GlassJump>> fly({double astray = 0}) => run(tester, [
      for (var i = 0; i < leaving.length; i++)
        Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              for (final (at, (looks, way)) in ways.indexed)
                Positioned(
                  key: ValueKey(at),
                  left: way[i] + (at == 2 && i > 3 ? astray : 0),
                  top: 46 - looks[i].$1 / 2,
                  child: Opacity(
                    opacity: looks[i].$2,
                    child: ColoredBox(
                      color: const Color(0xFF70B060),
                      child: SizedBox.square(dimension: looks[i].$1),
                    ),
                  ),
                ),
            ],
          ),
        ),
    ]);
    expect(await fly(), isEmpty);
    expect(await fly(astray: 200), isNotEmpty);
  });

  testWidgets('leaves alone two bodies that grow on one way, the last a frame '
      'behind, and names the first where it leaps', (tester) async {
    // As a popover that is opened again in the frame after it was.
    const grows = [
      (Size(9.2, 7), 0.03),
      (Size(26.6, 20.3), 0.11),
      (Size(49.2, 37.6), 0.2),
      (Size(73.5, 56.2), 0.31),
      (Size(97.3, 74.4), 0.41),
      (Size(119.2, 91.2), 0.5),
      (Size(138.3, 105.8), 0.59),
      (Size(154.2, 118), 0.67),
      (Size(167, 127.8), 0.73),
      (Size(177, 135.5), 0.78),
    ];
    Future<List<GlassJump>> open({double leap = 0}) => run(tester, [
      const SizedBox(),
      for (var i = 0; i < grows.length; i++)
        Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              for (final (at, frame) in [i, i - 1].indexed)
                if (frame >= 0)
                  if (grows[frame] case (final size, final opacity))
                    Positioned(
                      key: ValueKey(at),
                      left:
                          201 - size.width / 2 + (at == 0 && i > 5 ? leap : 0),
                      top: 271.5 - size.height,
                      child: Opacity(
                        opacity: opacity,
                        child: ColoredBox(
                          color: const Color(0xFF70B060),
                          child: SizedBox.fromSize(size: size),
                        ),
                      ),
                    ),
            ],
          ),
        ),
    ]);
    expect(await open(), isEmpty);
    expect(await open(leap: 120), isNotEmpty);
  });

  testWidgets('leaves alone one of two draws at a place that sets off faster '
      'than the other, and names it where it leaps', (tester) async {
    // As the glyph of a tab bar that goes into its circle, drawn over the look
    // it leaves with the other tabs.
    const ahead = [0.0, 0.0, 0.0, 9.3, 28.7, 50.2, 69.5, 85.0, 96.8, 105.2];
    const behind = [-0.1, -0.1, -0.1, 1.7, 5.8, 10.2, 14.2, 17.4, 19.8, 21.6];
    Future<List<GlassJump>> part({double leap = 0}) => run(tester, [
      for (var i = 0; i < ahead.length; i++)
        Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              for (final (at, left) in [
                behind[i],
                ahead[i] + (i > 5 ? leap : 0),
              ].indexed)
                Positioned(
                  key: ValueKey(at),
                  left: 300 + left,
                  top: 46,
                  child: const ColoredBox(
                    color: Color(0xFF70B060),
                    child: SizedBox.square(dimension: 20),
                  ),
                ),
            ],
          ),
        ),
    ]);
    expect(await part(), isEmpty);
    expect(await part(leap: 80), isNotEmpty);
  });

  testWidgets('leaves alone a line pressed flat that goes, and names a whole '
      'one', (tester) async {
    Future<Set<String>> goes(double tall) async => {
      for (final jump in await run(tester, [
        for (var i = 0; i < 4; i++)
          Transform.scale(scaleY: tall, child: _label(100)),
        for (var i = 0; i < 4; i++) const SizedBox(),
      ]))
        jump.value,
    };
    expect(await goes(0.115), isEmpty);
    expect(await goes(1), {'vanishes'});
  });

  testWidgets("leaves alone a button's dim and the wash under a new touch, and "
      'names another fade of either', (tester) async {
    Future<Set<String>> fades(
      Widget Function(Widget child) of,
      double from,
      double to,
    ) async => {
      for (final jump in await run(tester, [
        for (var i = 0; i < 8; i++)
          of(
            ColoredBox(
              color: Color.fromRGBO(16, 32, 48, i < 4 ? from : to),
              child: const SizedBox.square(dimension: 60),
            ),
          ),
      ]))
        jump.value,
    };
    Widget button(Widget child) => _RawGlassButton(child: child);
    Widget wash(Widget child) => _PressedFill(child: child);
    expect(await fades(button, 1, 0.8), isEmpty);
    expect(await fades(button, 0.8, 1), isEmpty);
    expect(await fades(button, 1, 0.4), {'opacity'});
    expect(await fades(wash, 1, 0.3), isEmpty);
    expect(await fades(wash, 0.3, 1), {'opacity'});
  });

  testWidgets('leaves alone a text that comes in among others that slow down, '
      'and names one that jumps by itself', (tester) async {
    // The others go 40, 30, 20 and 2 points; the last comes before the third
    // of these steps.
    const tops = [300.0, 260.0, 230.0, 210.0, 208.0, 207.0, 206.0];
    Widget page(int frame, {required bool along}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          for (final (i, name) in const ['a', 'b', 'c'].indexed)
            if (i < 2 || frame > 1)
              Positioned(
                left: 0,
                top:
                    (i < 2 || along || frame > 2 ? tops[frame] : 245.0) +
                    40 * i,
                child: Text(name),
              ),
        ],
      ),
    );
    bool moves(GlassJump jump) => jump.value == 'top';
    expect(
      (await run(tester, [
        for (var i = 0; i < tops.length; i++) page(i, along: true),
      ])).where(moves),
      isEmpty,
    );
    await tester.pumpWidget(const SizedBox());
    final jumps = await run(tester, [
      for (var i = 0; i < tops.length; i++) page(i, along: false),
    ]);
    expect(
      jumps.where(moves).map((jump) => (jump.frame, jump.widget[1])),
      [(3, 'c')],
    );
  });

  testWidgets('leaves alone a press on fake glass, whose shaders say how much '
      'of it shows, and names a button that jumps', (tester) async {
    Widget button(double left) => GlassTestApp(
      renderer: const FakeGlassRenderer(),
      home: Stack(
        children: [
          Positioned(
            left: left,
            top: 100,
            child: GlassButton(onPressed: () {}, child: const Text('Save')),
          ),
        ],
      ),
    );
    await tester.pumpWidget(button(40));
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(GlassButton)),
    );
    await probe.pump(20);
    await finger.up();
    await probe.pump(60);
    expect(probe.takeJumps(), isEmpty);
    await tester.pumpWidget(button(90));
    probe.sample();
    await probe.pump(4);
    expect(
      probe.takeJumps().map((jump) => jump.value),
      containsAll(['left', 'right']),
    );
  });

  for (final standIn in LiquidGlassStandIn.values) {
    testWidgets(
      'leaves alone shapes of ${standIn.name} glass that run together '
      'and part, and names one that jumps out of the other',
      (tester) async {
        Widget glass(double left) => GlassTestApp(
          home: LiquidGlassTheme(
            data: LiquidGlassThemeData(
              fallback: LiquidGlassFallback.always,
              standIn: standIn,
            ),
            child: LiquidGlassLayer(
              child: LiquidGlassBlendGroup(
                blend: 36,
                child: Stack(
                  children: [
                    for (final (place, tint) in [
                      (Offset(left, 103.4), const Color(0xFFFF2D55)),
                      (const Offset(230, 100), const Color(0xFF0A84FF)),
                    ])
                      Positioned(
                        left: place.dx,
                        top: place.dy,
                        child: LiquidGlass(
                          tint: tint,
                          shape: const LiquidOval(),
                          child: const SizedBox.square(dimension: 116),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpWidget(glass(20));
        await tester.settleMotion();
        final probe = GlassContinuityProbe(tester)..sample();
        Future<void> go(double from, double to, double step) async {
          final steps = ((to - from) / step).abs().round();
          for (var i = 1; i <= steps; i++) {
            await tester.pumpWidget(
              glass(from + (to - from) * i / steps),
              duration: glassPumpStep,
            );
            probe.sample();
          }
        }

        await go(20, 190, 1.3);
        await go(190, 20, 3.1);
        expect(probe.takeJumps(), isEmpty);

        await go(20, 150, 2);
        expect(probe.takeJumps(), isEmpty);
        await tester.pumpWidget(glass(110), duration: glassPumpStep);
        probe.sample();
        await probe.pump(4);
        expect(
          probe.takeJumps().map((jump) => jump.value).toSet(),
          {'left', 'right'},
        );
      },
    );
  }

  testWidgets('leaves alone fake glass that grows until its middle is drawn '
      'apart, and names one that grows at once', (tester) async {
    Widget glass(double side) => GlassTestApp(
      home: LiquidGlassTheme(
        data: const LiquidGlassThemeData(
          fallback: LiquidGlassFallback.always,
          standIn: LiquidGlassStandIn.fake,
        ),
        child: Center(
          child: LiquidGlassLayer(
            child: LiquidGlass(
              tint: const Color(0xFF0A84FF),
              shape: const LiquidRoundedSuperellipse(radius: 24),
              child: SizedBox.square(dimension: side),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(glass(60));
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester)..sample();
    for (final side in [
      for (var side = 62.0; side <= 200; side += 2) side,
      for (var side = 198.0; side >= 60; side -= 2) side,
    ]) {
      await tester.pumpWidget(glass(side), duration: glassPumpStep);
      probe.sample();
    }
    await probe.pump(4);
    expect(probe.takeJumps(), isEmpty);

    await probe.pump(4);
    await tester.pumpWidget(glass(200), duration: glassPumpStep);
    probe.sample();
    await probe.pump(4);
    expect(
      probe.takeJumps().map((jump) => jump.value).toSet(),
      {'left', 'top', 'right', 'bottom'},
    );
  });

  testWidgets('takes a light for as much of it as is bright', (tester) async {
    Future<Set<String>> lit(List<double> levels) async => {
      for (final jump in await run(tester, [
        for (final level in levels) CustomPaint(painter: _Light(level)),
      ]))
        jump.value,
    };
    expect(await lit([for (var i = 0; i < 12; i++) i * 0.05]), isEmpty);
    expect(await lit([0, 0, 0, 0.6, 0.6, 0.6]), {'opacity'});
  });

  testWidgets('it takes a search field that folds away under a quick scroll '
      'for no jump, and names one that fades faster or without it', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final shown = ValueNotifier<double>(1);
    addTearDown(shown.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: shown,
          builder: (context, shown, child) =>
              Opacity(opacity: shown, child: child),
          child: GlassPageScaffold(
            navigationBar: const GlassNavigationBar(
              title: Text('Page'),
              searchField: GlassSearchField(placeholder: 'Find'),
            ),
            child: ListView(
              controller: scroll,
              children: const [SizedBox(height: 3000)],
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester);
    List<GlassJump> field() => [
      for (final jump in probe.takeJumps())
        if (jump.widget.contains('_SearchFieldLook')) jump,
    ];
    await probe.pump(4);
    for (final to in [6.6, 14.0, 21.0, 28.0]) {
      scroll.jumpTo(to);
      await probe.pump(1);
    }
    await probe.pump(6);
    expect(field(), isEmpty);
    for (final to in [21.0, 14.0, 6.6, 1.0, 0.0]) {
      scroll.jumpTo(to);
      await probe.pump(1);
    }
    await probe.pump(6);
    expect(field(), isEmpty);
    // Of a scroll that explains a tenth of it, and of none.
    for (final by in [1.0, 0.0]) {
      scroll.jumpTo(scroll.offset + by);
      shown.value = 0.4;
      await probe.pump(6);
      expect(
        field().map((jump) => jump.value),
        contains('opacity'),
        reason: 'scrolled by $by',
      );
      shown.value = 1;
      await probe.pump(6);
      probe.takeJumps();
    }
  });

  for (final (field, drawn) in const [
    ('of glass', _HandlesWithText()),
    (
      "of Flutter's own",
      _SelectionHandleOverlay(
        child: ColoredBox(
          color: Color(0xFF0088FF),
          child: SizedBox(width: 12, height: 24),
        ),
      ),
    ),
  ]) {
    testWidgets("leaves alone a selection's handle that goes to another letter "
        'in a field $field, and names one that leaves its line', (
      tester,
    ) async {
      Widget handle(double left, {double top = 0}) => Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: EdgeInsets.only(left: left, top: top),
          child: drawn,
        ),
      );
      await tester.pumpWidget(handle(40));
      final probe = GlassContinuityProbe(tester);
      await probe.pump(3);
      for (final left in [52.0, 98.0]) {
        await tester.pumpWidget(handle(left));
        probe.sample();
        await probe.pump(3);
      }
      expect(probe.takeJumps(), isEmpty);
      await tester.pumpWidget(handle(98, top: 40));
      probe.sample();
      await probe.pump(3);
      expect(probe.takeJumps().map((jump) => jump.value), contains('top'));
    });
  }

  testWidgets('leaves alone a lens that sets off and turns into glass, and '
      'names one that is carried away', (tester) async {
    Widget control(int value, {double top = 100}) => GlassTestApp(
      home: GlassRendererScope(
        renderer: const LiquidGlassRenderer(),
        child: Stack(
          children: [
            Positioned(
              left: 40,
              top: top,
              width: 260,
              child: GlassSegmentedControl<int>(
                value: value,
                segments: const [
                  GlassSegment(value: 0, label: Text('One')),
                  GlassSegment(value: 1, label: Text('Two')),
                  GlassSegment(value: 2, label: Text('Three')),
                ],
                onChanged: (_) {},
              ),
            ),
          ],
        ),
      ),
    );
    final probe = GlassContinuityProbe(tester);
    // Wherever in a frame it sets off.
    for (var late = 0; late < 16; late++) {
      await tester.pumpWidget(control(2));
      await tester.settleMotion();
      await tester.pump(Duration(milliseconds: late));
      probe.sample(cut: true);
      await probe.pump(3);
      final finger = await tester.startGesture(
        tester.getCenter(find.text('One').first),
      );
      await probe.pump(4);
      await finger.up();
      await tester.pumpWidget(
        control(0),
        duration: Duration(milliseconds: late),
      );
      probe.sample();
      await probe.pump(12);
      expect(probe.takeJumps(), isEmpty, reason: '$late ms late');
    }
    await tester.settleMotion();
    probe.sample(cut: true);
    await probe.pump(3);
    await tester.pumpWidget(control(0, top: 160));
    probe.sample();
    await probe.pump(3);
    expect(
      probe.takeJumps().where((jump) => jump.widget.contains('SelectorLens')),
      isNotEmpty,
    );
  });

  testWidgets('reads what a follower holds on to where it stands', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 70, top: 50),
            child: CompositedTransformTarget(
              link: LayerLink(),
              child: const RepaintBoundary(child: Text('field')),
            ),
          ),
        ),
      ),
    );
    final probe = GlassContinuityProbe(tester)..sample();
    expect(
      probe.drawn.singleWhere((line) => line.contains('field')),
      contains(': 70.0, 50.0, '),
    );
  });

  testWidgets('reads nothing of a follower whose target is not painted', (
    tester,
  ) async {
    final link = LayerLink();
    Widget field({required bool shown, bool alone = false}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned(
            left: 70,
            top: 50,
            child: Offstage(
              offstage: !shown,
              child: CompositedTransformTarget(
                link: link,
                child: const Text('field'),
              ),
            ),
          ),
          CompositedTransformFollower(
            link: link,
            showWhenUnlinked: alone,
            offset: const Offset(0, -20),
            child: const RepaintBoundary(child: Text('handle')),
          ),
        ],
      ),
    );
    await tester.pumpWidget(field(shown: true));
    final probe = GlassContinuityProbe(tester)..sample();
    String handle() =>
        probe.drawn.singleWhere((line) => line.contains('handle'));
    expect(handle(), contains(': 70.0, 30.0, '));

    await tester.pumpWidget(field(shown: false));
    probe.sample();
    expect(probe.drawn, isEmpty);

    await tester.pumpWidget(field(shown: false, alone: true));
    probe.sample();
    expect(handle(), contains(': 0.0, 0.0, '));
  });

  testWidgets('reads what changes once a frame is over in the next one', (
    tester,
  ) async {
    final left = ValueNotifier<double>(10);
    addTearDown(left.dispose);
    await tester.pumpWidget(
      Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          child: CustomPaint(
            size: const Size(300, 40),
            painter: _MovedMark(left),
          ),
        ),
      ),
    );
    final probe = GlassContinuityProbe(tester)..sample();
    tester.binding
      ..addPostFrameCallback((_) => left.value = 90)
      ..scheduleFrame();
    await probe.pump(1);
    expect(probe.drawn.single, contains(': 10.0, 0.0, '));
    await probe.pump(1);
    expect(probe.drawn.single, contains(': 90.0, 0.0, '));

    // Painted in the frame too, and marked again after it: it stands where the
    // frame has it.
    left.value = 110;
    tester.binding.addPostFrameCallback(
      (_) => tester.renderObject(find.byType(CustomPaint)).markNeedsPaint(),
    );
    await probe.pump(1);
    expect(probe.drawn.single, contains(': 110.0, 0.0, '));

    // So it is where what is marked hides it: the next frame does.
    left.value = 120;
    tester.binding.addPostFrameCallback((_) => left.value = -1);
    await probe.pump(1);
    expect(probe.drawn, hasLength(1));
    await probe.pump(1);
    expect(probe.drawn, isEmpty);
  });

  testWidgets('reads what shows once a frame is over in the next one, also '
      'where it was drawn elsewhere', (tester) async {
    final shows = ValueNotifier(false);
    addTearDown(shows.dispose);
    final field = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RepaintBoundary(child: _Copy(field, shows: shows)),
            RepaintBoundary(
              child: _Shown(
                shows,
                child: RepaintBoundary(
                  key: field,
                  child: const Text('field'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final probe = GlassContinuityProbe(tester)..sample();
    expect(probe.drawn.single, contains(': 30.0, 0.0, '));
    tester.binding
      ..addPostFrameCallback((_) => shows.value = true)
      ..scheduleFrame();
    await probe.pump(1);
    expect(probe.drawn, isEmpty, reason: 'the copy says that it draws no more');
    await probe.pump(1);
    expect(probe.drawn.single, contains(': 0.0, 40.0, '));
  });

  testWidgets('leaves alone what a clip uncovers as it opens, and names what '
      'appears in one that stands', (tester) async {
    Widget hole(double radius, {bool shown = true}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: ClipRect(
          clipper: _Around(radius),
          child: SizedBox(
            width: 400,
            height: 400,
            child: Center(child: shown ? const Text('X') : null),
          ),
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox());
    final probe = GlassContinuityProbe(tester)..sample();
    await probe.pump(3);
    for (final radius in [14.0, 38.0, 75.0, 120.0, 160.0]) {
      await tester.pumpWidget(hole(radius));
      probe.sample();
    }
    await probe.pump(3);
    expect(probe.takeJumps(), isEmpty);

    await tester.pumpWidget(hole(160, shown: false));
    probe.sample(cut: true);
    await probe.pump(3);
    await tester.pumpWidget(hole(160));
    probe.sample();
    await probe.pump(3);
    expect(probe.takeJumps().single.value, 'appears');
  });
}

/// Draws its child while [shows] says so.
class const _Shown(
  final ValueNotifier<bool> shows, {
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderShown(shows);
}

class _RenderShown(final ValueNotifier<bool> shows) extends RenderProxyBox {
  this {
    shows.addListener(markNeedsPaint);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (shows.value) super.paint(context, offset);
  }
}

/// Draws the box of [of], 30 points in, while [shows] says that it does not
/// show in its place.
class const _Copy(
  final GlobalKey of, {
  required final ValueNotifier<bool> shows,
}) extends LeafRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCopy(of, shows);
}

class _RenderCopy(final GlobalKey of, final ValueNotifier<bool> shows)
    extends RenderBox {
  this {
    shows.addListener(markNeedsPaint);
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => const Size(300, 40);

  @override
  bool get sizedByParent => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (shows.value) return;
    context.pushTransform(
      true,
      offset,
      Matrix4.translationValues(30, 0, 0),
      (context, offset) =>
          context.paintChild(of.currentContext!.findRenderObject()!, offset),
    );
  }
}

/// Adds a white of [level] to what is under it.
class _Light(final double level) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    const Rect.fromLTWH(40, 40, 80, 40),
    Paint()
      ..color = Color.from(alpha: 1, red: level, green: level, blue: level)
      ..blendMode = BlendMode.plus,
  );

  @override
  bool shouldRepaint(_Light old) => level != old.level;
}

/// A row of boxes, each at its own of [lefts].
Widget _row(List<double> lefts) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      for (final (i, left) in lefts.indexed)
        Positioned(
          key: ValueKey(i),
          left: left,
          child: const ColoredBox(
            color: Color(0xFF102030),
            child: SizedBox.square(dimension: 30),
          ),
        ),
    ],
  ),
);

/// Draws the selection of a look of an app's own where the lens is.
class _Mark(final ValueListenable<GlassFrame> lens) extends CustomPainter {
  this : super(repaint: lens);

  @override
  void paint(Canvas canvas, Size size) {
    if (lens.value.rect case final rect?) canvas.drawRect(rect, Paint());
  }

  @override
  bool shouldRepaint(_Mark oldDelegate) => oldDelegate.lens != lens;
}

/// Shows on, once its child is gone, the layer it was drawn in.
class const _Kept({super.child}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderKept();
}

class _RenderKept() extends RenderProxyBox {
  final LayerHandle<OffsetLayer> _last = LayerHandle<OffsetLayer>();

  @override
  set child(RenderBox? value) {
    if (value == null) _last.layer = child?.debugLayer as OffsetLayer?;
    super.child = value;
  }

  @override
  void performLayout() {
    super.performLayout();
    if (child == null) size = constraints.constrain(const Size(70, 14));
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child != null) return super.paint(context, offset);
    context.addLayer(_last.layer!..offset = offset);
  }

  @override
  void dispose() {
    _last.layer = null;
    super.dispose();
  }
}

class const _Above(final double at) extends CustomClipper<Rect> {
  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width, at);

  @override
  bool shouldReclip(_Above old) => old.at != at;
}

class _Images(final List<(Image, double, double)> images)
    extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    for (final (image, left, opacity) in images) {
      canvas.drawImage(
        image,
        Offset(left, 0),
        Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
      );
    }
  }

  @override
  bool shouldRepaint(_Images oldDelegate) => true;
}

/// A mark at [left], none where that is negative.
class _MovedMark(final ValueNotifier<double> left) extends CustomPainter {
  this : super(repaint: left);

  @override
  void paint(Canvas canvas, Size size) {
    if (left.value < 0) return;
    canvas.drawRect(
      Rect.fromLTWH(left.value, 0, 30, 30),
      Paint()..color = const Color(0xFF008800),
    );
  }

  @override
  bool shouldRepaint(_MovedMark old) => old.left != left;
}

/// As far as [radius] around the middle.
class _Around(final double radius) extends CustomClipper<Rect> {
  @override
  Rect getClip(Size size) =>
      Rect.fromCircle(center: size.center(Offset.zero), radius: radius);

  @override
  bool shouldReclip(_Around old) => old.radius != radius;
}
