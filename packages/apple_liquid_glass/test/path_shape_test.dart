import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import 'support/capturing_view.dart';

const _renderers = [
  FlatGlassRenderer(),
  LiquidGlassRenderer(),
  FakeGlassRenderer(),
];

Path _star(Size size) => Path()
  ..addPolygon([
    for (var corner = 0; corner < 10; corner++)
      size.center(Offset.zero) +
          Offset.fromDirection(
            corner * math.pi / 5 - math.pi / 2,
            size.shortestSide / 2 * (corner.isEven ? 1 : 0.5),
          ),
  ], true);

const _shape = LiquidPathShape(_star);
const _box = Size.square(140);
const _pad = 40.0;

Widget _page(CapturingView view, GlassRenderer renderer, Widget child) => View(
  view: view,
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassScope(
      renderer: renderer,
      child: ColoredBox(
        color: const Color(0xFF2040C0),
        child: Center(child: child),
      ),
    ),
  ),
);

int _apart(
  ({int r, int g, int b, int a}) a,
  ({int r, int g, int b, int a}) b,
) => (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs();

const _view = Size(220, 220);

/// Where a point of the star's box lies on the view.
Offset _on(double x, double y) => Offset(_pad + x, _pad + y);

// In the star, and in its box beside it.
final _inside = [_on(70, 70), _on(70, 24), _on(70, 100)];
final _beside = [_on(8, 8), _on(132, 8), _on(70, 134), _on(8, 100)];

void main() {
  for (final renderer in _renderers) {
    CapturingView viewOf(WidgetTester tester) =>
        CapturingView(tester, logicalSize: _view, pixelRatio: 1);

    Future<void> show(
      WidgetTester tester,
      CapturingView view,
      Widget child,
    ) async {
      await tester.pumpWidget(
        _page(view, renderer, child),
        wrapWithView: false,
      );
      await loadGlass(tester);
      await pacedFrame(tester);
    }

    testWidgets('a surface takes a path where it takes a shape, alone and in '
        'a group, on $renderer', (tester) async {
      final view = viewOf(tester);
      final star = GlassSurface(
        shape: _shape,
        glass: const Glass.regular(tint: Color(0xFFFF3020)),
        child: SizedBox.fromSize(size: _box),
      );
      for (final (name, surface) in [
        ('alone', star),
        ('in a group', GlassGroup(child: star)),
        (
          'in a container',
          GlassContainer(
            child: GlassIsland(
              shape: _shape,
              glass: const Glass.regular(tint: Color(0xFFFF3020)),
              child: SizedBox.fromSize(size: _box),
            ),
          ),
        ),
      ]) {
        await show(tester, view, surface);
        await tester.pumpAndSettle();
        final pixels = await view.pixels();
        for (final at in _inside) {
          expect(
            pixels.at(at).r,
            greaterThan(150),
            reason: 'glass $name at $at',
          );
        }
        // The shadow reaches here, and no glass.
        for (final at in _beside) {
          expect(pixels.at(at).r, lessThan(60), reason: 'page $name at $at');
        }
        if (renderer is LiquidGlassRenderer) {
          expect(find.byType(FlatGlassSurface), findsNothing, reason: name);
        }
        await view.empty();
      }
    });

    testWidgets('a button takes one, with its press, glow, ring and target, '
        'on $renderer', (tester) async {
      final view = viewOf(tester);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var pressed = 0;
      final button = GlassButton(
        onPressed: () => pressed++,
        focusNode: focus,
        semanticLabel: 'Star',
        style: const GlassButtonStyle(
          shape: _shape,
          padding: WidgetStatePropertyAll(EdgeInsets.zero),
          focusColor: Color(0xFF00FF00),
        ),
        child: SizedBox.fromSize(size: _box),
      );
      await show(tester, view, button);
      final rest = await view.pixels();

      // The press lifts the star: it grows past its resting tip, and lights
      // under the finger.
      final gesture = await tester.startGesture(_on(70, 70));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      final held = await view.pixels();
      if (renderer is! FlatGlassRenderer) {
        expect(_apart(held.at(_on(70, 76)), rest.at(_on(70, 76))), isPositive);
      }
      for (final at in _beside) {
        expect(
          _apart(held.at(at), rest.at(at)),
          lessThan(40),
          reason: 'no glow or glass beside the star at $at',
        );
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(pressed, 1);

      // Its target is its box, as iOS hit-tests a view.
      await tester.tapAt(_on(4, 4));
      await tester.pumpAndSettle();
      expect(pressed, 2);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Star')),
        isSemantics(label: 'Star', isButton: true, hasTapAction: true),
      );

      // The ring follows the star, outside it.
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      focus.requestFocus();
      await tester.pumpAndSettle();
      final ringed = await view.pixels();
      final star = _star(_box).shift(const Offset(_pad, _pad));
      final edge = [
        for (final contour in star.computeMetrics())
          for (var along = 0.0; along < contour.length; along++)
            contour.getTangentForOffset(along)!.position,
      ];
      var green = 0;
      for (var y = 20.0; y < 200; y++) {
        for (var x = 20.0; x < 200; x++) {
          final (:r, :g, b: _, a: _) = ringed.at(Offset(x, y));
          if (g < 200 || r > 100) continue;
          green++;
          final at = Offset(x + 0.5, y + 0.5);
          final away = edge.map((on) => (on - at).distance).reduce(math.min);
          expect(away, lessThan(5), reason: 'the ring at $at');
        }
      }
      expect(green, greaterThan(200));
    });
  }

  testWidgets('a path fuses with its neighbors in a container and in a union', (
    tester,
  ) async {
    final view = CapturingView(tester, logicalSize: _view, pixelRatio: 1);
    const tint = Glass.regular(tint: Color(0xFFFF3020));
    Path oval(Size size) => Path()..addOval(Offset.zero & size);
    final path = LiquidPathShape(oval);
    Widget island(String id, LiquidShape shape, {Object? union}) => GlassIsland(
      id: id,
      union: union,
      shape: shape,
      glass: tint,
      child: const SizedBox(width: 80, height: 80),
    );
    Future<int> between(List<Widget> islands) async {
      await tester.pumpWidget(
        _page(
          view,
          const LiquidGlassRenderer(),
          GlassContainer(
            spacing: 40,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: islands,
            ),
          ),
        ),
        wrapWithView: false,
      );
      await loadGlass(tester);
      await pacedFrame(tester);
      await tester.pumpAndSettle();
      final red = (await view.pixels()).at(const Offset(110, 110)).r;
      await view.empty();
      return red;
    }

    const alone = LiquidOval();
    final ovals = await between([island('a', alone), island('b', alone)]);
    expect(ovals, greaterThan(150), reason: 'ovals this near share a neck');
    for (final (name, islands) in [
      ('two paths', [island('a', path), island('b', path)]),
      ('a path and an oval', [island('a', path), island('b', alone)]),
      (
        'a union a path begins, beside an island',
        [
          island('a', path, union: 'both'),
          island('b', alone),
        ],
      ),
    ]) {
      expect(await between(islands), closeTo(ovals, 12), reason: name);
    }
  });

  testWidgets('a touch lifts an interactive surface by a path without '
      'measuring it again', (tester) async {
    final asked = <Size>[];
    Path counted(Size size) {
      asked.add(size);
      return _star(size);
    }

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: GlassScope(
          renderer: const LiquidGlassRenderer(),
          child: Center(
            child: GlassSurface.interactive(
              shape: LiquidPathShape(counted),
              child: SizedBox.fromSize(size: _box),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(asked, [_box]);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(GlassSurface)),
    );
    for (var frame = 0; frame < 12; frame++) {
      await gesture.moveBy(const Offset(3, 1));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final live = tester
        .widget<LiquidGlass>(find.byType(LiquidGlass))
        .frame!
        .value;
    expect(live.scaleX, isNot(1));
    expect(live.glow, isNotNull);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(asked, [_box]);
  });

  testWidgets('an island turns from a capsule into a path through every '
      'outline between', (tester) async {
    Widget app(LiquidShape shape) => Directionality(
      textDirection: TextDirection.ltr,
      child: GlassScope(
        renderer: const LiquidGlassRenderer(),
        child: Center(
          child: GlassContainer(
            child: GlassIsland(
              id: 'one',
              shape: shape,
              child: SizedBox.fromSize(size: _box),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app(LiquidShape.capsule));
    await tester.pumpAndSettle();
    LiquidShape drawn() => tester
        .widget<LiquidGlass>(find.byType(LiquidGlass).first)
        .frame!
        .value
        .shape;
    await tester.pumpWidget(app(_shape));
    await tester.pumpAndSettle();
    expect(drawn(), _shape);
  });

  testWidgets('a menu grows out of a button in the shape of a path and back', (
    tester,
  ) async {
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassMenuAnchor(
            menuChildren: const [GlassMenuItem(title: 'Rename')],
            builder: (context, controller, _) => GlassButton(
              onPressed: controller.open,
              style: const GlassButtonStyle(shape: _shape),
              child: const Text('Star'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Star'));
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsOneWidget);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a clip takes a path', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: GlassClip(
            shape: _shape,
            child: SizedBox.fromSize(size: _box),
          ),
        ),
      ),
    );
    final clip = tester.layers.whereType<ClipPathLayer>();
    expect(clip, isEmpty, reason: 'nothing to composite');
    expect(
      tester.renderObject<RenderClipPath>(find.byType(ClipPath)),
      isNotNull,
    );
  });
}
