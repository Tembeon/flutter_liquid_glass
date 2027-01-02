import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart'
    show MeasuredPathShape;
import 'package:liquid_glass_renderer/src/rendering/consolidated_fake_glass_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/debug.dart';
import 'package:liquid_glass_test/same_bytes.dart';

import 'path_outlines.dart';
import 'shared.dart';

const _view = Size(320, 260);
const _settings = LiquidGlassSettings.ios27Regular(castsShadow: false);

/// [glass] over stripes any frost changes, in full glass or fake glass.
Widget _page(Widget glass, {required bool fake}) => Directionality(
  textDirection: TextDirection.ltr,
  child: LiquidGlassTheme(
    data: LiquidGlassThemeData(
      fallback: fake
          ? LiquidGlassFallback.always
          : LiquidGlassFallback.whereUnavailable,
      standIn: LiquidGlassStandIn.fake,
    ),
    child: Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF1E3A8A), Color(0xFFF8FAFC)],
                stops: [0.5, 0.5],
                tileMode: TileMode.repeated,
                begin: Alignment.topLeft,
                end: Alignment(-0.97, -0.96),
              ),
            ),
          ),
        ),
        glass,
      ],
    ),
  ),
);

Widget _at(
  Rect rect,
  LiquidShape shape, {
  Color? tint,
  Widget child = const SizedBox.expand(),
}) => Positioned.fromRect(
  rect: rect,
  child: LiquidGlass(shape: shape, tint: tint, child: child),
);

Widget _layer(
  List<Widget> children, {
  LiquidGlassSettings settings = _settings,
  double? blend,
}) {
  final stack = Stack(clipBehavior: Clip.none, children: children);
  return LiquidGlassLayer(
    settings: settings,
    child: blend == null
        ? stack
        : LiquidGlassBlendGroup(blend: blend, child: stack),
  );
}

bool _differs(RgbaImage a, RgbaImage b, int x, int y, {int by = 6}) {
  final p = a.rgbaAt(x, y);
  final q = b.rgbaAt(x, y);
  return [p.r - q.r, p.g - q.g, p.b - q.b].any((d) => d.abs() > by);
}

int _apart(RgbaImage a, RgbaImage b, int x, int y) {
  final p = a.rgbaAt(x, y);
  final q = b.rgbaAt(x, y);
  return [
    (p.r - q.r).abs(),
    (p.g - q.g).abs(),
    (p.b - q.b).abs(),
  ].reduce(math.max);
}

final List<Offset> _besides = [
  for (final far in const [1.0, 2.0])
    for (var turn = 0; turn < 16; turn++)
      Offset.fromDirection(turn * math.pi / 8, far),
];

/// Expects [glass] to change [bare] inside [outline] and nowhere outside it,
/// leaving out a pixel and a half along the edge.
void _expectGlassIn(
  RgbaImage glass,
  RgbaImage bare,
  Path outline, {
  String? reason,
}) {
  var inside = 0;
  var changed = 0;
  final stray = <Offset>[];
  for (var y = 0; y < glass.height; y++) {
    for (var x = 0; x < glass.width; x++) {
      final at = Offset(x + 0.5, y + 0.5);
      final holds = outline.contains(at);
      final differs = _differs(glass, bare, x, y);
      if (!holds && !differs) continue;
      final onEdge = _besides.any(
        (beside) => outline.contains(at + beside) != holds,
      );
      if (onEdge) continue;
      if (!holds) {
        stray.add(at);
        continue;
      }
      inside++;
      if (differs) changed++;
    }
  }
  expect(stray, isEmpty, reason: '$reason: glass outside the outline');
  expect(inside, greaterThan(100), reason: reason);
  expect(changed / inside, greaterThan(0.95), reason: reason);
}

Path _placed(Path Function(Size) outline, Rect rect) =>
    outline(rect.size).shift(rect.topLeft);

void main() {
  for (final fake in [false, true]) {
    final kind = fake ? 'fake glass' : 'full glass';

    group('in $kind', () {
      for (final (what, castsShadow, fused) in [
        ('with no shadow', false, false),
        ('its shadow too', true, false),
        ('what it forms with a shape beside it too', false, true),
      ]) {
        testWidgets('an outline whose code changed shows after a hot reload, '
            '$what', (tester) async {
          useView(tester, _view);
          var edited = false;
          Path outline(Size size) => (edited ? starPath : bubblePath)(size);
          final shape = LiquidPathShape(outline);
          Widget page(Key key) => KeyedSubtree(
            key: key,
            child: _page(
              _layer(
                [
                  Positioned.fromRect(
                    rect: fused
                        ? const Rect.fromLTWH(40, 30, 110, 150)
                        : const Rect.fromLTWH(40, 30, 200, 150),
                    child: LiquidGlass(
                      shape: shape,
                      clipBehavior: Clip.antiAlias,
                      child: const ColoredBox(
                        color: Color(0x80FF0000),
                        child: SizedBox.expand(),
                      ),
                    ),
                  ),
                  if (fused)
                    _at(
                      const Rect.fromLTWH(156, 60, 90, 90),
                      const LiquidOval(),
                    ),
                ],
                blend: fused ? 30 : null,
                settings: LiquidGlassSettings.ios27Regular(
                  castsShadow: castsShadow,
                ),
              ),
              fake: fake,
            ),
          );
          const shown = Key('shown');
          final before = await pumpViewImage(tester, page(shown));
          edited = true;
          tester.binding.buildOwner!.reassemble(tester.binding.rootElement!);
          for (final view in tester.binding.renderViews) {
            view.reassemble();
          }
          final reloaded = await pumpViewImage(tester, page(shown));
          MeasuredPathShape.debugForget();
          final anew = await pumpViewImage(tester, page(const Key('anew')));
          int apart(RgbaImage a, RgbaImage b) => [
            for (var y = 0; y < a.height; y++)
              for (var x = 0; x < a.width; x++)
                if (_differs(a, b, x, y)) 1,
          ].length;
          expect(apart(before, anew), greaterThan(1000));
          expect(apart(reloaded, anew), 0);
        });
      }

      testWidgets('glass fills the outline and nothing else', (tester) async {
        useView(tester, _view);
        final bare = await pumpViewImage(
          tester,
          _page(const SizedBox(), fake: fake),
        );
        const rect = Rect.fromLTWH(40, 30, 200, 150);
        for (final (name, path) in [
          ('bubble', bubblePath),
          ('star', starPath),
          ('ring', ringPath),
        ]) {
          final glass = await pumpViewImage(
            tester,
            _page(_layer([_at(rect, LiquidPathShape(path))]), fake: fake),
          );
          _expectGlassIn(glass, bare, _placed(path, rect), reason: name);
        }
      });

      testWidgets('several bodies and shapes share a layer, apart, touching '
          'and turned', (tester) async {
        useView(tester, _view);
        final bare = await pumpViewImage(
          tester,
          _page(const SizedBox(), fake: fake),
        );
        const bubble = Rect.fromLTWH(10, 10, 120, 80);
        const star = Rect.fromLTWH(150, 10, 90, 90);
        const box = Rect.fromLTWH(20, 110, 100, 90);
        const over = Rect.fromLTWH(90, 130, 90, 80);
        const turned = Rect.fromLTWH(210, 130, 80, 100);
        const angle = 0.6;
        final glass = await pumpViewImage(
          tester,
          _page(
            _layer([
              _at(bubble, const LiquidPathShape(bubblePath)),
              _at(star, const LiquidPathShape(starPath)),
              _at(box, const LiquidRoundedRectangle(radius: 20)),
              _at(over, const LiquidPathShape(ringPath)),
              Positioned.fromRect(
                rect: turned,
                child: Transform.rotate(
                  angle: angle,
                  child: const LiquidGlass(
                    shape: LiquidPathShape(bubblePath),
                    child: SizedBox.expand(),
                  ),
                ),
              ),
            ]),
            fake: fake,
          ),
        );
        final middle = turned.center;
        final turn = Matrix4.identity()
          ..translateByDouble(middle.dx, middle.dy, 0, 1)
          ..rotateZ(angle)
          ..translateByDouble(-middle.dx, -middle.dy, 0, 1);
        final all =
            [
              _placed(starPath, star),
              Path()..addRRect(
                RRect.fromRectAndRadius(box, const Radius.circular(20)),
              ),
              _placed(ringPath, over),
              _placed(bubblePath, turned).transform(turn.storage),
            ].fold(
              _placed(bubblePath, bubble),
              (all, path) => Path.combine(PathOperation.union, all, path),
            );
        _expectGlassIn(glass, bare, all);
      });

      testWidgets('an oval drawn as a path is the oval', (tester) async {
        useView(tester, _view);
        for (final (name, size, matrix) in [
          ('still', const Size(120, 80), Matrix4.identity()),
          // Wide enough for its normals to lean to its center.
          ('large', const Size(280, 220), Matrix4.identity()),
          ('turned', const Size(140, 90), Matrix4.rotationZ(0.5)),
          (
            'stretched',
            const Size(140, 90),
            Matrix4.diagonal3Values(1.3, 0.8, 1),
          ),
          ('mirrored', const Size(140, 90), Matrix4.diagonal3Values(-1, 1, 1)),
        ]) {
          Future<RgbaImage> draw(LiquidShape shape) => pumpViewImage(
            tester,
            _page(
              _layer([
                Center(
                  child: Transform(
                    transform: matrix,
                    alignment: Alignment.center,
                    child: LiquidGlass(
                      shape: shape,
                      child: SizedBox.fromSize(size: size),
                    ),
                  ),
                ),
              ]),
              fake: fake,
            ),
          );
          final oval = await draw(const LiquidOval());
          final path = await draw(const LiquidPathShape(ovalPath));
          var sum = 0;
          var far = 0;
          for (var y = 0; y < oval.height; y++) {
            for (var x = 0; x < oval.width; x++) {
              final apart = _apart(oval, path, x, y);
              sum += apart;
              if (apart > 24) far++;
            }
          }
          final pixels = oval.width * oval.height;
          printOnFailure('$name: mean ${sum / pixels}, far ${far / pixels}');
          expect(sum / pixels, lessThan(1), reason: name);
          expect(far / pixels, lessThan(0.005), reason: name);
        }
      });

      testWidgets('what a path has outside its box is glass too', (
        tester,
      ) async {
        useView(tester, _view);
        Path hanging(Size size) => Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              Offset.zero & size,
              const Radius.circular(16),
            ),
          )
          ..addOval(Rect.fromLTWH(20, size.height - 10, 40, 40));
        final bare = await pumpViewImage(
          tester,
          _page(const SizedBox(), fake: fake),
        );
        const rect = Rect.fromLTWH(40, 30, 160, 90);
        final glass = await pumpViewImage(
          tester,
          _page(_layer([_at(rect, LiquidPathShape(hanging))]), fake: fake),
        );
        _expectGlassIn(glass, bare, _placed(hanging, rect));
      });

      testWidgets("the shadow is the outline's and keeps off the glass", (
        tester,
      ) async {
        useView(tester, _view);
        const rect = Rect.fromLTWH(40, 30, 200, 150);
        Future<RgbaImage> draw(LiquidGlassSettings settings) => pumpViewImage(
          tester,
          _page(
            _layer([
              _at(rect, const LiquidPathShape(ringPath)),
            ], settings: settings),
            fake: fake,
          ),
        );
        final bare = await draw(
          const LiquidGlassSettings.custom(
            colorModel: LiquidGlassColorModel.direct(),
          ),
        );
        final cast = await draw(
          const LiquidGlassSettings.custom(
            colorModel: LiquidGlassColorModel.direct(),
            shadows: [
              LiquidGlassShadow(
                color: Color(0xC0000000),
                offset: Offset(0, 10),
                blurRadius: 4,
              ),
            ],
          ),
        );
        // In the hole, under its upper edge, and below the ring.
        final hole = rect.deflate(45);
        expect(
          _apart(cast, bare, rect.center.dx.round(), hole.top.round() + 4),
          greaterThan(30),
        );
        expect(
          _apart(cast, bare, rect.center.dx.round(), rect.bottom.round() + 4),
          greaterThan(30),
        );
        // On the ring, and at the corner of its box, which casts none.
        expect(
          _apart(cast, bare, rect.left.round() + 20, rect.center.dy.round()),
          lessThan(6),
        );
        expect(
          _apart(cast, bare, rect.left.round() + 4, rect.bottom.round() + 4),
          lessThan(6),
        );
      });

      testWidgets("a morph draws each frame's outline in that frame", (
        tester,
      ) async {
        useView(tester, _view);
        final bare = await pumpViewImage(
          tester,
          _page(const SizedBox(), fake: fake),
        );
        const rect = Rect.fromLTWH(40, 30, 200, 150);
        const from = LiquidPathShape(bubblePath);
        const to = LiquidOval();
        LiquidShape shapeAt(double t) =>
            ShapeBorder.lerp(from, to, t)! as LiquidShape;
        final frame = ValueNotifier(LiquidGlassShapeFrame(shape: shapeAt(0)));
        addTearDown(frame.dispose);
        var builds = 0;
        await tester.pumpWidget(
          _page(
            _layer([
              Positioned.fromRect(
                rect: rect,
                child: LiquidGlass.live(
                  frame: frame,
                  child: Builder(
                    builder: (_) {
                      builds++;
                      return const SizedBox.expand();
                    },
                  ),
                ),
              ),
            ]),
            fake: fake,
          ),
        );
        for (final t in [0.0, 0.1, 0.35, 0.6, 0.9, 1.0]) {
          frame.value = LiquidGlassShapeFrame(shape: shapeAt(t));
          await tester.pump();
          _expectGlassIn(
            await _shown(tester),
            bare,
            shapeAt(t).getOuterPath(rect),
            reason: 'at $t',
          );
        }
        expect(builds, 1);
      });

      testWidgets('a path that encloses nothing draws nothing', (tester) async {
        useView(tester, _view);
        final bare = await pumpViewImage(
          tester,
          _page(const SizedBox(), fake: fake),
        );
        final glass = await pumpViewImage(
          tester,
          _page(
            _layer([
              _at(
                const Rect.fromLTWH(40, 30, 200, 150),
                LiquidPathShape((_) => Path()),
              ),
            ]),
            fake: fake,
          ),
        );
        expect(glass.bytes, sameBytesAs(bare.bytes));
      });

      testWidgets('the child is clipped, hit and read at the outline', (
        tester,
      ) async {
        useView(tester, _view);
        const rect = Rect.fromLTWH(40, 30, 200, 150);
        final hits = <Offset>[];
        final semantics = tester.ensureSemantics();
        for (final live in [false, true]) {
          hits.clear();
          final child = Semantics(
            label: 'star',
            button: true,
            onTap: () {},
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (down) => hits.add(down.position),
              child: const ColoredBox(
                color: Color(0xFFFF0000),
                child: SizedBox.expand(),
              ),
            ),
          );
          const shape = LiquidPathShape(starPath);
          await tester.pumpWidget(
            _page(
              _layer([
                Positioned.fromRect(
                  rect: rect,
                  child: live
                      ? LiquidGlass.live(
                          frame: ValueNotifier(
                            const LiquidGlassShapeFrame(shape: shape),
                          ),
                          child: child,
                        )
                      : LiquidGlass(shape: shape, child: child),
                ),
              ]),
              fake: fake,
            ),
          );
          await tester.pump();
          final outline = _placed(starPath, rect);
          final image = await _shown(tester);
          for (var y = 34; y < 180; y += 9) {
            for (var x = 44; x < 240; x += 9) {
              final at = Offset(x + 0.5, y + 0.5);
              final holds = outline.contains(at);
              if (outline.contains(at + const Offset(2, 2)) != holds ||
                  outline.contains(at - const Offset(2, 2)) != holds) {
                continue;
              }
              hits.clear();
              await tester.tapAt(at);
              expect(hits, holds ? [at] : isEmpty, reason: '$at, live $live');
              final (:r, :g, b: _, a: _) = image.rgbaAt(x, y);
              expect(r > 240 && g < 16, holds, reason: '$at, live $live');
            }
          }
          expect(
            tester.getSemantics(find.bySemanticsLabel('star')),
            matchesSemantics(
              label: 'star',
              isButton: true,
              hasTapAction: true,
              rect: Offset.zero & rect.size,
            ),
          );
        }
        semantics.dispose();
      });
    }, skip: skipProperGlassTests);
  }

  group('in a blend group', () {
    const left = Rect.fromLTWH(20, 50, 110, 110);
    const glow = LiquidGlassGlow(
      center: Offset(90, 55),
      sigma: 30,
      gain: 0.8,
      wash: 0.1,
    );
    const shadows = LiquidGlassSettings.custom(
      colorModel: LiquidGlassColorModel.direct(),
      shadows: [
        LiquidGlassShadow(
          color: Color(0xA0000000),
          offset: Offset(0, 8),
          blurRadius: 8,
        ),
      ],
    );

    Widget member(
      LiquidShape shape, {
      Color? tint,
      double visibility = 1,
      LiquidGlassGlow? glow,
      Matrix4? transform,
      Widget child = const SizedBox.expand(),
    }) {
      final frame = ValueNotifier(
        LiquidGlassShapeFrame(
          shape: shape,
          tint: tint,
          visibility: visibility,
          glow: glow,
        ),
      );
      addTearDown(frame.dispose);
      final glass = LiquidGlass.live(frame: frame, child: child);
      return transform == null
          ? glass
          : Transform(
              transform: transform,
              alignment: Alignment.center,
              child: glass,
            );
    }

    Future<RgbaImage> draw(
      WidgetTester tester,
      List<(Rect, Widget)> members, {
      bool fake = false,
      LiquidGlassSettings settings = _settings,
    }) async {
      await tester.pumpWidget(const SizedBox());
      return pumpViewImage(
        tester,
        _page(
          LiquidGlassLayer(
            settings: settings,
            child: LiquidGlassBlendGroup(
              blend: 40,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final (rect, member) in members)
                    Positioned.fromRect(rect: rect, child: member),
                ],
              ),
            ),
          ),
          fake: fake,
        ),
      );
    }

    // The sum of what the pixels of [a] and [b] lie apart, and how many lie
    // far apart.
    (int, int) apartness(RgbaImage a, RgbaImage b) {
      var sum = 0;
      var far = 0;
      for (var y = 0; y < a.height; y++) {
        for (var x = 0; x < a.width; x++) {
          final apart = _apart(a, b, x, y);
          sum += apart;
          if (apart > 24) far++;
        }
      }
      return (sum, far);
    }

    // What a pair of ovals draws, in every way a group's outline is used, with
    // each shape an oval, or a path of the same outline: no farther apart than
    // the two are alone, where the edge of a path cuts its shadow and its fake
    // glass a little otherwise.
    for (final fake in [false, true]) {
      testWidgets('two paths, and a path and another shape, draw as the '
          'shapes they outline, in ${fake ? 'fake' : 'full'} glass', (
        tester,
      ) async {
        useView(tester, _view);
        addTearDown(() => debugGlassGlowsInShader = true);
        const oval = LiquidOval();
        const path = LiquidPathShape(ovalPath);
        const red = ColoredBox(
          color: Color(0x80FF0000),
          child: SizedBox.expand(),
        );
        final ways =
            <
              String,
              (LiquidGlassSettings, Widget Function(LiquidShape, bool first))
            >{
              'plain': (_settings, (shape, _) => member(shape)),
              'tinted apart': (
                _settings,
                (shape, first) => member(
                  shape,
                  tint: first
                      ? const Color(0xFFFF2010)
                      : const Color(0xFF1030FF),
                ),
              ),
              'half shown': (
                _settings,
                (shape, first) => member(shape, visibility: first ? 0.5 : 1),
              ),
              'glowing': (
                _settings,
                (shape, first) => member(shape, glow: first ? glow : null),
              ),
              'casting shadows': (shadows, (shape, _) => member(shape)),
              'clipping a child': (
                _settings,
                (shape, _) => member(shape, child: red),
              ),
              'turned and stretched': (
                _settings,
                (shape, _) => member(
                  shape,
                  transform: Matrix4.rotationZ(0.5)
                    ..scaleByDouble(1, 0.7, 1, 1),
                ),
              ),
            };
        for (final MapEntry(key: name, value: (settings, make))
            in ways.entries) {
          Future<RgbaImage> show(List<(Rect, Widget)> members) =>
              draw(tester, members, fake: fake, settings: settings);
          final right = left.shift(Offset(left.width + 8, 0));
          var (aloneSum, aloneFar) = (0, 0);
          for (final (rect, first) in [(left, true), (right, false)]) {
            final (sum, far) = apartness(
              await show([(rect, make(oval, first))]),
              await show([(rect, make(path, first))]),
            );
            aloneSum += sum;
            aloneFar += far;
          }
          for (final gap in [26.0, 8.0, -12.0]) {
            final right = left.shift(Offset(left.width + gap, 0));
            Future<RgbaImage> pair(LiquidShape a, LiquidShape b) =>
                show([(left, make(a, true)), (right, make(b, false))]);
            // The first glows. Beside other glass a path's glow is painted,
            // which lights the rim a little otherwise than the shader does.
            final shaded = await pair(oval, oval);
            debugGlassGlowsInShader = false;
            final painted = await pair(oval, oval);
            debugGlassGlowsInShader = true;
            for (final (kind, a, b, ovals) in [
              ('two paths', path, path, painted),
              ('a path and an oval', path, oval, painted),
              ('an oval and a path', oval, path, shaded),
            ]) {
              final (sum, far) = apartness(ovals, await pair(a, b));
              final reason = '$kind, $name, $gap apart';
              expect(sum, lessThan(aloneSum + 8000), reason: reason);
              expect(far, lessThan(aloneFar + 80), reason: reason);
            }
          }
        }
      });
    }

    testWidgets('no frame jumps as paths come together, melt and part, or one '
        'turns into another shape meanwhile', (tester) async {
      useView(tester, _view);
      int changed(RgbaImage a, RgbaImage b) => [
        for (var y = 0; y < a.height; y++)
          for (var x = 0; x < a.width; x++)
            if (_apart(a, b, x, y) > 24) 1,
      ].length;
      const box = LiquidRoundedSuperellipse(radius: 24);
      const cut = LiquidPathShape(cutPath);
      LiquidShape turning(double t) =>
          ShapeBorder.lerp(cut, box, t)! as LiquidShape;
      Future<RgbaImage> at(double gap, LiquidShape shape) => draw(tester, [
        (left, member(shape)),
        (
          left.shift(Offset(left.width + gap, 6)),
          member(const LiquidPathShape(starPath)),
        ),
      ]);

      // The step past which a path begins or ends is no larger than the next.
      for (final gap in [12.0, -6.0]) {
        for (final (end, near, far) in [
          (0.0, 0.0005, 0.02),
          (1.0, 0.9995, 0.98),
        ]) {
          final atEnd = await at(gap, turning(end));
          final beside = await at(gap, turning(near));
          final on = await at(gap, turning(far));
          expect(
            changed(atEnd, beside),
            lessThanOrEqualTo(changed(beside, on)),
            reason: 'at $end, $gap apart',
          );
        }
      }

      // A path moves the outline as evenly as the shapes always fused do.
      Future<int> most(LiquidShape a, LiquidShape b) async {
        var most = 0;
        RgbaImage? last;
        for (var gap = 44.0; gap >= -12; gap -= 4) {
          final now = await draw(tester, [
            (left, member(a)),
            (left.shift(Offset(left.width + gap, 0)), member(b)),
          ]);
          if (last != null) most = math.max(most, changed(last, now));
          last = now;
        }
        return most;
      }

      final boxes = await most(box, box);
      expect(await most(cut, box), lessThan(boxes * 1.25));
    });

    testWidgets('a group past the 16 shapes of a draw stays whole', (
      tester,
    ) async {
      useView(tester, _view);
      Future<RgbaImage> trail(int count) => draw(tester, [
        for (var i = 0; i < count; i++)
          (
            Rect.fromLTWH(10.0 + i % 9 * 32, 40.0 + i ~/ 9 * 60, 36, 36),
            member(LiquidPathShape(i.isEven ? cutPath : ovalPath)),
          ),
      ]);
      final sixteen = await trail(16);
      final more = await trail(18);
      // What the last two do not reach is as it was.
      for (var y = 0; y < 56; y++) {
        for (var x = 0; x < sixteen.width; x++) {
          expect(_apart(sixteen, more, x, y), lessThan(8), reason: '$x, $y');
        }
      }
    });
  }, skip: skipProperGlassTests);

  testWidgets('each body wears its own tint', (tester) async {
    useView(tester, _view);
    final glass = await pumpViewImage(
      tester,
      _page(
        _layer([
          _at(
            const Rect.fromLTWH(20, 40, 100, 100),
            const LiquidPathShape(starPath),
            tint: const Color(0xFFFF2010),
          ),
          _at(
            const Rect.fromLTWH(124, 40, 100, 100),
            const LiquidPathShape(ovalPath),
            tint: const Color(0xFF1030FF),
          ),
        ]),
        fake: false,
      ),
    );
    final star = glass.rgbaAt(70, 90);
    final oval = glass.rgbaAt(174, 90);
    expect(star.r, greaterThan(star.b + 100));
    expect(oval.b, greaterThan(oval.r + 100));
  }, skip: skipProperGlassTests);

  testWidgets('fake glass lets the nodes of gone bodies go', (tester) async {
    useView(tester, _view);
    Widget scene(int count) => _page(
      _layer([
        for (var i = 0; i < count; i++)
          _at(
            Rect.fromLTWH(10.0 + i * 90, 20, 80, 80),
            i.isEven
                ? const LiquidPathShape(starPath)
                : const LiquidRoundedSuperellipse.only(topLeft: 30),
          ),
      ]),
      fake: true,
    );
    int held() => tester
        .renderObject<RenderConsolidatedFakeGlassLayer>(
          find.byElementPredicate(
            (element) =>
                element.renderObject is RenderConsolidatedFakeGlassLayer &&
                element is RenderObjectElement,
          ),
        )
        .debugShapeNodes;
    await tester.pumpWidget(scene(3));
    expect(held(), 3);
    await tester.pumpWidget(scene(1));
    expect(held(), 1);
  });
}

/// The pixels of the view as its last frame drew it.
Future<RgbaImage> _shown(WidgetTester tester) async {
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  final image = (await tester.runAsync<ui.Image>(
    () => afterTasks(
      () => layerImage(layer, Offset.zero & tester.view.physicalSize),
    ),
  ))!;
  final pixels = await rgbaImageOf(tester, image);
  image.dispose();
  return pixels;
}
