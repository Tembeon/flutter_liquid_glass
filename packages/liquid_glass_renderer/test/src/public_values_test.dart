import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_programs.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';

import 'shared.dart';

// Values built at run time, so that const canonicalisation cannot make two
// of them identical.
double _n(double value) => double.parse('$value');

// [make] built twice is equal, hashes alike and prints alike; each of
// [others] differs from it and prints otherwise, but for [unprinted], which
// differ in what the value does not print.
void _isValue(
  Object Function() make,
  List<Object> others, {
  List<Object> unprinted = const [],
}) {
  final a = make();
  final b = make();
  expect(identical(a, b), isFalse, reason: '$a is built anew');
  expect(a, b);
  expect(a.hashCode, b.hashCode, reason: '$a');
  expect('$a', '$b');
  expect('$a', isNot(startsWith('Instance of')));
  for (final other in [...others, ...unprinted]) {
    expect(a, isNot(other), reason: '$a against $other');
  }
  for (final other in others) {
    expect('$a', isNot('$other'), reason: '$other prints as $a');
  }
}

void main() {
  test('custom settings compare and print by every field', () {
    LiquidGlassCustomSettings make({
      LiquidGlassColorModel? colorModel,
      double height = 20,
      double amount = 60,
      LiquidGlassLens lens = const LiquidGlassLens(pull: 4),
      double? blur = 3,
      List<LiquidGlassShadow>? shadows,
    }) => LiquidGlassSettings.custom(
      colorModel: colorModel ?? const LiquidGlassColorModel.direct(),
      refractionHeight: _n(height),
      refractionAmount: _n(amount),
      lens: lens,
      blur: blur == null ? null : _n(blur),
      shadows: shadows ?? [LiquidGlassShadow(blurRadius: _n(4))],
    ) as LiquidGlassCustomSettings;
    final base = make();
    _isValue(make, [
      make(colorModel: const LiquidGlassColorModel.direct(saturation: 2)),
      make(height: 21),
      make(amount: 61),
      make(lens: const LiquidGlassLens(pull: 5)),
      make(blur: 4),
      make(blur: null),
      make(shadows: const []),
      base.copyWith(refractionFitsShape: false),
    ]);
    expect(base.copyWith(), base);
  });

  test('iOS 27 settings compare by kind and value', () {
    _isValue(() => LiquidGlassSettings.ios27Knob(lift: _n(0.5)), [
      LiquidGlassSettings.ios27Knob(lift: _n(0.25)),
      LiquidGlassSettings.ios27Lens(lift: _n(0.5)),
      LiquidGlassSettings.ios27Thumb(lift: _n(0.5)),
    ]);
    _isValue(
      () => LiquidGlassSettings.ios27Regular(castsShadow: bool.parse('true')),
      [
        const LiquidGlassSettings.ios27Regular(castsShadow: false),
        const LiquidGlassSettings.ios27Clear(),
      ],
    );
  });

  test('color models compare and print by every field', () {
    LiquidGlassColorModel direct(List<double> v) =>
        LiquidGlassColorModel.direct(
          saturation: v[0],
          transmissionGamma: v[1],
          vibrancy: v[2],
          glintStrength: v[3],
          contourStrength: v[4],
          contourDirectionality: v[5],
          bevelShadowStrength: v[6],
        );
    const values = [1.5, 0.9, 0.2, 0.6, 0.3, 0.4, 0.1];
    _isValue(() => direct([...values.map(_n)]), [
      for (var i = 0; i < values.length; i++)
        direct([
          for (var j = 0; j < values.length; j++)
            _n(values[j] + (j == i ? 0.125 : 0)),
        ]),
      const LiquidGlassColorModel.direct(),
      const LiquidGlassColorModel.ios27Regular(),
    ]);
    final kinds = [
      LiquidGlassColorModel.ios27Regular,
      LiquidGlassColorModel.ios27Clear,
      LiquidGlassColorModel.ios27Lens,
      LiquidGlassColorModel.ios27SmallLens,
    ];
    for (final kind in kinds) {
      _isValue(kind, [
        for (final other in kinds)
          if (other != kind) other(),
      ]);
    }
  });

  test('shadows and silhouettes compare and print by every field', () {
    LiquidGlassShadow shadow(List<double> v) => LiquidGlassShadow(
      color: Color.from(alpha: v[0], red: 0, green: 0, blue: 0),
      offset: Offset(v[1], v[2]),
      blurRadius: v[3],
      spreadRadius: v[4],
    );
    const values = [0.5, 1.0, 2.0, 8.0, 1.0];
    _isValue(() => shadow([...values.map(_n)]), [
      for (var i = 0; i < values.length; i++)
        shadow([
          for (var j = 0; j < values.length; j++)
            _n(values[j] + (j == i ? 0.125 : 0)),
        ]),
    ]);
    _isValue(
      () => LiquidGlassSilhouette.shape(
        LiquidRoundedSuperellipse(radius: _n(12)),
        Rect.fromLTWH(0, 0, _n(40), 20),
      ),
      [
        const LiquidGlassSilhouette.shape(
          LiquidRoundedSuperellipse(radius: 13),
          Rect.fromLTWH(0, 0, 40, 20),
        ),
        const LiquidGlassSilhouette.shape(
          LiquidRoundedSuperellipse(radius: 12),
          Rect.fromLTWH(0, 0, 41, 20),
        ),
        const LiquidGlassSilhouette.shape(
          LiquidOval(),
          Rect.fromLTWH(0, 0, 40, 20),
        ),
      ],
    );
    final path = Path()..addOval(const Rect.fromLTWH(0, 0, 10, 10));
    _isValue(
      () => LiquidGlassSilhouette.path(path),
      const [],
      unprinted: [LiquidGlassSilhouette.path(Path())],
    );
  });

  test('filter effects and frost bands compare and print by every field', () {
    _isValue(
      () => LiquidGlassFilterEffect.frost(
        sigma: _n(6),
        colorMatrix: [for (var i = 0; i < 20; i++) _n(i / 20)],
      ),
      [
        LiquidGlassFilterEffect.frost(sigma: _n(7)),
        LiquidGlassFilterEffect.frost(
          sigma: _n(6),
          colorMatrix: [for (var i = 0; i < 20; i++) _n(i / 10)],
        ),
      ],
    );
    _isValue(
      () => LiquidGlassFilterEffect.image(
        ui.ImageFilter.blur(sigmaX: _n(2), sigmaY: _n(2)),
        reach: _n(6),
      ),
      [
        LiquidGlassFilterEffect.image(
          ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3),
          reach: 6,
        ),
        LiquidGlassFilterEffect.image(
          ui.ImageFilter.blur(sigmaX: 2, sigmaY: 2),
          reach: 7,
        ),
      ],
    );
    LiquidGlassFrostBand hard(List<double> v, {AxisDirection? edge}) =>
        LiquidGlassFrostBand.hard(
          sigma: v[0],
          edge: edge ?? AxisDirection.up,
          fade: Color.from(alpha: v[1], red: 1, green: 1, blue: 1),
          line: Color.from(alpha: v[2], red: 0, green: 0, blue: 0),
          saturation: v[3],
          lighten: v[4],
          frostStart: v[5],
          frostFloor: v[6],
          presence: v[7],
        );
    const hardValues = [8.0, 0.5, 0.25, 1.2, 0.1, 0.25, 0.25, 0.75];
    _isValue(() => hard([...hardValues.map(_n)]), [
      for (var i = 0; i < hardValues.length; i++)
        hard([
          for (var j = 0; j < hardValues.length; j++)
            _n(hardValues[j] + (j == i ? 0.125 : 0)),
        ]),
      hard(hardValues, edge: AxisDirection.down),
    ]);
    LiquidGlassFrostBand soft(List<double> v, {AxisDirection? edge}) =>
        LiquidGlassFrostBand.soft(
          sigma: v[0],
          edge: edge ?? AxisDirection.up,
          fade: Color.from(alpha: v[1], red: 1, green: 1, blue: 1),
          fadeStart: v[2],
          fadeEnd: v[3],
          presence: v[4],
        );
    const softValues = [8.0, 0.5, 0.25, 0.75, 0.5];
    _isValue(() => soft([...softValues.map(_n)]), [
      for (var i = 0; i < softValues.length; i++)
        soft([
          for (var j = 0; j < softValues.length; j++)
            _n(softValues[j] + (j == i ? 0.125 : 0)),
        ]),
      soft(softValues, edge: AxisDirection.down),
    ]);
  });

  test('frames, fields, glows and backdrops compare and print by every '
      'field', () {
    final samples = Float32List(36);
    final edge = Path()..addRect(const Rect.fromLTWH(0, 0, 2, 2));
    LiquidGlassField field({
      Float32List? data,
      int columns = 2,
      double x = 0,
      double step = 1,
    }) => LiquidGlassField(
      samples: data ?? samples,
      columns: int.parse('$columns'),
      rows: 2,
      origin: Offset(_n(x), 0),
      step: _n(step),
      edge: edge,
    );
    _isValue(
      field,
      [field(columns: 3), field(x: 1), field(step: 2)],
      unprinted: [field(data: Float32List(36))],
    );
    _isValue(
      () => LiquidGlassLayerFrame(
        settings: LiquidGlassSettings.ios27Knob(lift: _n(0.5)),
        field: field(),
        blur: _n(2),
      ),
      [
        LiquidGlassLayerFrame(
          settings: const LiquidGlassSettings.ios27Knob(lift: 0.25),
          field: field(),
          blur: 2,
        ),
        const LiquidGlassLayerFrame(
          settings: LiquidGlassSettings.ios27Knob(lift: 0.5),
          blur: 2,
        ),
        LiquidGlassLayerFrame(
          settings: const LiquidGlassSettings.ios27Knob(lift: 0.5),
          field: field(),
          blur: 3,
        ),
      ],
    );
    LiquidGlassGlow glow(List<double> v) => LiquidGlassGlow(
      center: Offset(v[0], v[1]),
      sigma: v[2],
      gain: v[3],
      wash: v[4],
    );
    const glowValues = [10.0, 20.0, 12.0, 0.5, 0.25];
    _isValue(() => glow([...glowValues.map(_n)]), [
      for (var i = 0; i < glowValues.length; i++)
        glow([
          for (var j = 0; j < glowValues.length; j++)
            _n(glowValues[j] + (j == i ? 0.125 : 0)),
        ]),
    ]);
    LiquidGlassShapeFrame shape(List<double> v, {LiquidGlassGlow? lit}) =>
        LiquidGlassShapeFrame(
          shape: LiquidRoundedSuperellipse(radius: v[0]),
          tint: Color.from(alpha: v[1], red: 1, green: 0, blue: 0),
          visibility: v[2],
          rect: Rect.fromLTWH(v[3], 0, 40, 20),
          scaleX: v[4],
          scaleY: v[5],
          restingSize: Size(v[6], 20),
          glow: lit,
        );
    const shapeValues = [12.0, 0.5, 0.75, 4.0, 1.0, 1.0, 40.0];
    _isValue(() => shape([...shapeValues.map(_n)]), [
      for (var i = 0; i < shapeValues.length; i++)
        shape([
          for (var j = 0; j < shapeValues.length; j++)
            _n(shapeValues[j] + (j == i ? 0.125 : 0)),
        ]),
      shape(shapeValues, lit: const LiquidGlassGlow()),
    ]);
    _isValue(
      () => LiquidGlassBackdrop.solid(
        Color.from(alpha: _n(1), red: 1, green: 0, blue: 0),
      ),
      [
        const LiquidGlassBackdrop.solid(Color(0xFF00FF00)),
        const LiquidGlassBackdrop.read(),
      ],
    );
    _isValue(LiquidGlassBackdrop.read, const [
      LiquidGlassBackdrop.solid(Color(0xFF000000)),
    ]);
    _isValue(
      () => LiquidGlassContentBend(amount: _n(2), depth: _n(9)),
      const [
        LiquidGlassContentBend(amount: 3, depth: 9),
        LiquidGlassContentBend(amount: 2, depth: 10),
      ],
    );
  });

  test('a shader of the app compares and prints by program, reach, floats '
      'and images', () {
    final program = GlassShaderPrograms.cached(
      ShaderProgram.backdropFrost.key,
    )!;
    final other = GlassShaderPrograms.cached(ShaderProgram.copyLevels.key)!;
    _isValue(
      () => LiquidGlassFilterEffect.shader(
        program,
        reach: _n(4),
        floats: [_n(1), _n(2)],
      ),
      [
        LiquidGlassFilterEffect.shader(program, reach: 5, floats: const [1, 2]),
        LiquidGlassFilterEffect.shader(program, reach: 4, floats: const [1, 3]),
      ],
      unprinted: [
        LiquidGlassFilterEffect.shader(other, reach: 4, floats: const [1, 2]),
      ],
    );
  }, skip: skipProperGlassTests);

  testWidgets('a place is equal where glass draws at the same place', (
    tester,
  ) async {
    final places = <LiquidGlassPlace?>[];
    Widget reader() => Builder(
      builder: (context) {
        places.add(LiquidGlassPlace.maybeOf(context));
        return const SizedBox(width: 20, height: 20);
      },
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            LiquidGlassLayer(
              child: Row(children: [reader(), reader()]),
            ),
            LiquidGlassLayer(
              child: reader(),
            ),
          ],
        ),
      ),
    );
    final [a!, b!, c!] = places;
    expect(identical(a, b), isFalse);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(c));
  });

  test("an underlay's effects compare and print by every field", () {
    LiquidGlassUnderlayEffects make({
      double x = 4,
      double radius = 6,
      int alpha = 128,
      double sigma = 3,
    }) => LiquidGlassUnderlayEffects(
      transform: Matrix4.translationValues(_n(x), 0, 0),
      clip: RRect.fromLTRBR(0, 0, 40, 20, Radius.circular(_n(radius))),
      alpha: int.parse('$alpha'),
      blurSigma: _n(sigma),
    );
    _isValue(make, [
      make(x: 5),
      make(radius: 7),
      make(alpha: 64),
      make(sigma: 4),
    ]);
  });
}
