// Glass part way through a fade shows its own share of what it shows when
// whole, over the page: it reads the page where it lies, whatever clips it and
// whatever glass beside it reads its backdrop too.
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_render_object.dart';

import 'shared.dart';

const _view = Size(300, 200);
const _places = [
  Rect.fromLTWH(30, 40, 100, 50),
  Rect.fromLTWH(150, 110, 100, 50),
];
const _boundary = Key('boundary');

/// The [_fades] in a clip as large as the glass. The pass of a fade is as large
/// as the clip around it, and fake glass blurs what that pass holds, so within
/// [_blurReach] of such a clip it misses the page past the clip, which it sees
/// once whole. That is a known limit, and how far off it is goes by the page:
/// 3 to 5 levels on this one, 13 to 19 where its text crosses the clip.
const _tightClips = {'around a clip', 'in a clip'};

/// Two sigmas of the blur of [_Glass]. What a blur takes from farther than
/// that, a fortieth of it, is under 4 levels of a glass at 0.6.
const _blurReach = 2 * _blur;

const _blur = 8.0;

final _fades = <String, Widget Function(double opacity, Widget child)>{
  'in no clip': (opacity, child) => Opacity(opacity: opacity, child: child),
  'around a clip': (opacity, child) => Opacity(
    opacity: opacity,
    child: ClipRect(child: child),
  ),
  'in a clip': (opacity, child) => ClipRect(
    child: Opacity(opacity: opacity, child: child),
  ),
  'in a wider clip': (opacity, child) => ClipRect(
    clipper: const _Wider(),
    child: Opacity(opacity: opacity, child: child),
  ),
};

/// How the glass comes to read its backdrop itself.
enum _Reads {
  /// No composer plans it.
  alone,

  /// No composer plans it, and it lies in a [BackdropGroup].
  grouped,

  /// The composer has it read the backdrop over a layer it cannot copy.
  planned,
}

void main() {
  setUpAll(precacheLiquidGlass);

  Widget still(double opacity, Widget child) => child;

  for (final fallback in [
    LiquidGlassFallback.whereWeak,
    LiquidGlassFallback.always,
  ]) {
    for (final reads in _Reads.values) {
      for (final MapEntry(key: name, value: fade) in _fades.entries) {
        for (final (beside, fades) in [
          ('glass that fades', [fade, fade]),
          ('glass that does not', [fade, still]),
          ('glass that does not, under it', [still, fade]),
        ]) {
          testWidgets(
            '${fallback == LiquidGlassFallback.always ? 'fake ' : ''}glass '
            'that fades $name beside $beside, reading ${reads.name}, shows '
            'the page where it lies',
            (tester) async {
              useView(tester, _view);
              debugLiquidGlassReadsCopies = reads == _Reads.planned;
              Future<Uint8List> at(double opacity) async {
                await tester.pumpWidget(const SizedBox());
                await tester.pumpWidget(
                  _page(fallback, reads, [
                    for (final fade in fades) fade(opacity, const _Glass()),
                  ]),
                );
                if (opacity > 0) {
                  expect(
                    tester.allRenderObjects
                        .whereType<LiquidGlassRenderObject>()
                        .map((glass) => glass.readsBackdrop),
                    everyElement(isTrue),
                  );
                }
                return await boundaryPixels(tester, find.byKey(_boundary));
              }

              final bare = await at(0);
              final whole = await at(1);
              final part = await at(0.6);
              final last = await at(0.998);
              for (final (i, place) in _places.indexed) {
                final share = identical(fades[i], still) ? 1.0 : 0.6;
                double offFrom(Uint8List full, Rect within) => _worst(within, (
                  at,
                ) {
                  final expected = bare[at] * (1 - share) + full[at] * share;
                  return (part[at] - expected).abs();
                });
                final missesThePage =
                    share < 1 &&
                    fallback == LiquidGlassFallback.always &&
                    _tightClips.contains(name);
                expect(
                  offFrom(
                    whole,
                    missesThePage ? place.deflate(_blurReach) : place,
                  ),
                  lessThanOrEqualTo(4),
                  reason: 'the glass at $place, of what it shows whole',
                );
                expect(
                  offFrom(last, place),
                  lessThanOrEqualTo(4),
                  reason: 'the glass at $place, of what its fade ends on',
                );
              }
            },
            skip: skipProperGlassTests,
          );
        }
      }
    }
  }
}

double _worst(Rect place, double Function(int at) offAt) {
  final inside = place.deflate(1);
  var worst = 0.0;
  for (var y = inside.top.toInt(); y < inside.bottom; y++) {
    for (var x = inside.left.toInt(); x < inside.right; x++) {
      for (var channel = 0; channel < 3; channel++) {
        final off = offAt(4 * (y * _view.width.toInt() + x) + channel);
        if (off > worst) worst = off;
      }
    }
  }
  return worst;
}

Widget _page(
  LiquidGlassFallback fallback,
  _Reads reads,
  List<Widget> glasses,
) {
  final glass = Stack(
    children: [
      for (final (i, glass) in glasses.indexed)
        Positioned.fromRect(rect: _places[i], child: glass),
    ],
  );
  return LiquidGlassTheme(
    data: LiquidGlassThemeData(
      fallback: fallback,
      standIn: LiquidGlassStandIn.fake,
    ),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: _boundary,
        child: Stack(
          children: [
            Positioned.fill(child: AppLayered(child: underlayPage())),
            Positioned.fill(
              child: reads == _Reads.grouped
                  ? BackdropGroup(child: glass)
                  : glass,
            ),
          ],
        ),
      ),
    ),
  );
}

class const _Glass() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const LiquidGlassLayer(
    settings: LiquidGlassSettings.custom(
      colorModel: LiquidGlassColorModel.direct(),
      blur: _blur,
    ),
    child: LiquidGlass(
      shape: LiquidRoundedSuperellipse(radius: 20),
      child: SizedBox.expand(),
    ),
  );
}

class const _Wider() extends CustomClipper<Rect> {
  @override
  Rect getClip(Size size) => (Offset.zero & size).inflate(20);

  @override
  bool shouldReclip(_Wider oldClipper) => false;
}
