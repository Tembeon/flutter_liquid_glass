// A fade that holds more than one read of the backdrop shows its share of what
// it shows when whole, over the page: glass, filters and pictures that come and
// go together, as the buttons of a bar do.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/fade_seed_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_render_object.dart';
import 'package:liquid_glass_test/same_bytes.dart';

import 'shader_probe.dart';
import 'shared.dart';

const _view = Size(300, 200);
const _boundary = Key('boundary');
const _places = [
  Rect.fromLTWH(60, 50, 100, 50),
  Rect.fromLTWH(150, 110, 100, 50),
  Rect.fromLTWH(180, 40, 60, 40),
];

/// Shows the page's colors turned over, and where in the filter's rect each
/// pixel lies.
const _shader = '''
#version 460 core
#include <flutter/runtime_effect.glsl>
uniform vec2 uSize;
uniform vec4 uRect;
uniform sampler2D uInput;
out vec4 fragColor;
void main() {
  vec4 under = texture(uInput, FlutterFragCoord().xy / uSize);
  vec2 share = (FlutterFragCoord().xy - uRect.xy) / (uRect.zw - uRect.xy);
  vec3 color = mix(under.a - under.rgb, vec3(share, 0.0) * under.a, 0.5);
  fragColor = vec4(color, under.a);
}
''';

typedef _Fade = Widget Function(double opacity, Widget child);

Widget _plain(double opacity, Widget child) =>
    Opacity(opacity: opacity, child: child);

final _fades = <String, _Fade>{
  'in no clip': _plain,
  'in a transition': (opacity, child) =>
      FadeTransition(opacity: AlwaysStoppedAnimation(opacity), child: child),
  'around a clip': (opacity, child) =>
      _plain(opacity, _cut(Clip.hardEdge, child)),
  'in a clip': (opacity, child) => _cut(Clip.hardEdge, _plain(opacity, child)),
  'in a clip that saves a layer': (opacity, child) =>
      _cut(Clip.antiAliasWithSaveLayer, _plain(opacity, child)),
  'in a rounded clip': (opacity, child) => ClipRRect(
    clipper: const _Rounded(),
    child: _cut(Clip.hardEdge, _plain(opacity, child)),
  ),
  'in a fade that holds more': (opacity, child) => Opacity(
    opacity: opacity == 0.6 ? 0.8 : opacity,
    child: Stack(
      children: [
        _plain(opacity == 0.6 ? 0.75 : opacity, child),
        Positioned(
          left: 60,
          top: 150,
          child: _plain(opacity == 0.6 ? 0.75 : opacity, const _Label()),
        ),
      ],
    ),
  ),
  'moved': (opacity, child) => Transform.translate(
    offset: const Offset(20, 10),
    child: _plain(
      opacity,
      Transform.translate(offset: const Offset(-20, -10), child: child),
    ),
  ),
};

Widget _cut(Clip behavior, Widget child) => ClipRect(
  clipper: const _Cut(Rect.fromLTRB(47, 33, 270, 180)),
  clipBehavior: behavior,
  child: child,
);

void main() {
  late final ui.FragmentProgram program;
  setUpAll(() async {
    await precacheLiquidGlass();
    program = await compiledProgram(_shader);
  });

  Widget filter(LiquidGlassFilterEffect effect) => LiquidGlassBackdropFilter(
    effect: effect,
    child: const SizedBox.expand(),
  );
  final contents = <String, List<Widget> Function()>{
    'two glasses': () => const [_Glass(), _Glass()],
    'glass and a label over it': () => const [_Glass(), _Label.beside()],
    'glass over a label': () => const [_Label.beside(), _Glass()],
    'two filters': () => [
      filter(
        LiquidGlassFilterEffect.image(
          ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
          reach: 18,
        ),
      ),
      filter(LiquidGlassFilterEffect.shader(program, reach: 2)),
    ],
    'a shader and a label it does not touch': () => [
      filter(LiquidGlassFilterEffect.shader(program, reach: 2)),
      const Align(alignment: Alignment.bottomRight, child: _Label()),
    ],
    'glass and a filter': () => [
      const _Glass(),
      filter(LiquidGlassFilterEffect.shader(program, reach: 2)),
    ],
    'glass that fades alone in it, and a label': () => const [
      Opacity(opacity: 0.5, child: _Glass()),
      _Label(),
    ],
  };

  Future<void> check(
    WidgetTester tester, {
    required _Fade fade,
    required List<Widget> content,
    required bool planned,
    required bool fake,
  }) async {
    useView(tester, _view);
    debugLiquidGlassReadsCopies = planned;
    Future<Uint8List> at(double opacity) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        LiquidGlassTheme(
          data: LiquidGlassThemeData(
            fallback: fake
                ? LiquidGlassFallback.always
                : LiquidGlassFallback.whereWeak,
            standIn: LiquidGlassStandIn.fake,
          ),
          child: _page(fade(opacity, _Content(content))),
        ),
      );
      if (opacity > 0) {
        expect(
          tester.allRenderObjects.whereType<LiquidGlassRenderObject>().map(
            (glass) => glass.readsBackdrop,
          ),
          everyElement(isTrue),
        );
      }
      return boundaryPixels(tester, find.byKey(_boundary));
    }

    final bare = await at(0);
    final whole = await at(1);
    final part = await at(0.6);
    var (worst, where) = (0.0, 0);
    for (var i = 0; i < part.length; i++) {
      final off = (part[i] - (bare[i] * 0.4 + whole[i] * 0.6)).abs();
      if (off > worst) (worst, where) = (off, i ~/ 4);
    }
    // Impeller blurs from the corner of the pass, which the fade may move.
    expect(
      worst,
      lessThanOrEqualTo(6),
      reason: 'at ${where % _view.width}, ${where ~/ _view.width}',
    );
  }

  for (final fake in [false, true]) {
    for (final planned in [false, true]) {
      for (final MapEntry(key: name, value: fade) in _fades.entries) {
        for (final MapEntry(key: held, value: content) in contents.entries) {
          testWidgets(
            '$held${fake ? ', fake,' : ''} in one fade $name '
            '${planned ? 'over what no copy draws' : 'with no composer'} '
            'show their share',
            (tester) => check(
              tester,
              fade: fade,
              content: content(),
              planned: planned,
              fake: fake,
            ),
            skip: skipProperGlassTests,
          );
        }
      }
    }
  }

  testWidgets(
    'a fade that goes on draws every frame as one that begins there',
    (tester) async {
      useView(tester, _view);
      debugLiquidGlassReadsCopies = false;
      final fade = ValueNotifier<double>(1);
      final label = ValueNotifier(false);
      addTearDown(fade.dispose);
      addTearDown(label.dispose);
      Widget scene() => _page(
        ListenableBuilder(
          listenable: fade,
          child: _Content([
            const _Glass(),
            RepaintBoundary(
              child: ValueListenableBuilder(
                valueListenable: label,
                builder: (context, shows, _) =>
                    shows ? const _Label.beside() : const SizedBox(),
              ),
            ),
            filter(LiquidGlassFilterEffect.shader(program, reach: 2)),
          ]),
          builder: (context, child) => FadeTransition(
            opacity: AlwaysStoppedAnimation(fade.value),
            child: child,
          ),
        ),
      );
      Iterable<FadeSeedLayer> seeds() =>
          tester.layers.whereType<FadeSeedLayer>().where((seed) => seed.seeded);

      await tester.pumpWidget(scene());
      final went = <Uint8List>[];
      const steps = [
        (1.0, false),
        (0.7, false),
        (0.4, true),
        (0.0, true),
        (0.3, true),
        (0.3, false),
        (1.0, false),
        (1.0, true),
        (0.5, true),
      ];
      for (final (opacity, shows) in steps) {
        fade.value = opacity;
        label.value = shows;
        await tester.pump();
        expect(
          seeds(),
          hasLength(opacity == 0 || opacity == 1 ? 0 : 1),
          reason: 'at $opacity',
        );
        went.add(await boundaryPixels(tester, find.byKey(_boundary)));
      }
      for (final (i, (opacity, shows)) in steps.indexed) {
        await tester.pumpWidget(const SizedBox());
        fade.value = opacity;
        label.value = shows;
        await tester.pumpWidget(scene());
        expect(
          await boundaryPixels(tester, find.byKey(_boundary)),
          sameBytesAs(went[i]),
          reason: 'step $i',
        );
      }
    },
    skip: skipProperGlassTests,
  );

  testWidgets(
    "an app's own layer that fades more than glass shows its share",
    (tester) {
      registerAppLayer();
      return check(
        tester,
        fade: (opacity, child) =>
            AppLayered(alpha: (opacity * 255).round(), child: child),
        content: contents['two glasses']!(),
        planned: false,
        fake: false,
      );
    },
    skip: skipProperGlassTests,
  );
}

Widget _page(Widget content) => Directionality(
  textDirection: TextDirection.ltr,
  child: RepaintBoundary(
    key: _boundary,
    child: Stack(
      fit: StackFit.expand,
      children: [
        // The rim of fake glass adds light, and a share of it cannot be told
        // where the whole is past white: the screen cuts it there, and the
        // pass of a fade does not where it holds more than white, as Metal's
        // passes of wide gamut do. So nothing on the page is white.
        AppLayered(
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: const BoxDecoration(color: Color(0x40000000)),
            child: underlayPage(),
          ),
        ),
        content,
      ],
    ),
  ),
);

class const _Content(final List<Widget> content) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      for (final (i, child) in content.indexed)
        Positioned.fromRect(rect: _places[i], child: child),
    ],
  );
}

class const _Glass() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const LiquidGlassLayer(
    settings: LiquidGlassSettings.custom(
      colorModel: LiquidGlassColorModel.direct(),
      blur: 8,
    ),
    child: LiquidGlass(
      shape: LiquidRoundedSuperellipse(radius: 20),
      child: SizedBox.expand(),
    ),
  );
}

class const _Label() extends StatelessWidget {
  // Reaches out of its place to the one beside it.
  const factory _Label.beside() = _WideLabel;

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 20,
    height: 10,
    child: ColoredBox(color: Color(0xFFF0C040)),
  );
}

class const _WideLabel() extends _Label {
  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: const Offset(-20, -30),
    child: const Align(alignment: Alignment.topLeft, child: _Label()),
  );
}

class const _Cut(final Rect rect) extends CustomClipper<Rect> {
  @override
  Rect getClip(Size size) => rect;

  @override
  bool shouldReclip(_Cut oldClipper) => oldClipper.rect != rect;
}

class const _Rounded() extends CustomClipper<RRect> {
  @override
  RRect getClip(Size size) =>
      RRect.fromLTRBR(50, 40, 260, 170, const Radius.circular(30));

  @override
  bool shouldReclip(_Rounded oldClipper) => false;
}
