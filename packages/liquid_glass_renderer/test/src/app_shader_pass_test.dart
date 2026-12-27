import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import 'shader_probe.dart';
import 'shared.dart';

const _view = Size(300, 200);
const _boundary = Key('boundary');
const _filter = Rect.fromLTWH(107, 83, 100, 60);

/// Shows the backdrop and, over it, how far each fragment lies in `uRect`.
const _source = '''
#version 460 core
#include <flutter/runtime_effect.glsl>
uniform vec2 uSize;
uniform vec4 uRect;
uniform sampler2D uInput;
out vec4 fragColor;
void main() {
  vec2 at = FlutterFragCoord().xy;
  vec4 under = texture(uInput, at / uSize);
  vec2 share = (at - uRect.xy) / (uRect.zw - uRect.xy);
  fragColor = vec4(mix(under.rgb, vec3(share, 0.0) * under.a, 0.5), under.a);
}
''';

final _passes = <String, Widget Function(Widget child)>{
  'no pass': (child) => child,
  'an opacity': (child) => Opacity(opacity: 0.6, child: child),
  'two opacities': (child) => Opacity(
    opacity: 0.8,
    child: Opacity(opacity: 0.75, child: child),
  ),
  "an app's layer that fades": (child) => AppLayered(alpha: 153, child: child),
  'a color filter': _tinted,
  'an opacity in a color filter': (child) =>
      _tinted(Opacity(opacity: 0.6, child: child)),
  'a clip that saves a layer': _saved,
  'an opacity in a clip that saves a layer': (child) =>
      _saved(Opacity(opacity: 0.6, child: child)),
};

Widget _tinted(Widget child) => ColorFiltered(
  colorFilter: const ColorFilter.mode(Color(0x30FF0000), BlendMode.srcATop),
  child: child,
);

Widget _saved(Widget child) =>
    ClipRect(clipBehavior: Clip.antiAliasWithSaveLayer, child: child);

/// What the pass holds under the filter, in the coordinates of a panel whose
/// corner lies at `corner`.
final _under = <String, Widget? Function(Offset corner)>{
  'alone': (_) => null,
  'on a ground': (_) =>
      const Positioned.fill(child: ColoredBox(color: Color(0xFFF0C040))),
  'over a corner of a box': (corner) => Positioned.fromRect(
    rect: const Rect.fromLTWH(190, 130, 40, 40).shift(-corner),
    child: const ColoredBox(color: Color(0xFFF0C040)),
  ),
};

void main() {
  late ui.FragmentProgram program;
  setUpAll(() async => program = await compiledProgram(_source));
  setUp(() => debugLiquidGlassReadsCopies = false);

  // The panel's corner lies at [corner], the filter always in one place.
  Widget scene(
    Offset corner,
    Widget Function(Widget child) pass, {
    Widget? under,
    Widget? after,
    bool clipped = false,
  }) {
    final filter = Positioned.fromRect(
      rect: _filter.shift(-corner),
      child: LiquidGlassBackdropFilter(
        effect: LiquidGlassFilterEffect.shader(program, reach: 2),
        child: const SizedBox.expand(),
      ),
    );
    final panel = Stack(children: [?under, filter, ?after]);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: _boundary,
        child: Stack(
          children: [
            Positioned.fill(child: underlayPage()),
            Positioned.fromRect(
              rect: Rect.fromPoints(corner, const Offset(280, 180)),
              child: ClipRect(
                child: pass(
                  clipped
                      ? ClipRect(
                          clipper: _Keeps(_filter.shift(-corner)),
                          child: panel,
                        )
                      : panel,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<Uint8List> filterIn(WidgetTester tester, Widget scene) async {
    await tester.pumpWidget(scene);
    final all = await boundaryPixels(tester, find.byKey(_boundary));
    final within = _filter.deflate(2);
    return Uint8List.fromList([
      for (var y = within.top.toInt(); y < within.bottom; y++)
        ...all.sublist(
          4 * (y * _view.width.toInt() + within.left.toInt()),
          4 * (y * _view.width.toInt() + within.right.toInt()),
        ),
    ]);
  }

  // Impeller opens no pass for an opacity that holds the filter alone: it has
  // the filter take the opacity on.
  for (final (name, under, clipped) in [
    for (final name in _passes.keys)
      for (final under in _under.keys)
        for (final clipped in [false, true]) (name, under, clipped),
  ]) {
    testWidgets(
      "an app's shader $under in $name${clipped ? ', in a clip,' : ''} "
      'draws where it lies',
      (tester) async {
        useView(tester, _view);
        registerAppLayer();
        Future<Uint8List> at(Offset corner) => filterIn(
          tester,
          scene(
            corner,
            _passes[name]!,
            under: _under[under]!(corner),
            clipped: clipped,
          ),
        );
        final atOrigin = await at(Offset.zero);
        for (final corner in [const Offset(47, 63), _filter.topLeft]) {
          expect(
            largestDifference(await at(corner), atOrigin),
            lessThanOrEqualTo(2),
            reason: 'in a panel at $corner',
          );
        }
      },
      skip: skipProperGlassTests,
    );
  }

  testWidgets(
    "an app's shader in an opacity shows the page beside a box it does "
    'not touch',
    (tester) async {
      useView(tester, _view);
      Widget faded({Widget? after}) =>
          scene(Offset.zero, _passes['an opacity']!, after: after);
      final alone = await filterIn(tester, faded());
      const box = Positioned(
        left: 230,
        top: 150,
        width: 20,
        height: 20,
        child: ColoredBox(color: Color(0xFFF0C040)),
      );
      expect(
        largestDifference(await filterIn(tester, faded(after: box)), alone),
        lessThanOrEqualTo(2),
      );
    },
    skip: skipProperGlassTests,
  );

  testWidgets(
    "an app's shader stays where it lies as its opacity comes to hold more "
    'and less, and ends',
    (tester) async {
      useView(tester, _view);
      Widget faded(Offset corner, ({double opacity, bool box}) state) => scene(
        corner,
        (child) => Opacity(opacity: state.opacity, child: child),
        // A boundary that stays, so that the opacity is not painted again as
        // what it holds goes.
        under: Positioned.fill(
          child: RepaintBoundary(
            child: state.box
                ? const ColoredBox(color: Color(0xFFF0C040))
                : const SizedBox.expand(),
          ),
        ),
        clipped: true,
      );
      const states = [
        (opacity: 0.6, box: false),
        (opacity: 0.6, box: true),
        (opacity: 1.0, box: false),
      ];
      final still = {
        for (final state in states)
          state: await filterIn(tester, faded(Offset.zero, state)),
      };
      for (final i in [0, 1, 0, 2, 0, 1, 2]) {
        expect(
          largestDifference(
            await filterIn(tester, faded(const Offset(47, 63), states[i])),
            still[states[i]]!,
          ),
          lessThanOrEqualTo(2),
          reason: '${states[i]}',
        );
      }
    },
    skip: skipProperGlassTests,
  );
}

class const _Keeps(final Rect rect) extends CustomClipper<Rect> {
  @override
  Rect getClip(Size size) => rect;

  @override
  bool shouldReclip(_Keeps oldClipper) => oldClipper.rect != rect;
}
