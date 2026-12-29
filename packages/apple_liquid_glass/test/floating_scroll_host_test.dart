import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

// Run with `flutter test --enable-impeller --enable-flutter-gpu`: what is left
// of a list's rows along the rim of the floating glass it scrolls in, read
// from the pixels.

const _root = ValueKey('root');
const _panel = Rect.fromLTWH(40, 200, 300, 300);
const _filled = Color(0xFFFF0000);
const _nothing = Color(0x00FF0000);
const _length = 2000.0;

enum _Renderer(final GlassRenderer renderer) {
  flat(FlatGlassRenderer()),
  fake(FakeGlassRenderer()),
  liquid(LiquidGlassRenderer()),
}

List<Widget> _rows(Color color) => [
  SliverToBoxAdapter(
    child: SizedBox(
      height: _length,
      child: ColoredBox(color: color),
    ),
  ),
];

/// How much of the rows of a list in a panel over a page is left at a point,
/// 0 to 1, with the list scrolled as a test last did.
class _Rig(
  final WidgetTester _tester, {
  final _Renderer _renderer = _Renderer.flat,
  final GlassTraitsOverrideData _traits = const GlassTraitsOverrideData(),
  final GlassScrollEdgeEffects _effects = const GlassScrollEdgeEffects(),
  final List<Widget> Function(Color color) _slivers = _rows,
  final Widget Function(Widget list)? _bar,
}) {
  final _list = ScrollController();

  Future<void> open() async {
    _tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 700);
    addTearDown(_tester.view.reset);
    addTearDown(_list.dispose);
    await _show(_filled);
    await loadGlass(_tester);
  }

  Future<void> _show(Color color) => _tester.pumpWidget(
    RepaintBoundary(
      key: _root,
      child: GlassTestApp(
        renderer: _renderer.renderer,
        traits: _traits,
        home: GlassPageScaffold(
          navigationBar: const GlassNavigationBar(title: Text('Page')),
          child: Stack(
            children: [
              ListView(children: const [SizedBox(height: 3000)]),
              Positioned.fromRect(
                rect: _panel,
                child: GlassSurface(
                  shape: const LiquidRoundedSuperellipse(radius: 24),
                  child: Builder(
                    builder: (context) => MediaQuery.removePadding(
                      context: context,
                      removeTop: true,
                      removeBottom: true,
                      child: _held(
                        GlassContentScroll(
                          edgeEffects: _effects,
                          showsIndicators: false,
                          child: CustomScrollView(
                            controller: _list,
                            slivers: _slivers(color),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _held(Widget list) => _bar?.call(list) ?? list;

  double get end => _list.position.maxScrollExtent;

  /// What is left of the rows at each of [depths] from the panel's top, below
  /// 0 from its bottom: past the first point, which the panel's outline is
  /// drawn over.
  Future<List<double>> left(List<double> depths, {required double at}) async {
    await _tester.pump(const Duration(seconds: 1));
    _list.jumpTo(at);
    await _tester.settleMotion();
    final rows = await boundaryPixels(_tester, find.byKey(_root));
    await _show(_nothing);
    await _tester.settleMotion();
    final glass = await boundaryPixels(_tester, find.byKey(_root));
    await _show(_filled);
    double shift(double depth) {
      final point = Offset(
        _panel.center.dx,
        depth < 0 ? _panel.bottom + depth : _panel.top + depth,
      );
      final (a, b) = (rows.at(point), glass.at(point));
      return ((a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs())
          .toDouble();
    }

    final whole = shift(_panel.height / 2);
    expect(whole, greaterThan(200), reason: 'the rows show in the panel');
    return [for (final depth in depths) shift(depth) / whole];
  }
}

final _whole = greaterThan(0.97);

void main() {
  // Measured on the iOS 27.3 simulator: a table in a panel of glass, cut at
  // the rim with no fade or blur at any offset, in every style of its edges.
  for (final renderer in _Renderer.values) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'the rim of a floating panel cuts the rows as they are: '
        '${renderer.name} glass, ${brightness.name}',
        (tester) async {
          final rig = _Rig(
            tester,
            renderer: renderer,
            traits: GlassTraitsOverrideData(brightness: brightness),
          );
          await rig.open();
          for (final at in [0.0, 10.0, 40.0, 300.0, rig.end]) {
            expect(
              await rig.left([1.5, 20.5, 41.5, -41.5, -20.5, -1.5], at: at),
              everyElement(_whole),
              reason: 'scrolled by $at',
            );
          }
        },
      );
    }
  }

  for (final effect in GlassScrollEdgeEffect.values) {
    for (final reduceTransparency in [false, true]) {
      testWidgets(
        'so it does with a ${effect.name} edge effect'
        '${reduceTransparency ? ', Reduce Transparency' : ''}',
        (tester) async {
          final rig = _Rig(
            tester,
            traits: GlassTraitsOverrideData(
              reduceTransparency: reduceTransparency,
            ),
            effects: GlassScrollEdgeEffects(top: effect, bottom: effect),
          );
          await rig.open();
          expect(
            await rig.left([1.5, 20.5, -20.5, -1.5], at: 300),
            everyElement(_whole),
          );
        },
      );
    }
  }

  testWidgets(
    'a section header and the rows around it stay whole on its way to '
    'the rim and pinned at it',
    (tester) async {
      const above = 100.0;
      const header = 30.0;
      Widget box(double height, Color color) => SizedBox(
        height: height,
        child: ColoredBox(color: color),
      );
      final rig = _Rig(
        tester,
        slivers: (color) => [
          SliverToBoxAdapter(child: box(above, color)),
          GlassPinnedSection(
            header: box(header, color),
            slivers: [SliverToBoxAdapter(child: box(500, color))],
          ),
          SliverToBoxAdapter(child: box(_length, color)),
        ],
      );
      await rig.open();
      for (final at in [above - 10, 200.0, above + header + 500 + 60]) {
        expect(
          await rig.left([1.5, 10.5, 25.5, 41.5], at: at),
          everyElement(_whole),
          reason: 'scrolled by $at',
        );
      }
    },
  );

  // Measured on the iOS 27.3 simulator, a plain table in a panel of glass: once
  // a header stands at the rim there is a band behind it, as tall as the header
  // with a sharp lower edge, or 40 points taller and with none where the edge
  // is soft, and before that there is none.
  const header = 28.0;
  List<Widget> headed(Color color) => [
    const SliverToBoxAdapter(child: SizedBox(height: 15)),
    GlassPinnedSection(
      header: const SizedBox(height: header),
      slivers: _rows(color),
    ),
  ];
  for (final renderer in _Renderer.values) {
    for (final brightness in Brightness.values) {
      for (final effect in GlassScrollEdgeEffect.values) {
        testWidgets('behind a header at the rim the rows fade as the '
            '${effect.name} edge does, ${renderer.name} glass, '
            '${brightness.name}', (tester) async {
          final rig = _Rig(
            tester,
            renderer: renderer,
            traits: GlassTraitsOverrideData(brightness: brightness),
            effects: GlassScrollEdgeEffects(top: effect),
            slivers: headed,
          );
          await rig.open();
          // The rows start 43 points down; the header is at the rim from 15 on.
          expect(
            await rig.left([33.5, 40.5, 60.5], at: 10),
            everyElement(_whole),
            reason: 'before the header is at the rim',
          );
          final [top, end, under, far, past] = await rig.left([
            6.5,
            header - 2.5,
            header + 2.5,
            header + 30.5,
            header + 41.5,
          ], at: 300);
          final fades = lessThan(0.75);
          switch (effect) {
            case GlassScrollEdgeEffect.automatic || GlassScrollEdgeEffect.hard:
              expect([top, end], everyElement(fades));
              expect([under, far, past], everyElement(_whole));
            case GlassScrollEdgeEffect.soft:
              expect(top, fades);
              expect(end, inExclusiveRange(top, 0.9));
              expect(under, inExclusiveRange(end, 0.95));
              expect(far, greaterThan(under));
              expect(past, _whole);
            case GlassScrollEdgeEffect.hidden:
              expect([top, end, under, far, past], everyElement(_whole));
          }
          expect(
            await rig.left([33.5, 40.5, 60.5], at: 10),
            everyElement(_whole),
            reason: 'the header is back in its place',
          );
        });
      }
    }
  }

  testWidgets('under Reduce Transparency nothing of the rows is left behind a '
      'header at the rim', (tester) async {
    final rig = _Rig(
      tester,
      traits: const GlassTraitsOverrideData(reduceTransparency: true),
      slivers: headed,
    );
    await rig.open();
    final [top, end, under] = await rig.left([
      6.5,
      header - 2.5,
      header + 2.5,
    ], at: 300);
    expect([top, end], everyElement(lessThan(0.03)));
    expect(under, _whole);
  });

  for (final brightness in Brightness.values) {
    testWidgets('under a bar in the panel the rows fade toward the glass, '
        '${brightness.name}', (tester) async {
      const bar = 40.0;
      final rig = _Rig(
        tester,
        traits: GlassTraitsOverrideData(brightness: brightness),
        bar: (list) => GlassSafeAreaBar(
          edge: AxisDirection.up,
          bar: const SizedBox(height: bar),
          child: list,
        ),
      );
      await rig.open();
      final [rim, past, bottom] = await rig.left([
        1.5,
        bar + 41.5,
        -1.5,
      ], at: 300);
      expect(
        rim,
        closeTo(brightness == Brightness.light ? 0.5 : 0.4, 0.05),
        reason: "the soft band's fade",
      );
      expect(past, _whole);
      expect(bottom, _whole);
    });
  }
}
