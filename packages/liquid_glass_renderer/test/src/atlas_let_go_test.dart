// Run with `flutter test --enable-impeller --enable-flutter-gpu`: only
// Flutter GPU draws atlases.
//
// A page of atlases is drawn over only once no glass holds an atlas in it, so
// an atlas nothing draws from costs its whole page.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';

import 'shared.dart';
import 'submitted_scene_binding.dart';

int get _atlases => FlutterGpuGeometryRenderer.debugActiveAtlasCount;

Widget _glass(double top) => Positioned(
  left: 20,
  top: top,
  child: const LiquidGlassLayer(
    child: LiquidGlass(
      shape: LiquidRoundedSuperellipse(radius: 20),
      child: SizedBox(width: 160, height: 60),
    ),
  ),
);

Widget _page(List<Widget> children) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      Positioned.fill(child: underlayPage()),
      ...children,
    ],
  ),
);

/// Two shapes of one body, which takes an atlas of its own.
Widget _pair(double top, {double gap = 8, LiquidGlassBackdrop? over}) =>
    Positioned(
      left: 20,
      top: top,
      child: LiquidGlassLayer(
        backdrop: over ?? const LiquidGlassBackdrop.read(),
        child: LiquidGlassBlendGroup(
          child: Row(
            spacing: gap,
            children: const [
              LiquidGlass(
                shape: LiquidRoundedSuperellipse(radius: 20),
                child: SizedBox(width: 100, height: 60),
              ),
              LiquidGlass(
                shape: LiquidOval(),
                child: SizedBox.square(dimension: 60),
              ),
            ],
          ),
        ),
      ),
    );

/// [child] in a boundary of its own, which a covering page takes out of the
/// scene and puts back as it was, with no paint.
Widget _covered(Widget child, {required bool covered}) => Positioned.fill(
  child: Offstage(
    offstage: covered,
    child: RepaintBoundary(child: Stack(children: [child])),
  ),
);

int _largest(List<int> a, List<int> b) {
  var most = 0;
  for (var i = 0; i < a.length; i++) {
    most = math.max(most, (a[i] - b[i]).abs());
  }
  return most;
}

void main() {
  final binding = SubmittedSceneBinding();

  testWidgets(
    'glass that leads no shared read lets go of the atlas it gathered',
    tags: 'composer',
    (tester) async {
      debugLiquidGlassReadsCopies = true;
      useView(tester, const Size(320, 420) * 3, pixelRatio: 3);
      await tester.pumpWidget(_page([_glass(40), _glass(110)]));
      await tester.pump();
      expect(_atlases, 1, reason: 'two glasses share a read and its atlas');

      await tester.pumpWidget(_page([_glass(40)]));
      await tester.pump();
      expect(_atlases, 0, reason: 'one shape alone draws without an atlas');
    },
    skip: !ui.ImageFilter.isShaderFilterSupported,
  );

  final glass = {
    'a body': _pair(40),
    'a body over a solid ground': _pair(
      40,
      over: const LiquidGlassBackdrop.solid(Color(0xFF406080)),
    ),
    'glass that shares a read': Positioned.fill(
      child: Stack(children: [_glass(40), _glass(110)]),
    ),
  };
  for (final copies in [false, true]) {
    for (final MapEntry(key: name, value: child) in glass.entries) {
      testWidgets(
        'covered, $name lets other glass draw over its atlas, and is back as '
        'it was: copies=$copies',
        tags: 'composer',
        (tester) async {
          debugLiquidGlassReadsCopies = copies;
          binding.captureView(
            tester,
            const Size(320, 420) * 3,
            devicePixelRatio: 3,
          );
          await tester.pumpWidget(
            _page([_covered(child, covered: false)]),
          );
          await tester.pump();
          final before = await binding.nextFramePixels(tester);

          await tester.pumpWidget(_page([_covered(child, covered: true)]));
          if (name != 'a body over a solid ground') {
            expect(_atlases, 0, reason: 'nothing draws from it');
          }
          // Drawn over by a body that changes in each of these frames.
          for (var i = 0; i < 6; i++) {
            await tester.pumpWidget(
              _page([
                _covered(child, covered: true),
                _pair(200, gap: i.toDouble()),
              ]),
            );
          }
          await tester.pumpWidget(_page([_covered(child, covered: true)]));
          await tester.pumpWidget(_page([_covered(child, covered: false)]));
          final back = await binding.nextFramePixels(tester);
          expect(largestDifference(before.bytes, back.bytes), lessThan(2));
        },
        skip: !ui.ImageFilter.isShaderFilterSupported,
      );
    }
  }

  for (final copies in [false, true]) {
    for (final (name, hide) in <(String, Widget Function(Widget, bool))>[
      (
        'an opacity of 0',
        (child, hidden) => Opacity(opacity: hidden ? 0 : 1, child: child),
      ),
      (
        'a fade on its layer at 0',
        (child, hidden) => FadeTransition(
          opacity: AlwaysStoppedAnimation(hidden ? 0 : 1),
          child: child,
        ),
      ),
      (
        'an Offstage',
        (child, hidden) => Offstage(offstage: hidden, child: child),
      ),
      (
        'nothing that paints it',
        (child, hidden) => Visibility.maintain(visible: !hidden, child: child),
      ),
    ]) {
      for (final MapEntry(key: what, value: child) in {
        'a body': _pair(40),
        'two glasses': Positioned.fill(
          child: Stack(children: [_glass(40), _glass(110)]),
        ),
      }.entries) {
        testWidgets(
          '$what that comes in the frame $name leaves it out holds no atlas, '
          'and shows once it is in: copies=$copies',
          tags: 'composer',
          (tester) async {
            debugLiquidGlassReadsCopies = copies;
            binding.captureView(
              tester,
              const Size(320, 420) * 3,
              devicePixelRatio: 3,
            );
            // The boundary paints what comes into it before what hides it
            // paints without it.
            Widget page({required bool hidden, bool holds = true}) => _page([
              Positioned.fill(
                child: hide(
                  RepaintBoundary(
                    child: Stack(
                      children: [
                        const ColoredBox(color: Color(0xFF204060)),
                        if (holds) child,
                      ],
                    ),
                  ),
                  hidden,
                ),
              ),
            ]);
            await tester.pumpWidget(page(hidden: false));
            final shown = await binding.nextFramePixels(tester);
            await tester.pumpWidget(const SizedBox());

            await tester.pumpWidget(page(hidden: false, holds: false));
            await tester.pumpWidget(page(hidden: true));
            expect(_atlases, 0, reason: 'in the first frame');
            await tester.pump();
            expect(_atlases, 0, reason: 'in the next');
            await tester.pumpWidget(page(hidden: false));
            final after = await binding.nextFramePixels(tester);
            expect(largestDifference(shown.bytes, after.bytes), lessThan(2));
          },
          skip: !ui.ImageFilter.isShaderFilterSupported,
        );
      }
    }
  }

  for (final copies in [false, true]) {
    testWidgets(
      'glass back in a scene that is as it was holds its atlas, which glass '
      'that comes later does not draw over: copies=$copies',
      tags: 'composer',
      (tester) async {
        debugLiquidGlassReadsCopies = copies;
        binding.captureView(
          tester,
          const Size(320, 420) * 3,
          devicePixelRatio: 3,
        );
        Widget page({required bool covered, double? gap}) => _page([
          _covered(_pair(40), covered: covered),
          Positioned.fill(
            child: RepaintBoundary(
              child: Stack(children: [if (gap != null) _pair(260, gap: gap)]),
            ),
          ),
        ]);
        // The rows the glass that comes later lies far below.
        List<int> above(RgbaImage image) =>
            image.bytes.sublist(0, 200 * 3 * image.width * 4);
        Future<List<int>> beside(double gap) async {
          binding.armCapture();
          await tester.pumpWidget(page(covered: false, gap: gap));
          return above(await binding.capturedPixels(tester));
        }

        await tester.pumpWidget(page(covered: false));
        await tester.pump();
        final before = await beside(0);
        await tester.pumpWidget(page(covered: false));

        // Nothing but the cover comes and goes: the scene is the last planned.
        await tester.pumpWidget(page(covered: true));
        expect(_atlases, 0);
        await tester.pumpWidget(page(covered: false));
        for (var i = 0; i < 6; i++) {
          expect(
            _largest(before, await beside(i.toDouble())),
            lessThan(2),
            reason: 'frame $i',
          );
        }
      },
      skip: !ui.ImageFilter.isShaderFilterSupported,
    );
  }

  testWidgets(
    'the rows of a list hold an atlas each only while they show',
    (tester) async {
      useView(tester, const Size(320, 420) * 3, pixelRatio: 3);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        _page([
          Positioned.fill(
            child: ListView.builder(
              controller: scroll,
              itemExtent: 80,
              itemBuilder: (_, _) => Stack(children: [_pair(8)]),
            ),
          ),
        ]),
      );
      var most = 0;
      for (var i = 0; i < 200; i++) {
        scroll.jumpTo(i * 23.5);
        await tester.pump();
        if (_atlases > most) most = _atlases;
      }
      expect(most, lessThanOrEqualTo(7), reason: 'rows that show at once');
    },
    skip: !ui.ImageFilter.isShaderFilterSupported,
  );
}
