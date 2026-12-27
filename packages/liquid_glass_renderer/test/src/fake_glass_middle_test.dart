// Run with `flutter test --enable-impeller`.
//
// Deep inside, fake glass is the tint alone: its shader is kept off there
// (paint_fake_glass_surface.dart), and the tint drawn as a plain rect. Each
// surface is drawn that way and by its shader alone, which must show the same
// pixels.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui show Canvas, ClipOp, PictureRecorder;
import 'dart:ui' show Brightness;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/ios27/ios27_looks.dart';
import 'package:liquid_glass_renderer/src/painting/glass_appearance.dart';
import 'package:liquid_glass_renderer/src/painting/glass_color_model.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/rendering/appearance.dart';
import 'package:liquid_glass_renderer/src/rendering/fake_glass_color.dart';
import 'package:liquid_glass_renderer/src/rendering/paint_fake_glass_surface.dart';
import 'package:liquid_glass_renderer/src/rendering/recording_shaders.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';

import 'shared.dart';

const _view = Size(420, 420);

// What a surface draws on, its shader kept off nothing where [whole].
class _Canvas(final ui.Canvas canvas, {required final bool whole})
    implements ui.Canvas {
  /// The area each draw of the shader covers, in square points.
  final shaded = <double>[];

  Rect _out = Rect.zero;

  @override
  Float64List getTransform() => canvas.getTransform();

  @override
  void save() => canvas.save();

  @override
  void restore() {
    _out = Rect.zero;
    canvas.restore();
  }

  @override
  void clipRect(
    Rect rect, {
    ui.ClipOp clipOp = ui.ClipOp.intersect,
    bool doAntiAlias = true,
  }) {
    expect(clipOp, ui.ClipOp.difference);
    if (whole) return;
    _out = rect;
    canvas.clipRect(rect, clipOp: clipOp, doAntiAlias: doAntiAlias);
  }

  @override
  void drawRect(Rect rect, Paint paint) {
    if (paint.shader != null) {
      shaded.add(rect.width * rect.height - _out.width * _out.height);
    } else if (whole) {
      return;
    }
    canvas.drawRect(rect, paint);
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

typedef _Surface = ({
  LiquidShape shape,
  Size size,
  GlassAppearance appearance,
  GlassOptics optics,
});

// [surface] over a ground of many colors, [scale] times as large, at a place
// between the pixels, and the area each of its passes shades.
Future<(Uint8List, List<double>)> _draw(
  WidgetTester tester,
  RecordingShaders shaders,
  _Surface surface, {
  required bool whole,
  double scale = 1,
  double turned = 0,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final random = math.Random(3);
  for (var y = 0.0; y < _view.height; y += 12) {
    for (var x = 0.0; x < _view.width; x += 12) {
      canvas.drawRect(
        Rect.fromLTWH(x, y, 12, 12),
        Paint()..color = Color(0xFF000000 | random.nextInt(1 << 24)),
      );
    }
  }
  canvas
    ..translate(7.3 + 90 * turned, 5.6)
    ..rotate(turned)
    ..scale(scale);
  final drawn = _Canvas(canvas, whole: whole);
  paintFakeGlassSurfaceWithLight(
    drawn,
    shaders: shaders..begin(),
    size: surface.size,
    shape: surface.shape,
    look: FakeGlassLook.of(surface.optics),
    appearance: surface.appearance.wear(surface.size),
    devicePixelRatio: scale,
  );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(_view.width ~/ 1, _view.height ~/ 1);
  picture.dispose();
  final bytes = (await tester.runAsync(image.toByteData))!;
  image.dispose();
  return (bytes.buffer.asUint8List(), drawn.shaded);
}

void main() {
  late RecordingShaders shaders;

  Future<void> load(WidgetTester tester) async {
    await tester.runAsync(precacheLiquidGlass);
    shaders = RecordingShaders(ShaderProgram.fakeGlassSurface);
    addTearDown(shaders.dispose);
    expect(shaders.ready(), isTrue);
  }

  const light = Ios27RegularLook(brightness: Brightness.light);
  const dark = Ios27RegularLook(brightness: Brightness.dark);
  const blue = Color(0xB00A84FF);
  for (final (name, appearance) in <(String, GlassAppearance)>[
    ('light', const GlassAppearance(colorModel: light)),
    ('dark', const GlassAppearance(colorModel: dark)),
    ('tinted', const GlassAppearance(colorModel: light, tint: blue)),
    (
      'half faded',
      const GlassAppearance(colorModel: dark, tint: blue, visibility: 0.5),
    ),
    (
      'clear',
      const GlassAppearance(
        colorModel: Ios27ClearLook(brightness: Brightness.light),
      ),
    ),
    (
      'a lens',
      const GlassAppearance(
        colorModel: Ios27LensLook(brightness: Brightness.light),
      ),
    ),
    (
      'a loupe',
      const GlassAppearance(
        colorModel: Ios27LoupeLook(brightness: Brightness.light),
      ),
    ),
    (
      'direct',
      const GlassAppearance(
        colorModel: GlassColorModel.direct(
          brightness: Brightness.light,
          bevelShadowStrength: 0.6,
        ),
        tint: Color(0x40FFFFFF),
      ),
    ),
  ]) {
    testWidgets('fake glass, $name, shows what its shader alone draws', (
      tester,
    ) async {
      await load(tester);
      for (final (shape, size) in <(LiquidShape, Size)>[
        (const LiquidRoundedSuperellipse(radius: 34), const Size(380, 390)),
        (const LiquidRoundedSuperellipse(radius: 31), const Size(360, 62)),
        (const LiquidRoundedRectangle(radius: 60), const Size(300, 390)),
        (const LiquidRoundedRectangle(radius: 0), const Size(300, 200)),
        (
          const LiquidRoundedSuperellipse.vertical(top: 90, bottom: 12),
          const Size(300, 130),
        ),
        (const LiquidOval(), const Size(300, 300)),
      ]) {
        for (final (scale, turned) in [(1.0, 0.0), (1.0625, 0.0), (0.9, 0.2)]) {
          final surface = (
            shape: shape,
            size: size,
            appearance: appearance,
            optics: const GlassOptics(),
          );
          final (alone, _) = await _draw(
            tester,
            shaders,
            surface,
            whole: true,
            scale: scale,
            turned: turned,
          );
          final (shown, _) = await _draw(
            tester,
            shaders,
            surface,
            whole: false,
            scale: scale,
            turned: turned,
          );
          expect(
            largestDifference(shown, alone),
            lessThanOrEqualTo(1),
            reason: '$shape $size at $scale, turned by $turned',
          );
        }
      }
    }, skip: skipProperGlassTests);
  }

  Future<double> shadedShare(
    WidgetTester tester,
    LiquidShape shape,
    Size size,
  ) async {
    final (_, shaded) = await _draw(
      tester,
      shaders,
      (
        shape: shape,
        size: size,
        appearance: const GlassAppearance(colorModel: light),
        optics: const GlassOptics(),
      ),
      whole: false,
    );
    expect(shaded, hasLength(2));
    return shaded.reduce((a, b) => a + b) / (2 * size.width * size.height);
  }

  testWidgets('a panel of fake glass is shaded along its edges alone', (
    tester,
  ) async {
    await load(tester);
    const shape = LiquidRoundedSuperellipse(radius: 34);
    expect(
      await shadedShare(tester, shape, const Size(400, 600)),
      lessThan(0.2),
    );
    expect(
      await shadedShare(tester, shape, const Size(250, 300)),
      lessThan(0.35),
    );
  }, skip: skipProperGlassTests);

  testWidgets('a small control and an oval of fake glass are shaded whole', (
    tester,
  ) async {
    await load(tester);
    expect(
      await shadedShare(
        tester,
        const LiquidRoundedSuperellipse(radius: 22),
        const Size(44, 44),
      ),
      greaterThanOrEqualTo(1),
    );
    expect(
      await shadedShare(tester, const LiquidOval(), const Size(300, 300)),
      greaterThanOrEqualTo(1),
    );
  }, skip: skipProperGlassTests);
}
