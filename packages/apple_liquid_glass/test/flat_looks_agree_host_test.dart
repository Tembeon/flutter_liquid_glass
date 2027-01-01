// Two flat glasses draw in an app: `FlatGlassRenderer`, which the adaptive
// renderer falls back on, and the renderer's own, which stands in under a
// `LiquidGlassRenderer` while full glass loads. Each has its colors, and a body
// has to look the same in both.

import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart'
    show debugOverrideLiquidGlassSupport;

const _box = Size(160, 100);
const _body = Rect.fromLTWH(20, 20, 120, 60);
const _ratio = 4.0;

Future<ByteData> _pixels(
  WidgetTester tester,
  GlassRenderer renderer, {
  required Glass glass,
  required GlassTraitsOverrideData traits,
  Color page = const Color(0xFF3060C0),
}) async {
  final at = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: GlassScope(
        renderer: renderer,
        traits: traits,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: at,
            child: SizedBox.fromSize(
              size: _box,
              child: Stack(
                children: [
                  Positioned.fill(child: ColoredBox(color: page)),
                  Positioned.fromRect(
                    rect: _body,
                    // Its sides are straight and on whole pixels where they
                    // are read. A bar casts no shadow, of which each glass has
                    // its own and which reaches under the hairline.
                    child: GlassSurface(
                      role: GlassRole.bar,
                      glass: glass,
                      shape: const LiquidRoundedSuperellipse(radius: 20),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  final boundary =
      at.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = boundary.toImageSync(pixelRatio: _ratio);
  final bytes = await tester.runAsync(image.toByteData);
  image.dispose();
  return bytes!;
}

/// The pixels of the row and of the column through the middle of the body, its
/// hairline at either end included.
Iterable<Offset> _through() sync* {
  final box = Rect.fromLTRB(
    _body.left * _ratio,
    _body.top * _ratio,
    _body.right * _ratio,
    _body.bottom * _ratio,
  );
  for (var x = box.left; x < box.right; x++) {
    yield Offset(x, box.center.dy);
  }
  for (var y = box.top; y < box.bottom; y++) {
    yield Offset(box.center.dx, y);
  }
}

void main() {
  tearDown(() => debugOverrideLiquidGlassSupport(null));

  const tint = Color(0xFF0088FF);
  for (final brightness in Brightness.values) {
    for (final (name, glass, reduceTransparency) in const [
      ('regular glass', Glass.regular(), false),
      ('tinted glass', Glass.regular(tint: tint), false),
      (
        'glass of a light tint',
        Glass.regular(tint: Color(0xFFFFE680)),
        false,
      ),
      ('white glass', Glass.regular(tint: Color(0xFFFFFFFF)), false),
      ('clear glass', Glass.clear(), false),
      ('tinted clear glass', Glass.clear(tint: tint), false),
      ('regular glass under Reduce Transparency', Glass.regular(), true),
      (
        'tinted glass under Reduce Transparency',
        Glass.regular(tint: tint),
        true,
      ),
    ]) {
      testWidgets('$name in ${brightness.name} looks the same in either flat '
          'glass', (tester) async {
        debugOverrideLiquidGlassSupport(
          const LiquidGlassSupport.unavailable('For the test.'),
        );
        final [flat, standIn] = [
          for (final renderer in const [
            FlatGlassRenderer(),
            LiquidGlassRenderer(),
          ])
            await _pixels(
              tester,
              renderer,
              glass: glass,
              traits: GlassTraitsOverrideData(
                brightness: brightness,
                reduceTransparency: reduceTransparency,
              ),
            ),
        ];
        final width = (_box.width * _ratio).round();
        for (final Offset(:dx, :dy) in _through()) {
          final at = (dy.round() * width + dx.round()) * 4;
          for (var channel = 0; channel < 3; channel++) {
            expect(
              standIn.getUint8(at + channel),
              closeTo(flat.getUint8(at + channel), 1),
              reason: 'channel $channel at $dx, $dy',
            );
          }
        }
      });
    }
  }

  for (final (name, renderer) in const [
    ('flat glass', FlatGlassRenderer()),
    ('the stand-in of full glass', LiquidGlassRenderer()),
  ]) {
    testWidgets('$name tinted as white as its page keeps the edge it has with '
        'no tint', (tester) async {
      debugOverrideLiquidGlassSupport(
        const LiquidGlassSupport.unavailable('For the test.'),
      );
      const white = Color(0xFFFFFFFF);
      final [own, tinted] = [
        for (final glass in const [
          Glass.regular(),
          Glass.regular(tint: white),
        ])
          await _pixels(
            tester,
            renderer,
            glass: glass,
            traits: const GlassTraitsOverrideData(brightness: .light),
            page: white,
          ),
      ];
      final width = (_box.width * _ratio).round();
      final edge = Offset(_body.left * _ratio, _body.center.dy * _ratio);
      final at = (edge.dy.round() * width + edge.dx.round()) * 4;
      expect(own.getUint8(at), inInclusiveRange(200, 235));
      for (final Offset(:dx, :dy) in _through()) {
        final at = (dy.round() * width + dx.round()) * 4;
        expect(
          tinted.getUint8(at),
          closeTo(own.getUint8(at), 1),
          reason: 'at $dx, $dy',
        );
      }
    });
  }
}
