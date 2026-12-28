import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/surfaces.dart' show GlassScrollEdgeBand;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

// Run with `flutter test --enable-impeller --enable-flutter-gpu`: a header
// pinned under a bar reads whole over the bar's edge effect, which takes the
// rows under it, read from the pixels.

const _root = ValueKey('root');
const _title = Color(0xFF3050C0);
const _header = 28.0;
const _line = 116.0;
const _stripe = 6.0;

enum _Renderer(final GlassRenderer renderer) {
  flat(FlatGlassRenderer()),
  fake(FakeGlassRenderer()),
  liquid(LiquidGlassRenderer()),
}

/// A header of a mark over nothing, which counts how often it is drawn.
class _Mark(final List<Offset> _drawn) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    _drawn.add(Offset(size.width, size.height));
    canvas.drawRect(
      Rect.fromLTWH(100, 0, 100, size.height),
      Paint()..color = _title,
    );
  }

  @override
  bool shouldRepaint(_Mark oldDelegate) => false;
}

void main() {
  final drawn = <Offset>[];
  setUp(drawn.clear);

  Widget page(
    ScrollController scroll, {
    required _Renderer renderer,
    GlassScrollEdgeEffect effect = GlassScrollEdgeEffect.automatic,
    GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
  }) => RepaintBoundary(
    key: _root,
    child: GlassTestApp(
      renderer: renderer.renderer,
      traits: traits,
      home: GlassPageScaffold(
        navigationBar: const GlassNavigationBar(title: Text('Page')),
        child: GlassContentScroll(
          edgeEffects: GlassScrollEdgeEffects(top: effect),
          child: Builder(
            builder: (context) => CustomScrollView(
              controller: scroll,
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.only(
                    top: MediaQuery.paddingOf(context).top,
                  ),
                ),
                for (var section = 0; section < 3; section++)
                  GlassPinnedSection(
                    header: SizedBox(
                      height: _header,
                      width: double.infinity,
                      child: CustomPaint(painter: _Mark(drawn)),
                    ),
                    slivers: [
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: 1200,
                          child: CustomPaint(painter: _Stripes()),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Future<ScrollController> show(
    WidgetTester tester,
    Widget Function(ScrollController scroll) page,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(402, 874)
      ..padding = const FakeViewPadding(top: 62, bottom: 34);
    addTearDown(tester.view.reset);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(page(scroll));
    await loadGlass(tester);
    await tester.settleMotion();
    return scroll;
  }

  // The colors down the header at [x], and how much they differ.
  Future<List<int>> down(
    WidgetTester tester,
    int x, {
    double from = _line,
  }) async {
    final pixels = await boundaryPixels(tester, find.byKey(_root));
    return [
      for (var y = from.round() + 1; y < from + _header - 2; y++)
        pixels.rgbaAt(x, y).r << 16 |
            pixels.rgbaAt(x, y).g << 8 |
            pixels.rgbaAt(x, y).b,
    ];
  }

  int spread(List<int> colors) {
    final greens = colors.map((color) => color >> 8 & 0xFF);
    return greens.reduce(math.max) - greens.reduce(math.min);
  }

  for (final renderer in _Renderer.values) {
    for (final effect in [
      GlassScrollEdgeEffect.automatic,
      GlassScrollEdgeEffect.hard,
      GlassScrollEdgeEffect.soft,
    ]) {
      for (final brightness in Brightness.values) {
        testWidgets('a pinned header is drawn whole over the ${effect.name} '
            'edge of a bar, over the rows it takes, on ${renderer.name} glass, '
            '${brightness.name}', (tester) async {
          final scroll = await show(
            tester,
            (scroll) => page(
              scroll,
              renderer: renderer,
              effect: effect,
              traits: GlassTraitsOverrideData(brightness: brightness),
            ),
          );
          scroll.jumpTo(300);
          await tester.settleMotion();
          expect(
            await down(tester, 150),
            everyElement(_title.toARGB32() & 0xFFFFFF),
          );
          // The soft edge has all but dissolved where the header ends.
          final most = effect == GlassScrollEdgeEffect.soft ? 240 : 150;
          expect(spread(await down(tester, 50)), lessThan(most));
          expect(spread(await down(tester, 50, from: 400)), 255);
        });
      }
    }
  }

  testWidgets('a header is drawn once a frame on its way to the bar, pinned '
      'there and pushed out', (tester) async {
    final scroll = await show(
      tester,
      (scroll) => page(
        scroll,
        renderer: _Renderer.flat,
        effect: GlassScrollEdgeEffect.soft,
      ),
    );
    // The second section's header comes to the bar at 1228.
    for (final (offset, headers) in [
      (1100.0, 2),
      (1180.0, 2),
      (1195.0, 2),
      (1210.0, 2),
      (1227.0, 2),
      (1240.0, 1),
      (1300.0, 1),
      (1100.0, 2),
    ]) {
      drawn.clear();
      scroll.jumpTo(offset);
      await tester.pump();
      expect(drawn, hasLength(headers), reason: 'at $offset');
      await tester.settleMotion();
    }
  });

  testWidgets('a pinned header stays as the edge of the bar comes and goes', (
    tester,
  ) async {
    late ScrollController controller;
    Widget edged(GlassScrollEdgeEffect effect) =>
        page(controller, renderer: _Renderer.flat, effect: effect);
    final scroll = await show(tester, (scroll) {
      controller = scroll;
      return edged(GlassScrollEdgeEffect.automatic);
    });
    scroll.jumpTo(300);
    await tester.settleMotion();
    final title = everyElement(_title.toARGB32() & 0xFFFFFF);
    for (final effect in [
      GlassScrollEdgeEffect.hidden,
      GlassScrollEdgeEffect.soft,
      GlassScrollEdgeEffect.hidden,
      GlassScrollEdgeEffect.hard,
    ]) {
      await tester.pumpWidget(edged(effect));
      expect(await down(tester, 150), title, reason: effect.name);
      await tester.settleMotion();
      expect(await down(tester, 150), title, reason: effect.name);
    }
  });

  const other = Color(0xFFC03050);
  Widget headed(ScrollController scroll, Color color, double left) => Builder(
    builder: (context) => CustomScrollView(
      controller: scroll,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        ),
        GlassPinnedSection(
          header: Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.only(left: left),
              child: SizedBox(
                width: 60,
                height: _header,
                child: ColoredBox(color: color),
              ),
            ),
          ),
          slivers: const [SliverToBoxAdapter(child: SizedBox(height: 3000))],
        ),
      ],
    ),
  );

  Widget bare(Widget child, {_Renderer renderer = _Renderer.flat}) =>
      RepaintBoundary(
        key: _root,
        child: GlassTestApp(
          renderer: renderer.renderer,
          home: GlassPageScaffold(
            navigationBar: const GlassNavigationBar(title: Text('Page')),
            child: child,
          ),
        ),
      );

  Future<int> at(WidgetTester tester, int x) async {
    final pixels = await boundaryPixels(tester, find.byKey(_root));
    final color = pixels.rgbaAt(x, 130);
    return color.r << 16 | color.g << 8 | color.b;
  }

  // Two lists in one page, each with a header pinned under its bar.
  const hides = Color(0xFFFFFFFF);
  for (final (how, second, over) in <(String, Color, Widget Function(Widget))>[
    ('out of sight in a stack', hides, (list) => Offstage(child: list)),
    (
      'hidden',
      hides,
      (list) => Visibility(visible: false, maintainState: true, child: list),
    ),
    ('faded out', hides, (list) => Opacity(opacity: 0, child: list)),
    (
      'clipped',
      hides,
      (list) => ClipRect(clipper: const _Strip(), child: list),
    ),
    (
      'under a panel',
      const Color(0xFF00FF00),
      (list) => Stack(
        fit: StackFit.expand,
        children: [
          list,
          const Positioned(
            left: 200,
            width: 100,
            top: 100,
            height: 60,
            child: ColoredBox(color: Color(0xFF00FF00)),
          ),
        ],
      ),
    ),
    ('that shows', other, (list) => list),
  ]) {
    testWidgets('the header of a list $how shows as much as that list', (
      tester,
    ) async {
      final hidden = ScrollController();
      addTearDown(hidden.dispose);
      final scroll = await show(
        tester,
        (scroll) => bare(
          Stack(
            fit: StackFit.expand,
            children: [
              headed(scroll, _title, 20),
              over(headed(hidden, other, 220)),
            ],
          ),
        ),
      );
      scroll.jumpTo(300);
      hidden.jumpTo(300);
      await tester.settleMotion();
      expect(await at(tester, 230), second.toARGB32() & 0xFFFFFF);
    });
  }

  testWidgets('the header a hidden list pins leaves the edge of the bar as '
      'short as the list that shows has it', (tester) async {
    final hidden = ScrollController();
    addTearDown(hidden.dispose);
    await show(
      tester,
      (scroll) => bare(
        IndexedStack(
          sizing: StackFit.expand,
          children: [
            headed(scroll, _title, 20),
            headed(hidden, other, 220),
          ],
        ),
      ),
    );
    hidden.jumpTo(300);
    await tester.settleMotion();
    final band = tester.widget<GlassScrollEdgeBand>(
      find.byWidgetPredicate(
        (widget) =>
            widget is GlassScrollEdgeBand &&
            widget.details.edge == AxisDirection.up,
      ),
    );
    expect(band.details.reach!.value, 0);
  });

  testWidgets('a section that fades takes its pinned header along', (
    tester,
  ) async {
    final shown = ValueNotifier<double>(1);
    addTearDown(shown.dispose);
    final scroll = await show(
      tester,
      (scroll) => bare(
        Builder(
          builder: (context) => CustomScrollView(
            controller: scroll,
            slivers: [
              SliverPadding(
                padding: EdgeInsets.only(
                  top: MediaQuery.paddingOf(context).top,
                ),
              ),
              ValueListenableBuilder(
                valueListenable: shown,
                builder: (context, shown, child) =>
                    SliverOpacity(opacity: shown, sliver: child),
                child: const GlassPinnedSection(
                  header: SizedBox(
                    height: _header,
                    width: double.infinity,
                    child: ColoredBox(color: _title),
                  ),
                  slivers: [
                    SliverToBoxAdapter(child: SizedBox(height: 3000)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    scroll.jumpTo(300);
    await tester.settleMotion();
    expect(await at(tester, 50), _title.toARGB32() & 0xFFFFFF);
    shown.value = 0.5;
    await tester.pump();
    final half = await at(tester, 50);
    expect(half >> 16, closeTo((0x30 + 0xFF) / 2, 2));
    shown.value = 0;
    await tester.pump();
    expect(await at(tester, 50), 0xFFFFFF);
    shown.value = 1;
    await tester.pump();
    expect(await at(tester, 50), _title.toARGB32() & 0xFFFFFF);
  });

  for (final renderer in _Renderer.values) {
    testWidgets('a pinned header is drawn whole under the bar of a sheet of '
        '${renderer.name} glass', (tester) async {
      await show(
        tester,
        (_) => bare(const SizedBox.expand(), renderer: renderer),
      );
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      unawaited(
        showGlassSheet<void>(
          context: tester.element(find.byType(GlassPageScaffold)),
          detents: const [GlassSheetDetent.medium],
          builder: (_) => GlassPageScaffold(
            navigationBar: const GlassNavigationBar(title: Text('Sheet')),
            child: headed(scroll, _title, 20),
          ),
        ),
      );
      await tester.settleMotion();
      scroll.jumpTo(300);
      await tester.settleMotion();
      final header = tester.getRect(
        find.byWidgetPredicate(
          (widget) => widget is ColoredBox && widget.color == _title,
        ),
      );
      final pixels = await boundaryPixels(tester, find.byKey(_root));
      for (var y = header.top.round() + 2; y < header.bottom - 2; y++) {
        final color = pixels.rgbaAt(header.center.dx.round(), y);
        expect(
          color.r << 16 | color.g << 8 | color.b,
          _title.toARGB32() & 0xFFFFFF,
          reason: 'at $y',
        );
      }
    });
  }
}

class const _Strip() extends CustomClipper<Rect> {
  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, 100, size.height);

  @override
  bool shouldReclip(_Strip oldClipper) => false;
}

class _Stripes() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    for (var y = 0.0; y < size.height; y += _stripe) {
      canvas.drawRect(
        Rect.fromLTWH(0, y, size.width, _stripe),
        Paint()
          ..color = (y / _stripe).round().isEven
              ? const Color(0xFFFFFFFF)
              : const Color(0xFF000000),
      );
    }
  }

  @override
  bool shouldRepaint(_Stripes oldDelegate) => false;
}
