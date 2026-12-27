// Fake glass draws each shape by itself, and where the shapes of a blend group
// run together, one body: what real glass draws there, by its outline.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:material_ui/material_ui.dart';

import 'path_outlines.dart';
import 'shared.dart';

const _scene = Key('scene');
const _view = Size(300, 220);
const _blue = Color(0xFF007AFF);
const _pill = LiquidRoundedSuperellipse(radius: 30);

typedef _Body = ({
  Rect rect,
  LiquidShape shape,
  Color? tint,
  double angle,
  double visibility,
});

_Body _body(
  Rect rect, {
  LiquidShape shape = _pill,
  Color? tint = _blue,
  double angle = 0,
  double visibility = 1,
}) => (
  rect: rect,
  shape: shape,
  tint: tint,
  angle: angle,
  visibility: visibility,
);

// Two islands of 100 x 60, [gap] apart.
List<_Body> _pair(double gap, {Color? tint = _blue, Color? other}) => [
  _body(const Rect.fromLTWH(30, 80, 100, 60), tint: tint),
  _body(Rect.fromLTWH(130 + gap, 80, 100, 60), tint: other ?? tint),
];

Widget _glass(_Body body) {
  Widget child = LiquidGlass(
    shape: body.shape,
    tint: body.tint,
    child: SizedBox.fromSize(size: body.rect.size),
  );
  if (body.visibility < 1) {
    child = LiquidGlassVisibility(visibility: body.visibility, child: child);
  }
  if (body.angle != 0) {
    child = Transform.rotate(angle: body.angle, child: child);
  }
  return Positioned.fromRect(rect: body.rect, child: child);
}

Future<RgbaImage> _draw(
  WidgetTester tester,
  List<_Body> bodies, {
  required bool fake,
  double blend = 40,
  double pixelRatio = 2,
  Offset at = Offset.zero,
  Brightness brightness = Brightness.light,
  Color ground = const Color(0xFFFFFFFF),
  double groupScale = 1,
  LiquidGlassSettings settings = const LiquidGlassSettings.ios27Regular(),
}) async {
  useView(tester, _view * pixelRatio, pixelRatio: pixelRatio);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: _scene,
        child: ColoredBox(
          color: ground,
          child: LiquidGlassTheme(
            data: LiquidGlassThemeData(
              brightness: brightness,
              fallback: fake
                  ? LiquidGlassFallback.always
                  : LiquidGlassFallback.whereUnavailable,
            ),
            child: Transform.translate(
              offset: at,
              child: LiquidGlassLayer(
                settings: settings,
                child: Transform.scale(
                  scaleX: groupScale,
                  child: LiquidGlassBlendGroup(
                    blend: blend,
                    child: Stack(children: [...bodies.map(_glass)]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  return boundaryImage(tester, find.byKey(_scene), pixelRatio: pixelRatio);
}

// Which pixels of [image] show glass tinted blue.
List<List<bool>> _bodyIn(RgbaImage image) => [
  for (var y = 0; y < image.height; y++)
    [
      for (var x = 0; x < image.width; x++)
        () {
          final pixel = image.rgbaAt(x, y);
          return pixel.b - pixel.r > 100;
        }(),
    ],
];

// The pixels of [body] that have none of [other] within [reach].
int _alone(List<List<bool>> body, List<List<bool>> other, {int reach = 1}) {
  var alone = 0;
  for (var y = reach; y < body.length - reach; y++) {
    for (var x = reach; x < body[y].length - reach; x++) {
      if (!body[y][x]) continue;
      var met = false;
      for (var dy = -reach; dy <= reach && !met; dy++) {
        for (var dx = -reach; dx <= reach && !met; dx++) {
          met = other[y + dy][x + dx];
        }
      }
      if (!met) alone++;
    }
  }
  return alone;
}

// How tall the glass of [image] stands halfway between two islands [gap]
// apart, in logical pixels.
double _neck(RgbaImage image, double gap, {double pixelRatio = 2}) {
  final body = _bodyIn(image);
  final x = ((130 + gap / 2) * pixelRatio).floor();
  return body.where((row) => row[x]).length / pixelRatio;
}

void main() {
  startTestsFresh();

  for (final brightness in Brightness.values) {
    testWidgets('two ${brightness.name} islands closer than the blend of their '
        'group are drawn with the neck real glass has', (tester) async {
      for (final (gap, tall) in [
        (4.0, 39.0),
        (8.0, 34.0),
        (16.0, 20.0),
        (40.0, 0.0),
      ]) {
        final fake = await _draw(
          tester,
          _pair(gap),
          fake: true,
          brightness: brightness,
        );
        expect(_neck(fake, gap), closeTo(tall, 1), reason: 'gap $gap');
        if (skipProperGlassTests) continue;
        final real = await _draw(
          tester,
          _pair(gap),
          fake: false,
          brightness: brightness,
        );
        expect(_neck(real, gap), closeTo(tall, 1), reason: 'real, gap $gap');
      }
      final apart = await _draw(tester, _pair(4), fake: true, blend: 0);
      expect(_neck(apart, 4), 0);
    });
  }

  testWidgets('Skia draws the neck too, as the web does', (tester) async {
    final image = await _draw(tester, _pair(4), fake: true);
    expect(_neck(image, 4), closeTo(39, 1));
  }, skip: ui.ImageFilter.isShaderFilterSupported);

  const circle = LiquidOval();
  for (final (name, blend, bodies) in <(String, double, List<_Body>)>[
    (
      'a row',
      20,
      [
        for (var i = 0; i < 5; i++)
          _body(Rect.fromLTWH(20 + i * 50, 90, 44, 44), shape: circle),
      ],
    ),
    (
      'three circles',
      60,
      [
        _body(const Rect.fromLTWH(60, 20, 80, 80), shape: circle),
        _body(const Rect.fromLTWH(150, 30, 80, 80), shape: circle),
        _body(const Rect.fromLTWH(100, 115, 80, 80), shape: circle),
      ],
    ),
    (
      'a panel and a button',
      40,
      [
        _body(
          const Rect.fromLTWH(20, 10, 160, 200),
          shape: const LiquidRoundedSuperellipse(radius: 34),
        ),
        _body(const Rect.fromLTWH(188, 80, 80, 50)),
      ],
    ),
    (
      'turned islands',
      40,
      [
        _body(const Rect.fromLTWH(40, 70, 100, 60), angle: 0.4),
        _body(const Rect.fromLTWH(155, 80, 100, 60), angle: -0.3),
      ],
    ),
    (
      'shapes that overlap',
      40,
      [
        _body(
          const Rect.fromLTWH(40, 20, 140, 120),
          shape: const LiquidRoundedRectangle(radius: 20),
        ),
        _body(const Rect.fromLTWH(140, 100, 120, 90), shape: circle),
      ],
    ),
    (
      'shapes that overlap with no blend',
      0,
      [
        _body(const Rect.fromLTWH(40, 50, 110, 110), shape: circle),
        _body(const Rect.fromLTWH(120, 70, 110, 110), shape: circle),
      ],
    ),
    (
      'a path and an island',
      40,
      [
        _body(
          const Rect.fromLTWH(20, 40, 130, 130),
          shape: const LiquidPathShape(ringPath),
        ),
        _body(const Rect.fromLTWH(152, 80, 100, 60)),
      ],
    ),
  ]) {
    testWidgets('$name have the outline of real glass', (tester) async {
      final fake = _bodyIn(
        await _draw(tester, bodies, fake: true, blend: blend),
      );
      final real = _bodyIn(
        await _draw(tester, bodies, fake: false, blend: blend),
      );
      expect(_alone(fake, real), 0, reason: 'past the outline of real glass');
      expect(_alone(real, fake), 0, reason: 'left out');
    }, skip: skipProperGlassTests);
  }

  testWidgets('a group under a transform keeps the outline of real glass', (
    tester,
  ) async {
    for (final scale in [-1.0, 0.7]) {
      final fake = _bodyIn(
        await _draw(tester, _pair(6), fake: true, groupScale: scale),
      );
      final real = _bodyIn(
        await _draw(tester, _pair(6), fake: false, groupScale: scale),
      );
      expect(_alone(fake, real), 0, reason: 'scale $scale');
      expect(_alone(real, fake), 0, reason: 'scale $scale');
    }
  }, skip: skipProperGlassTests);

  for (final (name, bodies) in [
    ('two islands of one look', _pair(6, tint: null)),
    ('two islands of two tints', _pair(6, other: const Color(0xFFFF3B30))),
    (
      'two islands that fade',
      [
        for (final body in _pair(6, tint: null))
          _body(body.rect, tint: null, visibility: 0.5),
      ],
    ),
    (
      'three islands whose necks end within a pixel of each other',
      [
        _body(
          const Rect.fromLTWH(30, 80, 100, 60),
          tint: const Color(0x66007AFF),
        ),
        _body(
          const Rect.fromLTWH(136, 80, 42, 60),
          tint: const Color(0x66007AFF),
        ),
        _body(
          const Rect.fromLTWH(184, 80, 100, 60),
          tint: const Color(0x66007AFF),
        ),
      ],
    ),
  ]) {
    testWidgets('the body $name form shows no seam', (tester) async {
      for (final (pixelRatio, at) in [
        (2.0, Offset.zero),
        (3.0, const Offset(0.4, 0.7)),
        (2.75, const Offset(0.13, 0.21)),
        (1.0, const Offset(0.5, 0.5)),
      ]) {
        final image = await _draw(
          tester,
          bodies,
          fake: true,
          pixelRatio: pixelRatio,
          at: at,
          ground: const Color(0xFF808890),
        );
        final first = ((38 + at.dx) * pixelRatio).ceil();
        final last = ((bodies.last.rect.right - 8 + at.dx) * pixelRatio)
            .floor();
        for (final up in [-14, -5, 0, 5, 14]) {
          final y = ((110 + up + at.dy) * pixelRatio).floor();
          for (var x = first + 1; x < last; x++) {
            final here = image.rgbaAt(x, y);
            final before = image.rgbaAt(x - 1, y);
            final after = image.rgbaAt(x + 1, y);
            int off(int now, int one, int two) => (2 * now - one - two).abs();
            expect(
              [
                off(here.r, before.r, after.r),
                off(here.g, before.g, after.g),
                off(here.b, before.b, after.b),
              ].reduce(math.max),
              lessThanOrEqualTo(6 / math.min(pixelRatio, 2) + 2),
              reason: 'at pixel ($x, $y) of $pixelRatio, moved by $at',
            );
          }
        }
      }
    });
  }

  testWidgets('where fading glass overlaps other glass, each is as it is '
      'alone on its side of the middle', (tester) async {
    final image = await _draw(
      tester,
      [
        _body(
          const Rect.fromLTWH(40, 40, 120, 120),
          tint: null,
          visibility: 0.5,
        ),
        _body(const Rect.fromLTWH(120, 40, 120, 120), tint: null),
      ],
      fake: true,
      blend: 4,
      ground: const Color(0xFF808890),
    );
    int redAt(int x) => image.rgbaAt(x * 2, 100 * 2).r;
    expect(redAt(190) - redAt(90), greaterThan(10));
    expect(redAt(130), closeTo(redAt(90), 4));
    expect(redAt(150), closeTo(redAt(190), 4));
  });

  testWidgets('no shadow of one island lies on the glass between two', (
    tester,
  ) async {
    const shadow = LiquidGlassShadow(
      color: Color(0x80000000),
      spreadRadius: 6,
    );
    // The red halfway between the islands, and at the middle of one.
    Future<(int, int)> reds(
      double visibility,
      List<LiquidGlassShadow> shadows,
    ) async {
      final image = await _draw(
        tester,
        [
          for (final body in _pair(4, tint: null))
            _body(body.rect, tint: null, visibility: visibility),
        ],
        fake: true,
        ground: const Color(0xFFFF8040),
        settings: LiquidGlassSettings.custom(
          colorModel: const LiquidGlassColorModel.direct(),
          blur: 0,
          shadows: shadows,
        ),
      );
      return (
        image.rgbaAt(132 * 2, 110 * 2).r,
        image.rgbaAt(80 * 2, 110 * 2).r,
      );
    }

    final (bare, _) = await reds(1, const []);
    final (neck, _) = await reds(1, const [shadow]);
    expect(neck, closeTo(bare, 1));

    // Glass half there leaves half of the shadows under it, of both islands
    // between the two.
    final (fadingNeck, fadingBody) = await reds(0.5, const [shadow]);
    expect(fadingBody, lessThan(bare - 20));
    expect(bare - fadingNeck, lessThanOrEqualTo(2 * (bare - fadingBody)));
  });
}
