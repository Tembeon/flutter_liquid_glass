// Run with `flutter test --enable-impeller`: the band blurs from its copy's
// levels or from Impeller's blurs of the backdrop, which only Impeller draws.
//
// A band's presence is how much of it shows: at a presence of p every pixel
// is p of the band whole over the page and the rest the page, whichever way
// the band is drawn: from a copy, from reads of its backdrop, or by glass
// over it.

import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/filter_plan_site.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_filter_layer.dart';

import 'hosted_band.dart';
import 'shared.dart';

const _dpr = 3.0;
const _size = Size(240, 160);
const _band = 100.0;
const _key = ValueKey('page');

const _taper = LiquidGlassFrostTaper(
  atZero: 0,
  atQuarter: 0.2714,
  atHalf: 0.4631,
  atThreeQuarters: 0.7473,
);
const _fill = LiquidGlassFrostFill(
  sigma: 30.2,
  lighten: 0.6,
  darken: 0.4,
  cover: 0.25,
);

LiquidGlassFrostBand _hard(
  double presence,
  LiquidGlassFrostFill fill, {
  Color fade = _clear,
  Color line = _clear,
}) => LiquidGlassFrostBand.hard(
  sigma: 3.835,
  edge: AxisDirection.up,
  fadeColor: fade,
  lineColor: line,
  saturation: 1.25,
  lighten: 0.03,
  frostStart: 0.5,
  frostFloor: 0.25,
  taper: _taper,
  fill: fill,
  presence: presence,
);

const _clear = Color(0x00000000);

LiquidGlassFrostBand _soft(double presence, LiquidGlassFrostFill fill) =>
    LiquidGlassFrostBand.soft(
      sigma: 3.835,
      edge: AxisDirection.up,
      fadeColor: _clear,
      fadeStart: 0.4,
      taper: _taper,
      fill: fill,
      presence: presence,
    );

class _Bars extends CustomPainter {
  const _Bars({this.high = false});

  // Black on white.
  final bool high;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = high ? const Color(0xFFFFFFFF) : _ground,
    );
    for (var x = 0.0; x < size.width; x += 16) {
      canvas.drawRect(
        Rect.fromLTWH(x, 0, 8, size.height),
        Paint()
          ..color = high ? const Color(0xFF000000) : const Color(0xFF285078),
      );
    }
  }

  static const _ground = Color(0xFFB4A078);

  @override
  bool shouldRepaint(_Bars old) => false;
}

Future<RgbaImage> _drawn(
  WidgetTester tester,
  LiquidGlassFrostBand? band, {
  required bool copies,
  bool glass = false,
  Widget page = const CustomPaint(painter: _Bars()),
  double height = _band,
}) async {
  useView(tester, _size * _dpr, pixelRatio: _dpr);
  debugLiquidGlassReadsCopies = copies;
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    RepaintBoundary(
      key: _key,
      child: Stack(
        textDirection: TextDirection.ltr,
        children: [
          Positioned.fill(child: page),
          if (band != null)
            Positioned(
              left: 0,
              top: 0,
              right: 0,
              height: height,
              child: HostedBand(band, paintsOverAt: _dpr),
            ),
          if (glass)
            const Positioned(
              left: 180,
              top: 30,
              width: 44,
              height: 44,
              child: LiquidGlassLayer(
                settings: LiquidGlassSettings.ios27Clear(),
                child: LiquidGlass(
                  shape: LiquidRoundedSuperellipse(radius: 22),
                  child: SizedBox.expand(),
                ),
              ),
            ),
        ],
      ),
    ),
  );
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  if (band != null) {
    final layer = tester.layers
        .whereType<LiquidGlassBackdropFilterLayer>()
        .single;
    expect(layer.serves, copies);
    if (glass) expect(layer.drawsGroup, copies);
  }
  return boundaryImage(tester, find.byKey(_key), pixelRatio: _dpr);
}

// The most [off] gives of the band's channels left of the glass, by where
// each lies in the bytes of an image [width] wide, and the point it lies at.
(double, Offset) _farthest(
  double Function(int at) off, {
  required int width,
}) {
  var most = 0.0;
  var where = Offset.zero;
  for (var y = 0; y < (_band * _dpr).round(); y++) {
    for (var x = 0; x < 160 * _dpr; x++) {
      for (var c = 0; c < 3; c++) {
        final by = off((y * width + x) * 4 + c);
        if (by > most) {
          most = by;
          where = Offset(x / _dpr, y / _dpr);
        }
      }
    }
  }
  return (most, where);
}

void main() {
  final copies = debugLiquidGlassReadsCopies;
  tearDown(() => debugLiquidGlassReadsCopies = copies);

  for (final (way, copies, glass) in [
    ('from reads of its backdrop', false, false),
    ('from a copy', true, false),
    ('by glass over it', true, true),
  ]) {
    for (final soft in [false, true]) {
      for (final fill in [LiquidGlassFrostFill.none, _fill]) {
        testWidgets(
          'a ${soft ? 'soft' : 'hard'} band ${fill.fills ? 'with a fill ' : ''}'
          'drawn $way shows as much as its presence says',
          (tester) async {
            Future<RgbaImage> drawn(double? presence) => _drawn(
              tester,
              switch (presence) {
                null => null,
                final presence when soft => _soft(presence, fill),
                final presence => _hard(presence, fill),
              },
              copies: copies,
              glass: glass && presence != null,
            );
            final page = await drawn(null);
            final whole = await drawn(1);
            for (final presence in [0.25, 0.5, 0.75]) {
              final part = await drawn(presence);
              final (most, where) = _farthest(
                (at) {
                  final from = page.bytes[at];
                  final to = whole.bytes[at];
                  return (part.bytes[at] - from - (to - from) * presence).abs();
                },
                width: page.width,
              );
              expect(most, lessThanOrEqualTo(3), reason: '$presence at $where');
            }
          },
          skip: !ui.ImageFilter.isShaderFilterSupported,
          tags: copies ? 'composer' : null,
        );
      }
    }
  }

  // The row of pixels the band's edge splits, over which nothing but the last
  // read of the backdrop may show the page.
  for (final (way, copies) in [
    ('from reads of its backdrop', false),
    ('from a copy', true),
  ]) {
    for (final fill in [LiquidGlassFrostFill.none, _fill]) {
      testWidgets(
        'a band ${fill.fills ? 'with a fill ' : ''}drawn $way shows as much as '
        'its presence says where its edge splits a pixel',
        (tester) async {
          for (final height in [_band - 0.2, _band + 0.2]) {
            Future<RgbaImage> drawn(double? presence) => _drawn(
              tester,
              presence == null ? null : _hard(presence, fill),
              copies: copies,
              page: const CustomPaint(painter: _Bars(high: true)),
              height: height,
            );
            final page = await drawn(null);
            final whole = await drawn(1);
            for (final presence in [0.5, 0.98]) {
              final part = await drawn(presence);
              var most = 0.0;
              for (var x = 0; x < page.width; x++) {
                for (var y = 296; y < 304; y++) {
                  final at = (y * page.width + x) * 4;
                  final from = page.bytes[at];
                  final to = whole.bytes[at];
                  final off = part.bytes[at] - from - (to - from) * presence;
                  if (off.abs() > most) most = off.abs();
                }
              }
              expect(
                most,
                lessThanOrEqualTo(3),
                reason: '$height high, $presence',
              );
            }
          }
        },
        skip: !ui.ImageFilter.isShaderFilterSupported,
        tags: copies ? 'composer' : null,
      );
    }
  }

  // A page of one color, which no blur of a copy changes.
  for (final fade in const [Color(0x80FFFFFF), Color(0xFFFFFFFF)]) {
    testWidgets(
      'glass that draws a band beside itself draws its fade at '
      '${fade.a.toStringAsFixed(1)} and its hairline as the band alone does, '
      'at any presence',
      (tester) async {
        for (final presence in [0.25, 0.5, 0.75, 1.0]) {
          Future<RgbaImage> drawn({required bool glass}) => _drawn(
            tester,
            _hard(
              presence,
              LiquidGlassFrostFill.none,
              fade: fade,
              line: const Color(0x4D000000),
            ),
            copies: true,
            glass: glass,
            page: const ColoredBox(color: Color(0xFF285078)),
          );
          final alone = await drawn(glass: false);
          final joined = await drawn(glass: true);
          final (most, where) = _farthest(
            (at) => (alone.bytes[at] - joined.bytes[at]).abs().toDouble(),
            width: alone.width,
          );
          expect(most, lessThanOrEqualTo(1), reason: '$presence at $where');
        }
      },
      skip: !ui.ImageFilter.isShaderFilterSupported,
      tags: 'composer',
    );
  }
}
