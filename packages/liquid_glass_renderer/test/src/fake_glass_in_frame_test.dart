// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass over a
// copy is drawn by a runtime effect, which only Impeller draws. Without them
// the test skips.
//
// Fake glass draws its filter over a copy in the frame where an image of one
// would not do: over a video, whose frames the app hears nothing of, and over a
// page that moves. It draws there what it draws from an image.
@Tags(['composer'])
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

const _view = Size(200, 160);

const _regular = GlassOptics.ios27Regular();
const _clear = GlassOptics.ios27Regular(blur: 0);

Widget _glass(
  Rect rect, {
  GlassOptics settings = _regular,
  LiquidShape shape = const LiquidRoundedSuperellipse(radius: 20),
  bool fake = true,
  int shapes = 1,
  double? blend,
}) {
  final row = Row(
    spacing: 6,
    children: [
      for (var i = 0; i < shapes; i++)
        Expanded(
          child: RawGlass(shape: shape, child: const SizedBox.expand()),
        ),
    ],
  );
  return Positioned.fromRect(
    rect: rect,
    child: RepaintBoundary(
      child: RawGlassLayer(
        fake: fake,
        settings: settings,
        child: blend == null
            ? row
            : LiquidGlassBlendGroup(blend: blend, child: row),
      ),
    ),
  );
}

class _Rows(
  final double shift, {
  final bool ground = true,
  final double every = 10,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (ground) {
      canvas.drawColor(const Color(0xFF70F010), BlendMode.src);
    }
    for (var row = 0; row < size.height / every; row++) {
      canvas.drawRect(
        Rect.fromLTWH(
          8.0 + shift + row * 6,
          row * every + shift,
          120,
          every / 2,
        ),
        Paint()..color = Color(0xFF000000 | (row * 0x3A7F51 & 0xFFFFFF)),
      );
    }
  }

  @override
  bool shouldRepaint(_Rows old) =>
      old.shift != shift || old.ground != ground || old.every != every;
}

Widget _page(List<Widget> glass, {Widget? under}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: under ?? CustomPaint(painter: _Rows(0)),
        ),
      ),
      ...glass,
    ],
  ),
);

void main() {
  late LiquidGlassFrameReport report;
  void hear(LiquidGlassFrameReport heard) => report = heard;
  setUp(() {
    debugLiquidGlassReadsCopies = true;
    LiquidGlassFrameReports.addListener(hear);
  });
  tearDown(() => LiquidGlassFrameReports.removeListener(hear));

  List<LiquidGlassReadSource> sources() => [
    for (final read in report.reads) read.source,
  ];

  for (final (name, settings) in [
    ('frosted', _regular),
    ('clear', _clear),
  ]) {
    testWidgets('$name fake glass over a video reads its copy', (tester) async {
      await tester.runAsync(precacheLiquidGlass);
      useView(tester, _view * 3, pixelRatio: 3);
      final glass = _glass(
        const Rect.fromLTWH(40, 40, 120, 40),
        settings: settings,
      );
      await tester.pumpWidget(
        _page([glass], under: const Texture(textureId: 7)),
      );
      expect(sources(), [LiquidGlassReadSource.scene]);
      expect(report.imagesDrawn, 0);
    }, skip: skipProperGlassTests);
  }

  testWidgets('fake glass over a page that moves draws no image a frame', (
    tester,
  ) async {
    await tester.runAsync(precacheLiquidGlass);
    useView(tester, _view * 3, pixelRatio: 3);
    var images = 0;
    for (var i = 0; i < 12; i++) {
      await tester.pumpWidget(
        _page([
          _glass(const Rect.fromLTWH(40, 40, 120, 40)),
        ], under: CustomPaint(painter: _Rows(i * 1.7))),
      );
      if (i > 0) images += report.imagesDrawn;
    }
    expect(images, 0);
    expect(sources(), [LiquidGlassReadSource.scene]);
  }, skip: skipProperGlassTests);

  Future<Uint8List> drawn(
    WidgetTester tester,
    Widget page,
    double pixelRatio,
    ReadForce force, {
    VoidCallback? change,
  }) async {
    debugGlassPolicy = PlanPolicy(forceSource: (_, _) => force);
    final view = CapturingView(
      tester,
      physicalSize: _view * pixelRatio,
      devicePixelRatio: pixelRatio,
    );
    await tester.pumpWidget(
      View(view: view, child: page),
      wrapWithView: false,
    );
    if (change != null) {
      change();
      await tester.pump();
    }
    expect(sources().toSet(), {
      switch (force) {
        ReadForce.scene => LiquidGlassReadSource.scene,
        ReadForce.image => LiquidGlassReadSource.image,
      },
    });
    final pixels = await view.bytes(tester);
    await tester.pumpWidget(const SizedBox());
    return pixels;
  }

  Future<void> expectAsFromImage(
    WidgetTester tester,
    Widget page, {
    required double pixelRatio,
    num within = 4,
  }) async {
    await tester.runAsync(precacheLiquidGlass);
    final image = await drawn(tester, page, pixelRatio, ReadForce.image);
    final scene = await drawn(tester, page, pixelRatio, ReadForce.scene);
    expect(largestDifference(scene, image), lessThanOrEqualTo(within));
  }

  const wide = Rect.fromLTWH(20.3, 30.3, 150, 60);
  final pages = <String, Widget>{
    'a rounded glass': _page([_glass(wide)]),
    'an oval': _page([_glass(wide, shape: const LiquidOval())]),
    'a rounded rectangle': _page([
      _glass(wide, shape: const LiquidRoundedRectangle(radius: 9)),
    ]),
    'three shapes of one layer': _page([_glass(wide, shapes: 3)]),
    'shapes that run together': _page([_glass(wide, shapes: 2, blend: 20)]),
    'glass past two edges of the screen': _page([
      _glass(const Rect.fromLTWH(-30.4, -20.6, 120, 60)),
    ]),
    'glass past the other two': _page([
      _glass(const Rect.fromLTWH(120.4, 110.2, 120, 90)),
    ]),
    'clipped glass': _page([
      Positioned.fill(
        child: ClipRect(
          clipper: const KeepsRect(Rect.fromLTRB(50, 20, 130, 74)),
          child: Stack(children: [_glass(wide)]),
        ),
      ),
    ]),
    'glass whose layer lies outside the clip': _page([
      Positioned.fromRect(
        rect: wide,
        child: RepaintBoundary(
          child: RawGlassLayer(
            fake: true,
            settings: _regular,
            child: ClipRect(
              clipper: const KeepsRect(Rect.fromLTRB(30.3, 10.4, 111.6, 41.2)),
              child: RawGlass(
                shape: const LiquidRoundedSuperellipse(radius: 20),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    ]),
    'pressed glass': _page([
      Positioned.fill(
        child: Transform.scale(
          scale: 0.964,
          child: Stack(children: [_glass(wide)]),
        ),
      ),
    ]),
    'glass on a page with no ground': _page([
      _glass(wide),
    ], under: CustomPaint(painter: _Rows(0, ground: false))),
    'two glasses apart': _page([
      _glass(const Rect.fromLTWH(20.3, 10.3, 150, 50)),
      _glass(const Rect.fromLTWH(30.6, 90.7, 130, 50)),
    ]),
  };
  for (final MapEntry(key: name, value: page) in pages.entries) {
    for (final pixelRatio in const [1.0, 2.625, 3.0]) {
      testWidgets('$name draws in the frame what it draws from an image at a '
          'pixel ratio of $pixelRatio', (tester) async {
        await expectAsFromImage(tester, page, pixelRatio: pixelRatio);
      }, skip: skipProperGlassTests);
    }
  }

  testWidgets('glass that scrolls in its layer draws in the frame what it '
      'draws from an image', (tester) async {
    await tester.runAsync(precacheLiquidGlass);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final page = _page([
      Padding(
        padding: const EdgeInsets.fromLTRB(20.3, 30.4, 40, 50),
        child: RawGlassLayer(
          fake: true,
          settings: _regular,
          child: ListView(
            controller: scroll,
            padding: EdgeInsets.zero,
            children: const [
              SizedBox(height: 40),
              SizedBox(
                height: 60,
                child: RawGlass(
                  shape: LiquidRoundedSuperellipse(radius: 20),
                  child: SizedBox.expand(),
                ),
              ),
              SizedBox(height: 90),
            ],
          ),
        ),
      ),
    ]);
    Future<Uint8List> scrolled(ReadForce force) => drawn(
      tester,
      page,
      2.625,
      force,
      change: () => scroll.jumpTo(62.3),
    );
    final image = await scrolled(ReadForce.image);
    final scene = await scrolled(ReadForce.scene);
    expect(largestDifference(scene, image), lessThanOrEqualTo(4));
  }, skip: skipProperGlassTests);

  testWidgets('clear glass draws in the frame what it draws from an image', (
    tester,
  ) async {
    await expectAsFromImage(
      tester,
      _page([_glass(const Rect.fromLTWH(20, 30, 150, 40), settings: _clear)]),
      pixelRatio: 2,
    );
  }, skip: skipProperGlassTests);

  // NEAR: under glass a frost is drawn at the pixels of that glass's copy, with
  // taps further apart than over its own copy (ReadLayout.residualAt): it
  // blurs a little less, 3 levels here on average, as an app's frost does.
  for (final fake in [true, false]) {
    testWidgets('${fake ? 'fake' : 'liquid'} glass shows the fake glass under '
        'it as the frame draws it', (tester) async {
      await tester.runAsync(precacheLiquidGlass);
      Widget page({bool lower = true}) => _page([
        if (lower) _glass(const Rect.fromLTWH(20.3, 20.3, 150, 110)),
        _glass(const Rect.fromLTWH(40.4, 40.4, 100, 70), fake: fake),
      ], under: CustomPaint(painter: _Rows(0, every: 24)));
      final image = await drawn(tester, page(), 2.625, ReadForce.image);
      final scene = await drawn(tester, page(), 2.625, ReadForce.scene);
      final alone = await drawn(
        tester,
        page(lower: false),
        2.625,
        ReadForce.scene,
      );
      double apart(Uint8List a, Uint8List b) {
        var sum = 0;
        for (var y = 120; y < 280; y++) {
          for (var x = 120; x < 350; x++) {
            final at = (y * 525 + x) * 4;
            sum += largestDifference(
              Uint8List.sublistView(a, at, at + 4),
              Uint8List.sublistView(b, at, at + 4),
            );
          }
        }
        return sum / (160 * 230);
      }

      expect(apart(scene, image), lessThan(4));
      expect(apart(scene, alone), greaterThan(20));
    }, skip: skipProperGlassTests);
  }

  for (final (name, settings) in [('frosted', _regular), ('clear', _clear)]) {
    testWidgets('$name fake glass that fades keeps to an image', (
      tester,
    ) async {
      await tester.runAsync(precacheLiquidGlass);
      useView(tester, _view * 3, pixelRatio: 3);
      for (var i = 1; i < 6; i++) {
        await tester.pumpWidget(
          _page([
            Positioned.fill(
              child: Opacity(
                opacity: math.min(1, i / 8),
                child: Stack(
                  children: [
                    _glass(
                      const Rect.fromLTWH(40, 40, 120, 40),
                      settings: settings,
                    ),
                  ],
                ),
              ),
            ),
          ], under: CustomPaint(painter: _Rows(i * 1.7))),
        );
      }
      expect(sources(), [LiquidGlassReadSource.image]);
    }, skip: skipProperGlassTests);
  }
}
