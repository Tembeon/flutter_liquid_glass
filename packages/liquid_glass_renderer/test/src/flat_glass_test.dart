// Flat glass stands in for full glass: the bodies full glass has, in the same
// place in the same frame, filled and read from nothing.
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import 'shared.dart';

const _view = Size(300, 200);
const _ground = Color(0xFF3060C0);
const _blue = Color(0xFF007AFF);
const _pill = LiquidRoundedSuperellipse(radius: 30);

LiquidGlassThemeData _theme({
  Brightness brightness = Brightness.light,
  bool highContrast = false,
  bool reduceTransparency = false,
  LiquidGlassStandIn standIn = LiquidGlassStandIn.flat,
}) => LiquidGlassThemeData(
  brightness: brightness,
  highContrast: highContrast,
  reduceTransparency: reduceTransparency,
  fallback: LiquidGlassFallback.always,
  standIn: standIn,
);

Widget _page(
  Widget glass, {
  LiquidGlassThemeData? theme,
  Color ground = _ground,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: LiquidGlassTheme(
    data: theme ?? _theme(),
    child: Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: ground)),
        Positioned.fill(child: glass),
      ],
    ),
  ),
);

Widget _shape(
  Rect rect, {
  LiquidShape shape = _pill,
  Color? tint,
  double visibility = 1,
}) => Positioned.fromRect(
  rect: rect,
  child: LiquidGlassVisibility(
    visibility: visibility,
    child: LiquidGlass(
      shape: shape,
      tint: tint,
      child: const SizedBox.expand(),
    ),
  ),
);

Widget _layer(
  List<Widget> shapes, {
  LiquidGlassSettings settings = const LiquidGlassSettings.ios27Regular(
    castsShadow: false,
  ),
  double? blend,
}) {
  final stack = Stack(clipBehavior: Clip.none, children: shapes);
  return LiquidGlassLayer(
    settings: settings,
    child: blend == null
        ? stack
        : LiquidGlassBlendGroup(blend: blend, child: stack),
  );
}

const _rect = Rect.fromLTWH(60, 60, 180, 80);

void _expectColor(RgbaImage image, Offset at, Color color, {String? reason}) {
  final (:r, :g, :b, a: _) = image.rgbaAt(at.dx.round(), at.dy.round());
  for (final (is_, wanted) in [(r, color.r), (g, color.g), (b, color.b)]) {
    expect(is_, closeTo(wanted * 255, 2), reason: '$reason: $r $g $b');
  }
}

void main() {
  group('a body is filled', () {
    const clear = LiquidGlassSettings.ios27Clear();
    for (final (name, theme, glass, fill) in [
      ('white in light', _theme(), _layer([_shape(_rect)]), 0xD9FFFFFF),
      (
        'grey in dark',
        _theme(brightness: Brightness.dark),
        _layer([_shape(_rect)]),
        0xEB2C2C2E,
      ),
      (
        'thinly in clear glass',
        _theme(),
        _layer([_shape(_rect)], settings: clear),
        0x40FFFFFF,
      ),
      (
        'with its tint',
        _theme(),
        _layer([_shape(_rect, tint: _blue)]),
        0xFF007AFF,
      ),
      (
        'by its visibility',
        _theme(),
        _layer([_shape(_rect, tint: _blue, visibility: 0.5)]),
        0x80007AFF,
      ),
      (
        'opaquely under Reduce Transparency',
        _theme(reduceTransparency: true),
        _layer([_shape(_rect)]),
        0xFFFFFFFF,
      ),
    ]) {
      testWidgets(name, (tester) async {
        useView(tester, _view);
        final image = await pumpViewImage(tester, _page(glass, theme: theme));
        _expectColor(
          image,
          _rect.center,
          Color.alphaBlend(Color(fill), _ground),
          reason: name,
        );
        _expectColor(image, const Offset(20, 20), _ground, reason: 'around');
        expect(
          tester.layers.whereType<BackdropFilterLayer>().where(
            (layer) => layer.runtimeType == BackdropFilterLayer,
          ),
          isEmpty,
        );
      });
    }

    testWidgets('darkly in clear glass that iOS darkens, whose text is light', (
      tester,
    ) async {
      useView(tester, _view);
      for (final theme in [
        _theme(highContrast: true),
        _theme(reduceTransparency: true),
        _theme(highContrast: true, reduceTransparency: true),
      ]) {
        final image = await pumpViewImage(
          tester,
          _page(
            _layer([_shape(_rect)], settings: clear),
            theme: theme,
            ground: const Color(0xFFFFFFFF),
          ),
        );
        final center = image.rgbaAt(150, 100);
        final luminance = Color.fromARGB(
          255,
          center.r,
          center.g,
          center.b,
        ).computeLuminance();
        expect(1.05 / (luminance + 0.05), greaterThan(4.5), reason: '$theme');
      }
    });
  });

  testWidgets('its bodies are those of fake glass, apart, running together, '
      'turned and cut', (tester) async {
    useView(tester, _view);
    final path = LiquidPathShape(
      (size) => Path()
        ..moveTo(size.width / 2, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close(),
    );
    for (final (name, glass) in [
      (
        'two that stand apart',
        _layer([
          _shape(const Rect.fromLTWH(20, 60, 100, 60), tint: _blue),
          _shape(
            const Rect.fromLTWH(160, 60, 60, 60),
            tint: _blue,
            shape: const LiquidOval(),
          ),
        ], blend: 20),
      ),
      (
        'two that run together',
        _layer([
          _shape(const Rect.fromLTWH(30, 60, 100, 60), tint: _blue),
          _shape(const Rect.fromLTWH(140, 60, 100, 60), tint: _blue),
        ], blend: 40),
      ),
      (
        'two of two tints',
        _layer([
          _shape(const Rect.fromLTWH(30, 60, 100, 60), tint: _blue),
          _shape(
            const Rect.fromLTWH(140, 60, 100, 60),
            tint: const Color(0xFF20A040),
          ),
        ], blend: 40),
      ),
      ('a path', _layer([_shape(_rect, shape: path, tint: _blue)])),
      (
        'one that is turned',
        Transform.rotate(
          angle: 0.4,
          child: _layer([_shape(_rect, tint: _blue)]),
        ),
      ),
      (
        'one that is cut',
        LiquidGlassLayer(
          settings: const LiquidGlassSettings.ios27Regular(castsShadow: false),
          child: ClipRect(
            clipper: const _LeftHalf(),
            child: Stack(children: [_shape(_rect, tint: _blue)]),
          ),
        ),
      ),
    ]) {
      const white = Color(0xFFFFFFFF);
      final flat = await pumpViewImage(tester, _page(glass, ground: white));
      final fake = await pumpViewImage(
        tester,
        _page(
          glass,
          ground: white,
          theme: _theme(standIn: LiquidGlassStandIn.fake),
        ),
      );
      var held = 0;
      var off = 0;
      for (var y = 0; y < _view.height; y++) {
        for (var x = 0; x < _view.width; x++) {
          final here = flat.rgbaAt(x, y).r;
          if (here < 128) held++;
          if ((here - fake.rgbaAt(x, y).r).abs() > 150) off++;
        }
      }
      expect(held, greaterThan(2000), reason: name);
      expect(off, lessThan(5), reason: '$name: $off of $held pixels');
    }
  }, skip: skipProperGlassTests);

  testWidgets('shapes of two tints mix across their neck', (tester) async {
    useView(tester, _view);
    final image = await pumpViewImage(
      tester,
      _page(
        _layer([
          _shape(
            const Rect.fromLTWH(30, 60, 100, 60),
            tint: const Color(0xFFFF0000),
          ),
          _shape(
            const Rect.fromLTWH(140, 60, 100, 60),
            tint: const Color(0xFF0000FF),
          ),
        ], blend: 40),
      ),
    );
    _expectColor(image, const Offset(60, 90), const Color(0xFFFF0000));
    _expectColor(image, const Offset(210, 90), const Color(0xFF0000FF));
    var steepest = 0;
    for (var x = 100; x < 170; x++) {
      steepest = math.max(
        steepest,
        (image.rgbaAt(x, 90).r - image.rgbaAt(x + 1, 90).r).abs(),
      );
    }
    expect(steepest, lessThan(24));
    expect(image.rgbaAt(135, 90).r, closeTo(128, 8));
    expect(image.rgbaAt(135, 90).b, closeTo(128, 8));
  });

  testWidgets('a glow lights an opaque body by the law of glass, as far as the '
      'body shows, and nothing past its edge', (tester) async {
    useView(tester, _view);
    const body = Rect.fromLTWH(40, 40, 200, 100);
    const glow = LiquidGlassGlow(
      center: Offset(50, 50),
      sigma: 30,
      gain: 0.5,
      wash: 0.05,
    );
    Future<RgbaImage> pump(LiquidGlassGlow? glow, double visibility) async {
      final frame = ValueNotifier(
        LiquidGlassShapeFrame(
          shape: _pill,
          tint: const Color(0xFF606020),
          glow: glow,
          visibility: visibility,
        ),
      );
      addTearDown(frame.dispose);
      return await pumpViewImage(
        tester,
        _page(
          _layer([
            Positioned.fromRect(
              rect: body,
              child: LiquidGlass.live(
                frame: frame,
                child: const SizedBox.expand(),
              ),
            ),
          ]),
        ),
      );
    }

    for (final visibility in [1.0, 0.5]) {
      final plain = await pump(null, visibility);
      final lit = await pump(glow, visibility);
      final whole = await pump(null, 1);
      for (final away in [0, 25, 50, 120]) {
        final x = (body.left + glow.center.dx).round() + away;
        final y = (body.top + glow.center.dy).round();
        final spot =
            glow.gain * math.exp(-away * away / (2 * glow.sigma * glow.sigma));
        int lifted(int fill) =>
            (((fill + 255 * glow.wash) * (1 + spot) - fill) * visibility)
                .round();
        final (:r, :g, :b, a: _) = plain.rgbaAt(x, y);
        final own = whole.rgbaAt(x, y);
        final now = lit.rgbaAt(x, y);
        final reason = '$away from the spot at visibility $visibility';
        expect(now.r - r, closeTo(lifted(own.r), 2), reason: reason);
        expect(now.g - g, closeTo(lifted(own.g), 2), reason: reason);
        expect(now.b - b, closeTo(lifted(own.b), 2), reason: reason);
      }
      for (final x in [30, 250]) {
        expect(lit.rgbaAt(x, 90), plain.rgbaAt(x, 90));
      }
    }
  });

  testWidgets('a body moves in the frame its shape does, though its layer does '
      'not paint', (tester) async {
    useView(tester, _view);
    final by = ValueNotifier<double>(0);
    addTearDown(by.dispose);
    final page = _page(
      LiquidGlassLayer(
        settings: const LiquidGlassSettings.ios27Regular(castsShadow: false),
        child: Stack(
          children: [
            Positioned(
              left: 20,
              top: 60,
              child: RepaintBoundary(
                child: ValueListenableBuilder(
                  valueListenable: by,
                  builder: (_, by, child) => Transform.translate(
                    offset: Offset(by, 0),
                    child: child,
                  ),
                  child: const LiquidGlass(
                    shape: _pill,
                    tint: _blue,
                    child: SizedBox(width: 80, height: 80),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final view = CapturingView(
      tester,
      physicalSize: _view,
      devicePixelRatio: 1,
    );
    await tester.pumpWidget(
      wrapWithView: false,
      View(view: view, child: page),
    );
    by.value = 150;
    await tester.pump();
    final bytes = await view.bytes(tester);
    int redAt(int x, int y) => bytes[(y * _view.width.toInt() + x) * 4];
    expect(redAt(60, 100), closeTo(_ground.r * 255, 2));
    expect(redAt(210, 100), closeTo(0, 2));
    await tester.pumpWidget(
      wrapWithView: false,
      const ViewCollection(views: []),
    );
  });

  testWidgets('its content blur blurs glass and child together', (
    tester,
  ) async {
    useView(tester, _view);
    final frame = ValueNotifier(
      const LiquidGlassLayerFrame(
        settings: LiquidGlassSettings.ios27Regular(castsShadow: false),
      ),
    );
    addTearDown(frame.dispose);
    final page = _page(
      LiquidGlassLayer.live(
        frame: frame,
        child: Stack(children: [_shape(_rect, tint: _blue)]),
      ),
    );
    final sharp = await pumpViewImage(tester, page);
    frame.value = const LiquidGlassLayerFrame(
      settings: LiquidGlassSettings.ios27Regular(castsShadow: false),
      contentBlurSigma: 6,
    );
    final blurred = await pumpViewImage(tester, page);
    _expectColor(sharp, const Offset(150, 55), _ground);
    expect(
      (blurred.rgbaAt(150, 55).r - sharp.rgbaAt(150, 55).r).abs(),
      greaterThan(4),
    );
    _expectColor(blurred, _rect.center, _blue);
  });
}

class _LeftHalf extends CustomClipper<Rect> {
  const _LeftHalf();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, 0, size.width / 2, size.height);

  @override
  bool shouldReclip(_LeftHalf oldClipper) => false;
}
