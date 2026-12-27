// Run with `flutter test --enable-impeller --enable-flutter-gpu`: the rows
// read copies, which only Impeller draws.
//
// Rows of glass scrolled over a page that stands, as cards over a photo or the
// bubbles of a chat over its wallpaper. All of them draw from one image of the
// page, which the first row holds: another row is the first each time one
// leaves at the top or comes in there.
@Tags(['composer'])
library;

import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';

import 'shared.dart';
import 'submitted_scene_binding.dart';

const _physicalSize = Size(600, 900);
const _dpr = 3.0;
const _rowHeight = 60.0;
const _gap = 24.0;

class const _Wallpaper([final Color stripe = const Color(0xFF212121)])
    extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final colors = [
      const Color(0xFFE53935),
      const Color(0xFFFDD835),
      const Color(0xFF43A047),
      stripe,
    ];
    for (var row = 0; row * 13.0 < size.height; row++) {
      canvas.drawRect(
        Rect.fromLTWH(0, row * 13.0, size.width, 13),
        Paint()..color = colors[row % colors.length],
      );
    }
  }

  @override
  bool shouldRepaint(_Wallpaper old) => old.stripe != stripe;
}

// Rows of glass with a title over [wallpaper].
Widget _scene(
  ScrollController scroll, {
  CustomPainter wallpaper = const _Wallpaper(),
  bool pictures = false,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      Positioned.fill(
        child: RepaintBoundary(child: CustomPaint(painter: wallpaper)),
      ),
      Positioned.fill(
        child: ScrollConfiguration(
          behavior: const ScrollBehavior().copyWith(scrollbars: false),
          child: ListView.builder(
            controller: scroll,
            itemCount: 80,
            itemBuilder: (context, i) => Stack(
              children: [
                if (pictures)
                  Positioned(
                    left: 20,
                    top: 0,
                    bottom: 0,
                    width: 60,
                    child: ColoredBox(color: Color(0xFF103050 + i * 0x101810)),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: _gap / 2,
                    horizontal: 12,
                  ),
                  child: LiquidGlassLayer(
                    child: LiquidGlass(
                      shape: const LiquidRoundedSuperellipse(radius: 20),
                      child: SizedBox(
                        height: _rowHeight,
                        width: double.infinity,
                        child: Center(child: Text('Row $i')),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  ),
);

typedef _Frame = ({Uint8List bytes, GlassPlan plan});

void main() {
  final binding = SubmittedSceneBinding();

  setUp(() => debugLiquidGlassReadsCopies = true);
  tearDown(() {
    GlassComposer.debugOnPlan = null;
    debugGlassPolicy = const PlanPolicy();
  });

  // [scene] of each frame, drawn from [from] on at the offsets [steps] apart
  // once its glass rests over an image.
  Future<List<_Frame>> scrolled(
    WidgetTester tester,
    Widget Function(ScrollController scroll, int at) scene, {
    required double from,
    required double step,
    required int frames,
  }) async {
    binding.captureView(tester, _physicalSize, devicePixelRatio: _dpr);
    final scroll = ScrollController(initialScrollOffset: from);
    addTearDown(scroll.dispose);
    late GlassPlan plan;
    GlassComposer.debugOnPlan = (_, next) => plan = next;
    await tester.pumpWidget(const SizedBox());
    for (var at = 0; at < 12; at++) {
      await tester.pumpWidget(scene(scroll, 0));
    }
    final drawn = <_Frame>[];
    for (var at = 1; at <= frames; at++) {
      scroll.jumpTo(from + at * step);
      final bytes = await binding.bytesOf(
        tester,
        () => tester.pumpWidget(scene(scroll, at)),
      );
      drawn.add((bytes: bytes, plan: plan));
    }
    return drawn;
  }

  // The frames of [scrolled], and the same with each read drawn anew in each.
  Future<(List<_Frame>, List<_Frame>)> heldAndInFrame(
    WidgetTester tester,
    Widget Function(ScrollController scroll, int at) scene, {
    required double from,
    required double step,
    required int frames,
  }) async {
    Future<List<_Frame>> run() =>
        scrolled(tester, scene, from: from, step: step, frames: frames);
    final held = await run();
    debugGlassPolicy = PlanPolicy(forceSource: (_, _) => ReadForce.scene);
    final inFrame = await run();
    debugGlassPolicy = const PlanPolicy();
    return (held, inFrame);
  }

  void showSame(List<_Frame> held, List<_Frame> inFrame) {
    for (var at = 0; at < held.length; at++) {
      expect(
        largestDifference(held[at].bytes, inFrame[at].bytes),
        lessThanOrEqualTo(4),
        reason: 'frame $at',
      );
    }
  }

  for (final (name, from, step) in [
    ('down', 200.0, 7.0),
    ('up', 1000.0, -7.0),
    ('down in a fling', 200.0, 47.0),
    ('up in a fling', 3200.0, -47.0),
  ]) {
    testWidgets('rows scrolled $name over a page that stands draw from the '
        'image they had at rest', (tester) async {
      final (held, inFrame) = await heldAndInFrame(
        tester,
        (scroll, _) => _scene(scroll),
        from: from,
        step: step,
        frames: 26,
      );
      for (final (at, frame) in held.indexed) {
        expect(
          [for (final read in frame.plan.reads) read.source],
          [const ImageRead(held: true)],
          reason: 'frame $at',
        );
      }
      final leads = {for (final frame in held) frame.plan.reads.single.lead};
      expect(leads.length, greaterThan(2));
      showSame(held, inFrame);
    }, skip: skipProperGlassTests);
  }

  testWidgets('rows show a page that changes as they come and go', (
    tester,
  ) async {
    final (held, inFrame) = await heldAndInFrame(
      tester,
      (scroll, at) => _scene(
        scroll,
        wallpaper: (at ~/ 13).isEven
            ? const _Wallpaper()
            : const _Wallpaper(Color(0xFFFFFFFF)),
      ),
      from: 200,
      step: 7,
      frames: 40,
    );
    final sources = [
      for (final frame in held) frame.plan.reads.single.source,
    ];
    expect(sources, contains(isA<SceneRead>()));
    expect(sources, contains(const ImageRead(held: true)));
    showSame(held, inFrame);
  }, skip: skipProperGlassTests);

  testWidgets('rows show the pictures that scroll under them', (
    tester,
  ) async {
    final (held, inFrame) = await heldAndInFrame(
      tester,
      (scroll, _) => _scene(scroll, pictures: true),
      from: 200,
      step: 7,
      frames: 15,
    );
    showSame(held, inFrame);
  }, skip: skipProperGlassTests);
}
