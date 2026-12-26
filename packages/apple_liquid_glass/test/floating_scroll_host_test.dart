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

final _whole = closeTo(1, 0.03);
final _gone = lessThan(0.03);

void main() {
  for (final renderer in _Renderer.values) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'rows dissolve at the rim of a floating panel: ${renderer.name} glass, '
        '${brightness.name}',
        (tester) async {
          final rig = _Rig(
            tester,
            renderer: renderer,
            traits: GlassTraitsOverrideData(brightness: brightness),
          );
          await rig.open();
          final [top, half, inner, innerEnd, halfEnd, bottom] = await rig.left(
            [1.5, 20.5, 41.5, -41.5, -20.5, -1.5],
            at: 300,
          );
          expect(top, _gone);
          expect(half, closeTo(0.5, 0.08));
          expect(inner, _whole);
          expect(innerEnd, _whole);
          expect(halfEnd, closeTo(0.5, 0.08));
          expect(bottom, _gone);
        },
      );
    }
  }

  testWidgets('a list at its start and its end shows whole there, and one '
      'scrolled a little dissolves over as much', (tester) async {
    final rig = _Rig(tester);
    await rig.open();
    expect(await rig.left([1.5, -1.5], at: 0), [_whole, _gone]);
    expect(await rig.left([1.5, 10.5], at: 10), [_gone, _whole]);
    expect(await rig.left([1.5, -1.5], at: rig.end), [_gone, _whole]);
    expect(await rig.left([-1.5, -10.5], at: rig.end - 10), [_gone, _whole]);
  });

  for (final effect in [
    GlassScrollEdgeEffect.hard,
    GlassScrollEdgeEffect.hidden,
  ]) {
    testWidgets(
      'a ${effect.name} edge effect leaves the rows whole at the rim',
      (
        tester,
      ) async {
        final rig = _Rig(
          tester,
          effects: GlassScrollEdgeEffects(top: effect, bottom: effect),
        );
        await rig.open();
        expect(await rig.left([1.5, -1.5], at: 300), [_whole, _whole]);
      },
    );
  }

  testWidgets('Reduce Transparency leaves the rows whole at the rim', (
    tester,
  ) async {
    final rig = _Rig(
      tester,
      traits: const GlassTraitsOverrideData(reduceTransparency: true),
    );
    await rig.open();
    expect(await rig.left([1.5, -1.5], at: 300), [_whole, _whole]);
  });

  testWidgets('a section header stays whole on its way to the rim and pinned '
      'at it', (tester) async {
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
    expect(
      await rig.left([1.5, 10.5, 25.5], at: above - 10),
      [_gone, _whole, _whole],
      reason: 'the rows above it dissolve up to the header',
    );
    expect(await rig.left([1.5, 10.5, 40.5], at: 200), everyElement(_whole));
    expect(
      await rig.left([1.5, 41.5], at: above + header + 500 + 60),
      [_gone, _whole],
      reason: 'the rows past the section dissolve again',
    );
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
      expect(bottom, _gone);
    });
  }
}
