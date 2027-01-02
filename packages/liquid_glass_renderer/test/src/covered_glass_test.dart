// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass and
// copies draw on Impeller only.
//
// Glass over an image is drawn where the screen shows it: not under a fill
// that hides it, as a card's does, and not in what the image holds beside it.
// What shows has to stay as it was.
@Tags(['composer'])
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/rendering.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';

import 'hosted_band.dart';
import 'shared.dart';
import 'submitted_scene_binding.dart';

const _size = Size(400, 600);
const _sheet = Rect.fromLTRB(10, 40, 190, 290);

List<double> _matrix({double alpha = 1}) => [
  0.9, 0, 0, 0, -12, //
  0, 0.9, 0, 0, -12, //
  0, 0, 0.9, 0, -12, //
  0, 0, 0, alpha, 0, //
];

// What the renderer knows hides what lies under it, and the same filter told
// as one it knows nothing of.
LiquidGlassFilterEffect _known([List<double>? matrix]) =>
    LiquidGlassFilterEffect.colorMatrix(matrix ?? _matrix());

LiquidGlassFilterEffect _unknown([List<double>? matrix]) =>
    LiquidGlassFilterEffect.image(
      ui.ColorFilter.matrix(matrix ?? _matrix()),
      reach: 0,
    );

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

Widget _squircle(Widget child) =>
    ClipRSuperellipse(borderRadius: BorderRadius.circular(16), child: child);

Widget _glass({Widget child = const SizedBox.expand(), double radius = 24}) =>
    LiquidGlassLayer(
      child: LiquidGlass(
        shape: LiquidRoundedSuperellipse(radius: radius),
        child: child,
      ),
    );

typedef _Look = ({
  LiquidGlassFilterEffect effect,
  double scrolled,
  double raised,
  double cards,
});

// A page scrolled to `scrolled`, a sheet of glass over it raised by `raised`
// and in it two cards of `effect`, moved up in the sheet by `cards`.
Widget _scene(
  _Look look, {
  _Around clip = _squircle,
  _Around aroundCards = _plain,
  _Around aroundSheet = _plain,
  List<Widget> between = const [],
  List<Widget> beside = const [],
  List<Widget> overCards = const [],
  List<Widget> over = const [],
  bool ground = true,
}) {
  Widget card(double top, double height) => Positioned(
    left: 12.3,
    right: 12.4,
    top: top - look.cards,
    height: height,
    child: clip(
      LiquidGlassBackdropFilter(
        effect: look.effect,
        child: const Center(
          child: SizedBox(
            width: 60,
            height: 10,
            child: ColoredBox(color: Color(0xFFFFFFFF)),
          ),
        ),
      ),
    ),
  );
  final page = Stack(
    children: [
      Positioned(
        left: 0,
        right: 0,
        top: -look.scrolled,
        height: 1200,
        child: const RepaintBoundary(child: CustomPaint(painter: _Page())),
      ),
      Positioned.fromRect(
        rect: _sheet.shift(Offset(0, -look.raised)),
        child: aroundSheet(
          _glass(
            child: Stack(
              fit: StackFit.expand,
              children: [
                aroundCards(
                  ClipRect(
                    child: Stack(
                      children: [
                        ...between,
                        card(20.4, 90),
                        card(130.2, 60),
                        ...beside,
                      ],
                    ),
                  ),
                ),
                ...overCards,
              ],
            ),
          ),
        ),
      ),
      ...over,
    ],
  );
  return Directionality(
    textDirection: TextDirection.ltr,
    child: ground
        ? OpaqueGround(color: const Color(0xFF404040), child: page)
        : page,
  );
}

// Erases what the sheet holds along its top, as a scroll edge does, and a strip
// of it along the bottom.
Widget _faded(Widget child) => SeededMasked(
  fades: [
    for (final (top, height, alpha) in [(0.0, 45.3, 0x99), (240.7, 9.3, 0xFF)])
      LiquidGlassMaskFade(
        rect: Rect.fromLTWH(0, top, _sheet.width, height),
        shader: ui.Gradient.linear(
          Offset.zero,
          Offset(0, height),
          [Color.fromARGB(alpha, 0, 0, 0), const Color(0x33000000)],
        ),
      ),
  ],
  child: child,
);

LiquidGlassFrostBand _hard({double presence = 1}) => LiquidGlassFrostBand.hard(
  sigma: 4.2,
  edge: AxisDirection.up,
  fadeColor: const Color(0x00FFFFFF),
  lineColor: const Color(0x1A000000),
  saturation: 1.25,
  lighten: 0.03,
  frostStart: 0.09,
  frostFloor: 0.25,
  presence: presence,
);

double _area(Rect rect) => rect.width * rect.height;

// Drawn through a color filter over an image, a level that comes out halfway
// between two still turns to one or the other with what lies under it, however
// opaque it is.
final Matcher _alike = lessThanOrEqualTo(1);

void main() {
  final binding = SubmittedSceneBinding();
  GlassPlan? plan;
  LiquidGlassFrameReport? report;
  void note(LiquidGlassFrameReport next) => report = next;

  setUp(() {
    debugLiquidGlassReadsCopies = true;
    GlassComposer.debugOnPlan = (_, next) => plan = next;
    LiquidGlassFrameReports.addListener(note);
  });
  tearDown(() {
    LiquidGlassFrameReports.removeListener(note);
    GlassComposer.debugOnPlan = null;
    debugGlassPolicy = const PlanPolicy();
  });

  double covered() => [
    for (final read in plan!.reads) ...read.covered,
  ].fold(0, (sum, box) => sum + _area(box.rect));

  int glassPixels() => report!.work[LiquidGlassPassKind.glass]?.pixels ?? 0;

  const steps = [
    (0.0, 0.0, 0.0),
    (3.0, 0.0, 0.0),
    (3.0, 0.0, 6.4),
    (5.0, 7.3, 6.4),
    (5.0, 7.3, 31.0),
    (9.0, 12.0, 31.0),
  ];

  // Each of [steps] drawn with fills the renderer knows to hide what lies under
  // them and with ones it knows nothing of, which have to look alike: the
  // pixels hidden, and the glass pixels each drew in the last step.
  Future<({double covered, int known, int unknown})> expectSame(
    WidgetTester tester,
    Widget Function(_Look look) scene, {
    double devicePixelRatio = 2,
  }) async {
    binding.captureView(tester, _size, devicePixelRatio: devicePixelRatio);
    Future<(List<Uint8List>, double, int)> of(
      LiquidGlassFilterEffect effect,
    ) async {
      await tester.pumpWidget(const SizedBox());
      final frames = <Uint8List>[];
      for (final (scrolled, raised, cards) in steps) {
        frames.add(
          await binding.bytesOf(
            tester,
            () => tester.pumpWidget(
              scene((
                effect: effect,
                scrolled: scrolled,
                raised: raised,
                cards: cards,
              )),
            ),
          ),
        );
      }
      return (frames, covered(), glassPixels());
    }

    final (known, hidden, knownPixels) = await of(_known());
    final (unknown, none, unknownPixels) = await of(_unknown());
    expect(none, 0);
    for (final (i, frame) in known.indexed) {
      expect(largestDifference(frame, unknown[i]), _alike, reason: 'step $i');
    }
    return (covered: hidden, known: knownPixels, unknown: unknownPixels);
  }

  for (final dpr in [2.0, 2.625]) {
    testWidgets('glass under cards shows as it did at $dpr and draws nothing '
        'under them', (tester) async {
      final (covered: hidden, :known, :unknown) = await expectSame(
        tester,
        _scene,
        devicePixelRatio: dpr,
      );
      expect(hidden, greaterThan(_area(_sheet) * dpr * dpr / 3));
      expect(unknown - known, hidden);
    }, skip: skipProperGlassTests);
  }

  for (final (name, _Around clip) in [
    (
      'a round clip',
      (child) =>
          ClipRRect(borderRadius: BorderRadius.circular(16), child: child),
    ),
    ('no clip', _plain),
    (
      'a clip that scales with what it holds',
      (child) => Transform.scale(scale: 0.93, child: _squircle(child)),
    ),
    (
      'a clip under a repaint boundary',
      (child) => RepaintBoundary(child: _squircle(child)),
    ),
  ]) {
    testWidgets('glass draws nothing under cards in $name', (tester) async {
      final (covered: hidden, :known, :unknown) = await expectSame(
        tester,
        (look) => _scene(look, clip: clip),
      );
      expect(hidden, greaterThan(0));
      expect(unknown - known, hidden);
    }, skip: skipProperGlassTests);
  }

  for (final dpr in [2.0, 2.625]) {
    testWidgets('glass draws nothing under cards in a mask at $dpr but where '
        'the mask fades them', (tester) async {
      final (covered: hidden, :known, :unknown) = await expectSame(
        tester,
        (look) => _scene(look, aroundCards: _faded),
        devicePixelRatio: dpr,
      );
      expect(hidden, greaterThan(_area(_sheet) * dpr * dpr / 8));
      expect(unknown - known, hidden);
    }, skip: skipProperGlassTests);
  }

  testWidgets('and where the mask starts from what lies under it, for a filter '
      'in it that reads the screen', (tester) async {
    final (covered: hidden, :known, :unknown) = await expectSame(
      tester,
      (look) => _scene(
        look,
        aroundCards: _faded,
        beside: [
          Positioned(
            left: 40,
            top: 70,
            width: 60,
            height: 90,
            child: ClipRect(
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ],
      ),
    );
    expect(
      tester.layers.whereType<LiquidGlassSeededMaskLayer>().single.debugSeeded,
      isTrue,
    );
    expect(hidden, greaterThan(0));
    expect(unknown - known, hidden);
  }, skip: skipProperGlassTests);

  testWidgets('and scaled with its cards', (tester) async {
    final (covered: hidden, :known, :unknown) = await expectSame(
      tester,
      (look) => _scene(
        look,
        aroundSheet: (child) => Transform.scale(scale: 0.95, child: child),
      ),
    );
    expect(hidden, greaterThan(0));
    expect(unknown - known, hidden);
  }, skip: skipProperGlassTests);

  testWidgets('glass over a card, and over it and the sheet, shows both', (
    tester,
  ) async {
    final (covered: hidden, known: _, unknown: _) = await expectSame(
      tester,
      (look) => _scene(
        look,
        over: [
          Positioned(
            left: 60,
            top: 90,
            width: 60,
            height: 40,
            child: _glass(radius: 20),
          ),
          Positioned(
            left: 130,
            top: 120,
            width: 70,
            height: 40,
            child: _glass(radius: 20),
          ),
        ],
      ),
    );
    expect(hidden, greaterThan(0));
  }, skip: skipProperGlassTests);

  group('a scroll edge on glass,', () {
    // Each of [steps] under [band], and the pixels of the glass it hides.
    Future<(List<Uint8List>, double)> under(
      WidgetTester tester,
      LiquidGlassFrostBand band, {
      double devicePixelRatio = 2,
    }) async {
      binding.captureView(tester, _size, devicePixelRatio: devicePixelRatio);
      await tester.pumpWidget(const SizedBox());
      final frames = <Uint8List>[];
      for (final (scrolled, raised, cards) in steps) {
        final scene = _scene(
          (
            effect: _unknown(),
            scrolled: scrolled,
            raised: raised,
            cards: cards,
          ),
          aroundCards: _faded,
          overCards: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 45.3,
              child: HostedBand(band, paintsOverAt: devicePixelRatio),
            ),
          ],
        );
        frames.add(
          await binding.bytesOf(tester, () => tester.pumpWidget(scene)),
        );
      }
      return (frames, covered());
    }

    for (final dpr in [2.0, 2.625]) {
      testWidgets(
        'hard, shows as it did at $dpr and hides the glass under it',
        (
          tester,
        ) async {
          final (frames, hidden) = await under(
            tester,
            _hard(),
            devicePixelRatio: dpr,
          );
          // There but for less than a level.
          final (whole, none) = await under(
            tester,
            _hard(presence: 0.9999),
            devicePixelRatio: dpr,
          );
          expect(none, 0);
          for (final (i, frame) in frames.indexed) {
            expect(
              largestDifference(frame, whole[i]),
              _alike,
              reason: 'step $i',
            );
          }
          expect(hidden, greaterThan(_sheet.width * 25 * dpr * dpr));
        },
        skip: skipProperGlassTests,
      );
    }

    testWidgets('soft, hides nothing', (tester) async {
      final (_, hidden) = await under(
        tester,
        const LiquidGlassFrostBand.soft(
          sigma: 4.2,
          edge: AxisDirection.up,
          fadeColor: Color(0x00FFFFFF),
          fadeStart: 0.3,
        ),
      );
      expect(hidden, 0);
    }, skip: skipProperGlassTests);
  });

  group('glass is drawn whole under', () {
    Future<void> expectWhole(
      WidgetTester tester,
      Widget Function(_Look look) scene,
    ) async {
      final (covered: hidden, known: _, unknown: _) = await expectSame(
        tester,
        scene,
      );
      expect(hidden, 0);
    }

    testWidgets('a card cut to a path', (tester) async {
      await expectWhole(
        tester,
        (look) => _scene(
          look,
          clip: (child) => ClipPath(clipper: const _Notched(), child: child),
        ),
      );
    }, skip: skipProperGlassTests);

    testWidgets('cards that fade', (tester) async {
      await expectWhole(
        tester,
        (look) => _scene(
          look,
          aroundCards: (child) => Opacity(opacity: 0.6, child: child),
        ),
      );
    }, skip: skipProperGlassTests);

    testWidgets('cards over a page that is not said to be opaque', (
      tester,
    ) async {
      await expectWhole(tester, (look) => _scene(look, ground: false));
    }, skip: skipProperGlassTests);

    testWidgets('cards painted after a filter that reads the screen beside '
        'them', (tester) async {
      await expectWhole(
        tester,
        (look) => _scene(
          look,
          between: [
            Positioned(
              left: 12.3,
              right: 12.4,
              top: 200,
              height: 40,
              child: ClipRect(
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ],
        ),
      );
    }, skip: skipProperGlassTests);
  });

  testWidgets('a fill that lets some of what lies under it through hides '
      'nothing', (tester) async {
    binding.captureView(tester, _size, devicePixelRatio: 2);
    for (final (matrix, hides) in [
      (_matrix(alpha: 0.7), false),
      (_matrix(), true),
    ]) {
      await tester.pumpWidget(const SizedBox());
      for (final (scrolled, raised, cards) in steps) {
        await tester.pumpWidget(
          _scene((
            effect: _known(matrix),
            scrolled: scrolled,
            raised: raised,
            cards: cards,
          )),
        );
      }
      expect(covered() > 0, hides);
    }
  }, skip: skipProperGlassTests);

  testWidgets('at rest, from an image and finished, the glass shows the same '
      'beside the cards, and as they move over it again', (tester) async {
    binding.captureView(tester, _size, devicePixelRatio: 2);
    debugGlassPolicy = const PlanPolicy(
      imagePasses: 0.5,
      finishAfter: Duration.zero,
    );
    Widget scene(LiquidGlassFilterEffect effect, double cards) =>
        _scene((effect: effect, scrolled: 0, raised: 0, cards: cards));
    Future<List<Uint8List>> of(LiquidGlassFilterEffect effect) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(scene(effect, 0));
      for (var i = 0; i < 12; i++) {
        tester.binding.scheduleForcedFrame();
        await tester.pump();
      }
      return [
        await binding.bytesOf(tester, () async {
          tester.binding.scheduleForcedFrame();
          await tester.pump();
        }),
        for (final cards in [8.0, 13.2])
          await binding.bytesOf(
            tester,
            () => tester.pumpWidget(scene(effect, cards)),
          ),
      ];
    }

    final known = await of(_known());
    expect(report!.work, contains(LiquidGlassPassKind.finished));
    expect(covered(), greaterThan(0));
    final unknown = await of(_unknown());
    for (final (i, frame) in known.indexed) {
      expect(largestDifference(frame, unknown[i]), _alike, reason: 'frame $i');
    }
  }, skip: skipProperGlassTests);

  testWidgets('an image of glass holds what a card painted over it hides on '
      'the screen', (tester) async {
    debugPlansImagesAsFrames = false;
    addTearDown(() => debugPlansImagesAsFrames = true);
    binding.captureView(tester, _size, devicePixelRatio: 2);
    const sheet = Key('sheet');
    Future<RgbaImage> of(LiquidGlassFilterEffect effect) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: OpaqueGround(
            color: const Color(0xFF404040),
            child: Stack(
              children: [
                const Positioned.fill(child: CustomPaint(painter: _Page())),
                Positioned.fromRect(
                  rect: _sheet,
                  child: RepaintBoundary(key: sheet, child: _glass()),
                ),
                Positioned.fromRect(
                  rect: _sheet.deflate(20),
                  child: LiquidGlassBackdropFilter(
                    effect: effect,
                    child: const SizedBox.expand(),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      return await boundaryImage(tester, find.byKey(sheet), pixelRatio: 2);
    }

    final known = await of(_known());
    final unknown = await of(_unknown());
    expect(known.rgbaAt(known.width ~/ 2, known.height ~/ 2).a, 255);
    expect(largestDifference(known.bytes, unknown.bytes), 0);
  }, skip: skipProperGlassTests);

  testWidgets('glass far smaller than the image it reads draws its own place '
      'alone', (tester) async {
    useView(tester, _size);
    Widget scene(double top) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _Page())),
          Positioned(
            left: 20,
            top: top,
            width: 60,
            height: 50,
            child: _glass(radius: 20),
          ),
        ],
      ),
    );
    debugGlassPolicy = PlanPolicy(
      forceSource: (read, frame) => ReadForce.image,
    );
    await tester.pumpWidget(scene(100));
    for (var i = 0; i < 6; i++) {
      await tester.pumpWidget(scene(100.0 + i));
    }
    expect(plan!.reads.single.source, isA<ImageRead>());
    expect(glassPixels(), lessThan(64 * 54 * 4));
  }, skip: skipProperGlassTests);
}

class _Notched extends CustomClipper<Path> {
  const _Notched();

  @override
  Path getClip(Size size) => Path()
    ..addPolygon([
      Offset.zero,
      Offset(size.width, 0),
      size.bottomRight(Offset.zero),
      Offset(size.width / 2, size.height / 2),
      Offset(0, size.height),
    ], true);

  @override
  bool shouldReclip(_Notched old) => false;
}
