// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass and
// copies draw on Impeller only.
//
// A color matrix that moves red, green and blue by one amount, as a card's fill
// on glass does, shifts the frame in place: toward white on every GPU, toward
// black where the GPU blends with what its pass has drawn. It has to look as
// the same matrix read from the backdrop does, wherever it lies, and cost the
// glass under it nothing.
@Tags(['composer'])
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/composer_install.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_filter_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/color_shift.dart';

import 'shared.dart';
import 'submitted_scene_binding.dart';

const _size = Size(400, 600);

List<double> _shift(double red, [double? green, double? blue]) => [
  1, 0, 0, 0, red, //
  0, 1, 0, 0, green ?? red, //
  0, 0, 1, 0, blue ?? red, //
  0, 0, 0, 1, 0, //
];

LiquidGlassFilterEffect _known(List<double> matrix) =>
    LiquidGlassFilterEffect.colorMatrix(matrix);

LiquidGlassFilterEffect _read(List<double> matrix) =>
    LiquidGlassFilterEffect.image(ui.ColorFilter.matrix(matrix), reach: 0);

class _Page extends CustomPainter {
  const _Page();

  @override
  void paint(Canvas canvas, Size size) {
    for (var row = 0; row * 17.0 < size.height; row++) {
      canvas.drawRect(
        Rect.fromLTWH(0, row * 17.0, size.width, 17),
        Paint()
          ..color = Color.fromARGB(255, row * 37 % 256, row * 91 % 256, 40),
      );
    }
  }

  @override
  bool shouldRepaint(_Page old) => false;
}

typedef _Around = Widget Function(Widget child);

Widget _plain(Widget child) => child;

// A page that scrolls, a sheet of glass over it with two cards of [effect]
// that each hold a label, and where [button] glass over the first card.
Widget _scene(
  LiquidGlassFilterEffect effect, {
  ScrollController? scroll,
  _Around around = _plain,
  bool button = false,
  Offset at = const Offset(30.3, 20.4),
  bool label = true,
}) {
  Widget card(double top) => Positioned(
    left: at.dx,
    top: top,
    width: 140,
    height: 60,
    child: ClipRSuperellipse(
      borderRadius: BorderRadius.circular(16),
      child: LiquidGlassBackdropFilter(
        effect: effect,
        child: Center(
          child: label
              ? const SizedBox(
                  width: 60,
                  height: 10,
                  child: ColoredBox(color: Color(0xFFFFFFFF)),
                )
              : null,
        ),
      ),
    ),
  );
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        Positioned.fill(
          child: ListView(
            controller: scroll,
            children: const [
              RepaintBoundary(
                child: CustomPaint(painter: _Page(), size: Size(200, 1200)),
              ),
            ],
          ),
        ),
        Positioned.fill(
          left: 10,
          top: 40,
          right: 10,
          child: LiquidGlassLayer(
            child: LiquidGlass(
              shape: const LiquidRoundedSuperellipse(radius: 24),
              child: around(
                Stack(children: [card(at.dy), card(at.dy + 80)]),
              ),
            ),
          ),
        ),
        if (button)
          const Positioned(
            left: 100,
            top: 80,
            width: 60,
            height: 50,
            child: LiquidGlassLayer(
              child: LiquidGlass(
                shape: LiquidRoundedSuperellipse(radius: 20),
                child: SizedBox.expand(),
              ),
            ),
          ),
      ],
    ),
  );
}

void main() {
  final binding = SubmittedSceneBinding();

  setUp(() => debugLiquidGlassReadsCopies = true);
  tearDown(() => GlassComposer.debugOnPlan = null);

  Future<Uint8List> shown(
    WidgetTester tester,
    Widget scene, {
    double scrolledTo = 0,
    ScrollController? scroll,
  }) async {
    binding.captureView(tester, _size, devicePixelRatio: 2);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(scene);
    await tester.pump();
    return binding.bytesOf(tester, () async {
      if (scroll != null) scroll.jumpTo(scrolledTo);
      tester.binding.scheduleForcedFrame();
      await tester.pump();
    });
  }

  bool shiftsInPlace(WidgetTester tester) => tester.layers
      .whereType<LiquidGlassBackdropFilterLayer>()
      .every((layer) => layer.shiftInPlace != null);

  Future<void> expectSame(
    WidgetTester tester,
    List<double> matrix, {
    required bool inPlace,
    _Around around = _plain,
    bool button = false,
    double scrolledTo = 0,
    Offset at = const Offset(30.3, 20.4),
    int within = 2,
  }) async {
    Future<Uint8List> of(LiquidGlassFilterEffect effect) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      return shown(
        tester,
        _scene(
          effect,
          scroll: scroll,
          around: around,
          button: button,
          at: at,
        ),
        scroll: scroll,
        scrolledTo: scrolledTo,
      );
    }

    final known = await of(_known(matrix));
    expect(shiftsInPlace(tester), inPlace);
    final none = await of(_known(_shift(0)));
    final read = await of(_read(matrix));
    expect(largestDifference(read, none), greaterThan(12));
    expect(largestDifference(known, read), lessThanOrEqualTo(within));
  }

  testWidgets('a matrix that shifts to white or to black looks as the backdrop '
      'read through it', (tester) async {
    for (final levels in [22.0, -22.0, 90.0, -90.0]) {
      final matrix = _shift(levels);
      await expectSame(tester, matrix, inPlace: true);
      await expectSame(tester, matrix, inPlace: true, scrolledTo: 7);
    }
  }, skip: skipProperGlassTests);

  test('a shift to black is a matrix of one, level for level', () async {
    const all = Rect.fromLTWH(0, 0, 256, 6);
    Future<Uint8List> of(void Function(Canvas canvas) paint) async {
      final recorder = ui.PictureRecorder();
      paint(Canvas(recorder));
      final image = recorder.endRecording().toImageSync(256, 6);
      return (await image.toByteData())!.buffer.asUint8List();
    }

    void levels(Canvas canvas) {
      for (var level = 0; level < 256; level++) {
        canvas.drawRect(
          Rect.fromLTWH(level.toDouble(), 0, 1, 6),
          Paint()..color = Color.fromARGB(255, level, 255 - level, level ~/ 2),
        );
      }
    }

    final recorder = ui.PictureRecorder();
    levels(Canvas(recorder));
    final image = recorder.endRecording().toImageSync(256, 6);
    for (final by in [-15.3, -7.65, -60.0, -200.0, -0.3]) {
      final shifted = await of((canvas) {
        levels(canvas);
        final shift = ColorShift()..levels = by;
        canvas.drawPicture(shift.over(all));
        shift.dispose();
      });
      final filtered = await of(
        (canvas) => canvas.drawImage(
          image,
          Offset.zero,
          Paint()..colorFilter = ColorFilter.matrix(_shift(by)),
        ),
      );
      expect(largestDifference(shifted, filtered), 0, reason: '$by');
    }
  }, skip: skipProperGlassTests);

  testWidgets('with no composer too, where the read lies on whole pixels, as '
      'the engine shifts one that does not', (tester) async {
    debugUninstallGlassComposer();
    addTearDown(installLiquidGlassComposer);
    for (final levels in [22.0, -22.0]) {
      await expectSame(
        tester,
        _shift(levels),
        inPlace: true,
        at: const Offset(30, 20),
      );
    }
  }, skip: skipProperGlassTests);

  testWidgets('scaled and turned it shifts what it lies over, and nothing '
      'else', (tester) async {
    Widget scene(double levels) => _scene(
      _known(_shift(levels)),
      around: (child) => Transform.rotate(
        angle: 0.1,
        child: Transform.scale(scale: 0.9, child: child),
      ),
    );
    final none = await shown(tester, scene(0));
    final lit = await shown(tester, scene(22));
    expect(shiftsInPlace(tester), isTrue);
    final dimmed = await shown(tester, scene(-22));
    expect(shiftsInPlace(tester), isTrue);
    final card = tester.renderObject<RenderBox>(
      find.byType(LiquidGlassBackdropFilter).first,
    );
    for (final (at, by) in [
      (const Offset(20, 10), 22),
      (const Offset(120, 10), 22),
      (const Offset(20, 50), 22),
      (const Offset(70, 57), 22),
      (const Offset(1, 1), 0),
      (const Offset(-4, 30), 0),
      (const Offset(70, 64), 0),
    ]) {
      final point = card.localToGlobal(at) * 2;
      final i = (point.dy.floor() * _size.width.round() + point.dx.floor()) * 4;
      for (var c = i; c < i + 3; c++) {
        expect(
          lit[c] - none[c],
          inInclusiveRange(math.min(by, 255 - none[c]) - 1, by + 1),
          reason: '$at',
        );
        expect(
          none[c] - dimmed[c],
          inInclusiveRange(math.min(by, none[c]) - 1, by + 1),
          reason: '$at',
        );
      }
    }
  }, skip: skipProperGlassTests);

  testWidgets('glass over it shows it', (tester) async {
    for (final levels in [60.0, -60.0]) {
      for (final scrolledTo in [0.0, 5.0]) {
        await expectSame(
          tester,
          _shift(levels),
          inPlace: true,
          button: true,
          scrolledTo: scrolledTo,
          within: 4,
        );
      }
    }
  }, skip: skipProperGlassTests);

  testWidgets('in a layer that fades it reads the backdrop, as there is '
      'nothing to shift', (tester) async {
    for (final levels in [60.0, -60.0]) {
      await expectSame(
        tester,
        _shift(levels),
        inPlace: false,
        around: (child) => Opacity(opacity: 0.5, child: child),
      );
    }
  }, skip: skipProperGlassTests);

  testWidgets('a shift to black reads the backdrop on a GPU that blends with '
      'no pass of its own', (tester) async {
    ColorShift.debugBlendsInPass = false;
    addTearDown(() => ColorShift.debugBlendsInPass = null);
    await expectSame(tester, _shift(-22), inPlace: false);
    await expectSame(tester, _shift(22), inPlace: true);
  }, skip: skipProperGlassTests);

  testWidgets('the first shift to black asks what the GPU does, wherever full '
      'glass draws, and one to white does not', (tester) async {
    ColorShift.asked = false;
    await tester.pumpWidget(_scene(_known(_shift(22))));
    expect(ColorShift.asked, isFalse);
    await tester.pumpWidget(_scene(_known(_shift(-22))));
    expect(ColorShift.asked, isTrue);
  }, skip: skipProperGlassTests);

  for (final (name, matrix) in [
    ('adds a hue', _shift(30, 10, 0)),
    ('scales', [0.8, ..._shift(30).skip(1)]),
  ]) {
    testWidgets('a matrix that $name reads the backdrop', (tester) async {
      await expectSame(tester, matrix, inPlace: false);
    }, skip: skipProperGlassTests);
  }

  testWidgets('no fill reads a copy, and the glass under it reads the page in '
      'place while it moves', (tester) async {
    Future<GlassPlan> moving(LiquidGlassFilterEffect effect) async {
      useView(tester, _size);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      GlassPlan? plan;
      GlassComposer.debugOnPlan = (_, next) => plan = next;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_scene(effect, scroll: scroll));
      for (var i = 0; i < 8; i++) {
        scroll.jumpTo(scroll.offset + 3);
        await tester.pump();
      }
      return plan!;
    }

    final read = await moving(_read(_shift(22)));
    expect(read.reads, hasLength(greaterThan(1)));
    expect(read.reads.first.source, isA<ImageRead>());
    for (final levels in [22.0, -22.0]) {
      final shifted = await moving(_known(_shift(levels)));
      expect(shifted.reads, hasLength(1));
      expect(shifted.reads.single.source, isA<SceneRead>());
    }
  }, skip: skipProperGlassTests);

  testWidgets('glass over a fill shows what the fill turns to, comes and goes '
      'from under it, read from an image too', (tester) async {
    binding.captureView(tester, _size, devicePixelRatio: 2);
    debugGlassPolicy = const PlanPolicy(
      imagePasses: 0.5,
      finishAfter: Duration.zero,
    );
    addTearDown(() => debugGlassPolicy = const PlanPolicy());
    const at = Offset(30.3, 20.4);
    for (final (from, to) in [
      ((22.0, at), (60.0, at)),
      ((60.0, at), (0.0, at)),
      ((0.0, at), (60.0, at)),
      ((60.0, at), (60.0, const Offset(30.3, 34.4))),
      ((60.0, const Offset(30.3, 150)), (60.0, at)),
    ]) {
      Widget scene((double, Offset) card) => OpaqueGround(
        color: const Color(0xFF404040),
        child: _scene(
          _known(_shift(card.$1)),
          button: true,
          at: card.$2,
          label: false,
        ),
      );
      Future<Uint8List> settled() async {
        for (var i = 0; i < 6; i++) {
          tester.binding.scheduleForcedFrame();
          await tester.pump();
        }
        return binding.bytesOf(tester, () async {
          tester.binding.scheduleForcedFrame();
          await tester.pump();
        });
      }

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(scene(from));
      await settled();
      final next = await binding.bytesOf(
        tester,
        () => tester.pumpWidget(scene(to)),
      );
      final rested = await settled();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(scene(to));
      final fresh = await settled();
      expect(largestDifference(next, fresh), lessThanOrEqualTo(4));
      expect(largestDifference(rested, fresh), lessThanOrEqualTo(1));
    }
  }, skip: skipProperGlassTests);

  group('beside glass alike that lies under the fill, glass over it shows', () {
    Widget glass(double left) => Positioned(
      left: left,
      top: 40,
      width: 60,
      height: 60,
      child: const LiquidGlassLayer(
        child: LiquidGlass(
          shape: LiquidRoundedSuperellipse(radius: 20),
          child: SizedBox.expand(),
        ),
      ),
    );
    Widget scene(List<Widget> between) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _Page())),
          glass(10),
          ...between,
          glass(110),
        ],
      ),
    );
    Widget fill(
      LiquidGlassFilterEffect effect, {
      double height = 120,
      Widget child = const SizedBox.expand(),
    }) => Positioned(
      left: 100,
      top: 20,
      width: 90,
      height: height,
      child: LiquidGlassBackdropFilter(effect: effect, child: child),
    );

    testWidgets('the fill', (tester) async {
      final [known, read] = [
        for (final effect in [_known(_shift(60)), _read(_shift(60))])
          await shown(tester, scene([fill(effect)])),
      ];
      expect(largestDifference(known, read), lessThanOrEqualTo(4));
    }, skip: skipProperGlassTests);

    testWidgets('what lies in the fill and past it', (tester) async {
      const label = ColoredBox(color: Color(0xFF2040FF));
      final inside = await shown(
        tester,
        scene([
          fill(
            _known(_shift(60)),
            height: 10,
            child: Transform.translate(
              offset: const Offset(0, 30),
              child: const SizedBox(width: 90, height: 10, child: label),
            ),
          ),
        ]),
      );
      final after = await shown(
        tester,
        scene([
          fill(_known(_shift(60)), height: 10),
          const Positioned(
            left: 100,
            top: 50,
            width: 90,
            height: 10,
            child: label,
          ),
        ]),
      );
      expect(largestDifference(inside, after), lessThanOrEqualTo(4));
    }, skip: skipProperGlassTests);
  });
}
