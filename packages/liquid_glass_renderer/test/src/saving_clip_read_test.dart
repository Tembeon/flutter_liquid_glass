import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_programs.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

const _view = Size(300, 200);
const _boundary = Key('boundary');
const _clip = Rect.fromLTRB(40, 30, 280, 180);

// Farther past its bounds than glass draws its shadow.
const _spread = 40.0;

/// What reads its backdrop and draws nothing over it.
final _readers = <String, Widget Function()>{
  'glass': () => const RawGlassLayer(
    settings: GlassOptics.ios27Regular(),
    child: RawGlass(
      shape: LiquidRoundedSuperellipse(radius: 20),
      child: SizedBox.expand(),
    ),
  ),
  'a frost': () => _filter(const LiquidGlassFilterEffect.frost(sigma: 4)),
  'a blur': () => _filter(
    LiquidGlassFilterEffect.image(
      ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3),
      reach: 9,
    ),
  ),
  "an app's shader": () => _filter(
    LiquidGlassFilterEffect.shader(
      GlassShaderPrograms.cached(ShaderProgram.backdropFrost.key)!,
      reach: 6,
    ),
  ),
};

Widget _filter(LiquidGlassFilterEffect effect) =>
    LiquidGlassBackdropFilter(effect: effect, child: const SizedBox.expand());

final _clips = <String, Widget Function(Widget child)>{
  'a rect': (child) =>
      ClipRect(clipBehavior: Clip.antiAliasWithSaveLayer, child: child),
  'a rounded rect': (child) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    clipBehavior: Clip.antiAliasWithSaveLayer,
    child: child,
  ),
  'a rounded superellipse': (child) => ClipRSuperellipse(
    borderRadius: BorderRadius.circular(12),
    clipBehavior: Clip.antiAliasWithSaveLayer,
    child: child,
  ),
  'a path': (child) =>
      ClipOval(clipBehavior: Clip.antiAliasWithSaveLayer, child: child),
};

/// Where the reader lies in the clip, by the corner of the clip.
const _places = <String, Rect>{
  'inside it': Rect.fromLTWH(80, 60, 80, 40),
  'past its corner': Rect.fromLTWH(-30, -15, 110, 60),
  'larger than it': Rect.fromLTWH(-20, -20, 280, 190),
};

/// A clip in the clip, which cuts its corner off.
const _inner = Rect.fromLTRB(90, 70, 220, 140);

void main() {
  setUp(() => debugLiquidGlassReadsCopies = false);

  // Up to Flutter 3.47 the engine left out the pass of such a clip where a
  // backdrop read was all it held, and the page around it with it.
  for (final (name, shape, where, twice, fade) in [
    for (final name in _readers.keys)
      for (final shape in _clips.keys)
        for (final where in _places.keys)
          for (final twice in [false, true])
            for (final fade in [false, true]) (name, shape, where, twice, fade),
  ]) {
    testWidgets(
      '$name alone in $shape that saves a layer, $where'
      '${twice ? ' and in a clip of its own' : ''}'
      '${fade ? ', under an opacity' : ''}, leaves the page as it is',
      (tester) async {
        useView(tester, _view);
        final place = _places[where]!;

        Future<List<int>> page(Widget? reader) async {
          Widget held = Stack(
            clipBehavior: Clip.none,
            children: [
              if (reader != null)
                Positioned.fromRect(rect: place, child: reader),
            ],
          );
          if (twice) {
            held = ClipRect(clipper: const _Keeps(_inner), child: held);
          }
          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: RepaintBoundary(
                key: _boundary,
                child: Stack(
                  children: [
                    Positioned.fill(child: underlayPage()),
                    Positioned.fromRect(
                      rect: _clip,
                      child: _clips[shape]!(
                        fade ? Opacity(opacity: 0.6, child: held) : held,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          return boundaryPixels(tester, find.byKey(_boundary));
        }

        final bare = await page(null);
        final drawn = await page(_readers[name]!());
        final own = place
            .shift(_clip.topLeft)
            .inflate(_spread)
            .intersect(_clip);
        var most = 0;
        for (var y = 0; y < _view.height; y++) {
          for (var x = 0; x < _view.width; x++) {
            if (own.contains(Offset(x + 0.5, y + 0.5))) continue;
            final at = 4 * (y * _view.width.toInt() + x);
            for (var i = at; i < at + 4; i++) {
              most = max(most, (drawn[i] - bare[i]).abs());
            }
          }
        }
        expect(most, lessThanOrEqualTo(1));
      },
      skip: skipProperGlassTests,
    );
  }
}

class const _Keeps(final Rect rect) extends CustomClipper<Rect> {
  @override
  Rect getClip(Size size) => rect;

  @override
  bool shouldReclip(_Keeps oldClipper) => oldClipper.rect != rect;
}
