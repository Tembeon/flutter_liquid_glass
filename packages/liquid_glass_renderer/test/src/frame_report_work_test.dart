// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass is
// drawn as on a device, and fake glass otherwise.
//
// Apps hold what their glass costs by the numbers of a frame's report. Here
// they are held against what the engine was given in the frame: every layer of
// its scene, those it retained included, and of the scenes its images were
// drawn from.
@Tags(['composer'])
library;

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/rendering.dart';
import 'package:liquid_glass_renderer/src/composer/read.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/impeller_blur.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'hosted_band.dart';
import 'recording_scene.dart';
import 'shared.dart';

const _view = Size(160, 200);

class _Rows extends CustomPainter {
  _Rows(this.shade) : super(repaint: shade);

  final ValueListenable<int> shade;

  @override
  void paint(Canvas canvas, Size size) {
    for (var row = 0; row < 20; row++) {
      canvas.drawRect(
        Rect.fromLTWH(0, row * 10, size.width, 10),
        Paint()
          ..color = Color(
            0xFF000000 | (row + shade.value) * 2654435 & 0xFFFFFF,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_Rows oldDelegate) => false;
}

Widget _at(
  double left,
  double top,
  double width,
  double height,
  Widget child,
) => Positioned(
  left: left,
  top: top,
  width: width,
  height: height,
  child: child,
);

Widget _glass({
  GlassOptics optics = const GlassOptics.ios27Regular(),
  double? blur,
  bool fake = false,
}) => RawGlassLayer(
  fake: fake,
  settings: optics.copyWith(blur: blur),
  child: const RawGlass(
    shape: LiquidRoundedSuperellipse(radius: 14),
    child: SizedBox.expand(),
  ),
);

Widget _filter(LiquidGlassFilterEffect effect) => LiquidGlassBackdropFilter(
  effect: effect,
  child: const SizedBox.expand(),
);

Widget _frost(double sigma) =>
    _filter(LiquidGlassFilterEffect.frost(sigma: sigma));

const _band = HostedBand(
  LiquidGlassFrostBand.hard(
    sigma: 3.8,
    edge: AxisDirection.up,
    fadeColor: Color(0x00000000),
    lineColor: Color(0x00000000),
    saturation: 1.2,
    lighten: 0,
    frostStart: 0.2,
    frostFloor: 0.25,
    taper: LiquidGlassFrostTaper(
      atZero: 0,
      atQuarter: 0.27,
      atHalf: 0.46,
      atThreeQuarters: 0.74,
    ),
    fill: LiquidGlassFrostFill(
      sigma: 30,
      lighten: 0.6,
      darken: 0.4,
      cover: 0.25,
    ),
  ),
);

Widget _block(Color color) => RepaintBoundary(child: ColoredBox(color: color));

/// What lies over the rows, and the offscreen targets it adds to a copy of it.
typedef _Scene = ({List<Widget> over, int targetsUnder});

_Scene _scene(List<Widget> over, {int targetsUnder = 0}) =>
    (over: over, targetsUnder: targetsUnder);

final _scenes = <String, _Scene>{
  'glass': _scene([_at(20, 40, 100, 50, _glass())]),
  'glass that blurs from its levels': _scene([
    _at(20, 40, 100, 50, _glass(blur: 3)),
  ]),
  'clear glass': _scene([
    _at(20, 40, 100, 50, _glass(optics: const GlassOptics.ios27Clear())),
  ]),
  'two glasses': _scene([
    _at(10, 40, 60, 40, _glass()),
    _at(90, 40, 60, 40, _glass()),
  ]),
  'glass over glass': _scene([
    _at(10, 40, 140, 100, _glass()),
    _at(30, 60, 90, 60, _glass()),
    _at(40, 70, 40, 30, _glass(blur: 2)),
  ]),
  'a narrow frost': _scene([_at(20, 40, 100, 50, _frost(1))]),
  'a frost': _scene([_at(20, 40, 100, 50, _frost(4))]),
  'a wide frost': _scene([_at(20, 40, 100, 50, _frost(14))]),
  'glass under a coarse frost': _scene([
    _at(20, 40, 100, 50, _glass(blur: 3)),
    _at(0, 30, 160, 80, _frost(9)),
  ]),
  'a scroll edge': _scene([_at(0, 0, 160, 80, _band)]),
  'glass over a scroll edge': _scene([
    _at(0, 0, 160, 80, _band),
    _at(20, 20, 60, 40, _glass()),
  ]),
  'fake glass': _scene([_at(20, 40, 100, 50, _glass(fake: true))]),
  'glass a clip cuts': _scene([
    _at(
      20,
      40,
      100,
      50,
      ClipRect(
        child: Stack(
          clipBehavior: Clip.none,
          children: [_at(-10, -10, 90, 90, _glass(blur: 4))],
        ),
      ),
    ),
  ]),
  'faded glass': _scene([
    _at(20, 40, 100, 50, Opacity(opacity: 0.5, child: _glass())),
  ]),
  'glass over what fades': _scene([
    _at(
      0,
      30,
      160,
      90,
      Opacity(
        opacity: 0.5,
        child: Stack(
          children: [
            _at(0, 0, 30, 30, _block(const Color(0xFF00FF00))),
            _at(10, 10, 60, 60, _block(const Color(0xFFFF0000))),
          ],
        ),
      ),
    ),
    _at(20, 40, 100, 50, _glass()),
  ], targetsUnder: 1),
  'scaled glass': _scene([
    _at(20, 40, 100, 50, Transform.scale(scale: 0.8, child: _glass())),
  ]),
  'glass past the corner of the screen': _scene([
    _at(110, 170, 100, 50, _glass(blur: 3)),
  ]),
  'a color filter': _scene([
    _at(
      20,
      40,
      100,
      50,
      _filter(
        const LiquidGlassFilterEffect.image(
          ColorFilter.mode(Color(0x80FF0000), BlendMode.srcOver),
          reach: 0,
        ),
      ),
    ),
  ]),
};

void main() {
  final binding = RecordingBinding();
  final images = <RecordedLayer>[];
  late List<LiquidGlassFrameReport> reports;
  late ValueNotifier<int> page;
  late ValueNotifier<int> elsewhere;

  setUp(() {
    debugLiquidGlassReadsCopies = true;
    debugNewImageScene = () {
      final builder = RecordingSceneBuilder(ui.SceneBuilder());
      images.add(builder.root);
      return builder;
    };
    reports = [];
    LiquidGlassFrameReports.addListener(reports.add);
    page = ValueNotifier(0);
    elsewhere = ValueNotifier(0);
  });
  tearDown(() {
    LiquidGlassFrameReports.removeListener(reports.add);
    debugNewImageScene = ui.SceneBuilder.new;
    page.dispose();
    elsewhere.dispose();
  });

  Widget pageOf(List<Widget> over) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(child: CustomPaint(painter: _Rows(page))),
        ),
        ...over,
        _at(
          150,
          0,
          10,
          10,
          RepaintBoundary(child: CustomPaint(painter: _Rows(elsewhere))),
        ),
      ],
    ),
  );

  // The report of the frame [pump] draws, with the frame's own scene.
  Future<(LiquidGlassFrameReport, RecordedLayer)> frame(
    Future<void> Function() pump,
  ) async {
    binding.scenes.clear();
    images.clear();
    reports.clear();
    await pump();
    return (reports.single, binding.scenes.single);
  }

  // Holds [report] against what the frame's [scene] and its [images] were
  // given, where a copy of the page takes [targetsUnder] targets more.
  void expectDrawn(
    LiquidGlassFrameReport report,
    RecordedLayer scene, {
    required int targetsUnder,
    required String reason,
  }) {
    LiquidGlassPassWork work(LiquidGlassPassKind kind) =>
        report.work[kind] ?? const LiquidGlassPassWork();
    int passesOf(List<LiquidGlassPassKind> kinds) =>
        kinds.fold(0, (sum, kind) => sum + work(kind).passes);
    // Impeller's blur is one layer it draws in passes of its own.
    final blurs = work(LiquidGlassPassKind.blur).passes ~/ ImpellerBlur.passes;
    final blurPixels =
        work(LiquidGlassPassKind.blur).pixels ~/ ImpellerBlur.passes;

    final inScene = scene.passes().toList();
    final inImages = [for (final image in images) ...image.passes()];
    final targets = [...inScene, ...inImages];
    // A copy an image filters alone, in no pinned layer.
    var filtered = 0;
    for (final image in images) {
      filtered +=
          image.all(#pushBackdropFilter).length +
          image.all(#pushImageFilter).length -
          image.passes().length;
    }
    final backdrops = scene.all(#pushBackdropFilter).toList();

    expect(report.imagesDrawn, images.length, reason: reason);
    expect(report.backdropReads, backdrops.length, reason: reason);
    expect(
      work(LiquidGlassPassKind.backdrop).passes,
      {for (final read in backdrops) read.named[#backdropId] ?? read}.length,
      reason: reason,
    );
    expect(
      passesOf(const [
            LiquidGlassPassKind.levels,
            LiquidGlassPassKind.frost,
            LiquidGlassPassKind.halving,
            LiquidGlassPassKind.glass,
          ]) +
          blurs,
      targets.length + filtered + report.imageReads,
      reason: '$reason: glass over an image paints a rect and no target',
    );
    final blursInScene = report.imageReads == 0 ? blurs : 0;
    expect(
      report.passes,
      inScene.length +
          blursInScene * (ImpellerBlur.passes - 1) +
          (report.reads.any(
                (read) => read.source == LiquidGlassReadSource.scene,
              )
              ? targetsUnder
              : 0),
      reason: reason,
    );
    if (report.imageReads > 0) return;
    expect(
      [
            LiquidGlassPassKind.levels,
            LiquidGlassPassKind.frost,
            LiquidGlassPassKind.halving,
            LiquidGlassPassKind.glass,
          ].fold(0, (sum, kind) => sum + work(kind).pixels) +
          blurPixels,
      targets.fold(0, (sum, target) => sum + target.written),
      reason: reason,
    );
    expect(
      work(LiquidGlassPassKind.copy).pixels,
      targets.fold(0, (sum, target) => sum + target.content),
      reason: reason,
    );
  }

  for (final dpr in [2.0, 3.0]) {
    for (final force in [null, ...ReadForce.values]) {
      for (final MapEntry(key: name, value: scene) in _scenes.entries) {
        testWidgets(
          'a report of $name counts what was drawn at $dpr'
          '${force == null ? '' : ', every read from its ${force.name}'}',
          (tester) async {
            useView(tester, _view * dpr, pixelRatio: dpr);
            debugGlassPolicy = PlanPolicy(forceSource: (_, _) => force);
            Future<void> tick(ValueNotifier<int> of) {
              of.value++;
              return tester.pump(const Duration(milliseconds: 16));
            }

            for (final (step, pump) in <(String, Future<void> Function())>[
              ('the first', () => tester.pumpWidget(pageOf(scene.over))),
              ('one the page changed in', () => tick(page)),
              ('one that changed elsewhere', () => tick(elsewhere)),
              ('the next the page changed in', () => tick(page)),
            ]) {
              final (report, drawn) = await frame(pump);
              expectDrawn(
                report,
                drawn,
                targetsUnder: scene.targetsUnder,
                reason: '$step: $report',
              );
            }
          },
          skip: skipProperGlassTests,
        );
      }
    }
  }

  testWidgets('a report of glass that reads its backdrop counts its reads', (
    tester,
  ) async {
    useView(tester, _view * 2, pixelRatio: 2);
    final (report, scene) = await frame(
      () => tester.pumpWidget(
        pageOf([
          // No copy draws a filter of the app's.
          _at(
            0,
            10,
            80,
            160,
            BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 2, sigmaY: 2),
              child: const SizedBox.expand(),
            ),
          ),
          _at(20, 20, 100, 50, _glass(blur: 3)),
          _at(20, 100, 100, 50, _glass(blur: 0)),
        ]),
      ),
    );
    final reads = scene.all(#pushBackdropFilter).skip(1).toList();
    expect(reads, hasLength(2));
    expect(report.backdropReads, 2);
    expect(report.passes, 2);
    expect(report.work[LiquidGlassPassKind.glass]!.passes, 2);
    expect(report.work[LiquidGlassPassKind.blur]!.passes, ImpellerBlur.passes);
    expect(
      report.work[LiquidGlassPassKind.backdrop]!.passes,
      {for (final read in reads) read.named[#backdropId] ?? read}.length,
    );
  }, skip: skipProperGlassTests);

  testWidgets('a report of glass that is finished counts no pass, and the '
      'scene holds none', (tester) async {
    useView(tester, _view * 2, pixelRatio: 2);
    await tester.pumpWidget(pageOf([_at(20, 40, 100, 50, _glass())]));
    late LiquidGlassFrameReport report;
    late RecordedLayer scene;
    for (var i = 0; i < 90; i++) {
      (report, scene) = await frame(() {
        elsewhere.value++;
        return tester.pump(const Duration(milliseconds: 16));
      });
    }
    expect(report.work.keys, [LiquidGlassPassKind.finished]);
    expect(report.passes, 0);
    expect(scene.passes(), isEmpty);
    expect(scene.all(#pushBackdropFilter), isEmpty);
    expect(images, isEmpty);
  }, skip: skipProperGlassTests);
}
