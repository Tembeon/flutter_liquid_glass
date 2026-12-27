// The islands of a container in a window that changes its size: a step of the
// window is no change of the app's, so their glass stands at its new place with
// their content in the frame of the step.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _island = SizedBox(width: 60, height: 44);

Widget _row({Object? union, bool more = false}) => Row(
  mainAxisSize: MainAxisSize.min,
  spacing: 8,
  children: [
    for (final id in ['a', 'b', if (more) 'c'])
      GlassIsland(id: id, union: union, child: _island),
  ],
);

final Map<String, Widget Function()> _scenes = {
  'at the end of the page': () => GlassContainer(
    child: Align(alignment: Alignment.bottomRight, child: _row()),
  ),
  'in a union at the end of the page': () => GlassContainer(
    child: Align(
      alignment: Alignment.bottomRight,
      child: _row(union: 'u'),
    ),
  ),
  'in a container as large as they are': () =>
      Center(child: GlassContainer(child: _row())),
  'across the page': () => const GlassContainer(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        GlassIsland(id: 'wide', child: SizedBox(height: 44, width: 2000)),
      ],
    ),
  ),
  'of which a wide window has more': () => GlassContainer(
    spacing: 12,
    child: Align(
      alignment: Alignment.bottomCenter,
      child: LayoutBuilder(
        builder: (context, constraints) =>
            _row(more: constraints.maxWidth > 600),
      ),
    ),
  ),
};

Iterable<Rect> _bodies(WidgetTester tester) => [
  for (final probe in tester.probeGlassContainers())
    for (final body in probe.bodies)
      if (body.isShown && body.opacity > 0) body.rect,
];

String _described(Rect rect) =>
    '${rect.left.toStringAsFixed(1)} ${rect.top.toStringAsFixed(1)} '
    '${rect.width.toStringAsFixed(1)} x ${rect.height.toStringAsFixed(1)}';

List<String> _glass(WidgetTester tester) => [
  for (final rect in _bodies(tester)) _described(rect),
]..sort();

Widget _app(Widget child) =>
    GlassTestApp(home: GlassPageScaffold(child: child));

void main() {
  for (final MapEntry(key: name, value: scene) in _scenes.entries) {
    for (final (from, to) in [
      (GlassTestWindows.iPhone, GlassTestWindows.iPhoneLandscape),
      (GlassTestWindows.iPhoneLandscape, GlassTestWindows.iPhone),
      (GlassTestWindows.iPadPro11, GlassTestWindows.iPadWindowSmallest),
      (GlassTestWindows.iPadWindowSmallest, GlassTestWindows.iPadPro11),
    ]) {
      testWidgets('islands $name stand at once as the window goes from an '
          '${from.name} to an ${to.name}', (tester) async {
        from.apply(tester);
        await tester.pumpWidget(_app(scene()));
        await tester.settleMotion();
        to.apply(tester);
        await tester.pumpMotionFrames(1);
        final first = _glass(tester);
        await tester.settleMotion();
        expect(first, _glass(tester));
      });
    }
  }

  testWidgets(
    'islands in a column of a split view go with it as a Duo comes to '
    'stand half open and is opened again',
    (tester) async {
      GlassTestWindows.duoInnerClassic.apply(tester);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassSplitView(
            primary: const GlassPageScaffold(child: SizedBox()),
            secondary: GlassPageScaffold(
              child: GlassContainer(
                child: Align(alignment: Alignment.bottomLeft, child: _row()),
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      for (final window in [
        GlassTestWindows.duoInnerHalfOpen,
        GlassTestWindows.duoInnerClassic,
      ]) {
        final before = _glass(tester);
        window.apply(tester);
        await tester.pumpMotionFrames(1);
        final first = _glass(tester);
        expect(first, isNot(before));
        await tester.settleMotion();
        expect(first, _glass(tester));
      }
    },
  );

  testWidgets('an island on its way as the window turns goes on from as far '
      'from its place', (tester) async {
    Widget page({required bool moved}) => _app(
      GlassContainer(
        child: Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: EdgeInsets.only(bottom: moved ? 100 : 0),
            child: const GlassIsland(id: 'a', child: _island),
          ),
        ),
      ),
    );
    Future<List<Offset>> way({required bool turned}) async {
      final before = turned
          ? GlassTestWindows.iPhone
          : GlassTestWindows.iPhoneLandscape;
      before.apply(tester);
      await tester.pumpWidget(page(moved: false));
      await tester.settleMotion();
      await tester.pumpWidget(page(moved: true));
      await tester.pumpMotionFrames(4);
      if (turned) GlassTestWindows.iPhoneLandscape.apply(tester);
      Offset at() => _bodies(tester).single.center;
      final drawn = <Offset>[];
      for (var i = 0; i < 20; i++) {
        await tester.pumpMotionFrames(1);
        drawn.add(at());
      }
      await tester.settleMotion();
      final rest = at();
      return [for (final center in drawn) center - rest];
    }

    final straight = await way(turned: false);
    final turned = await way(turned: true);
    for (final (i, offset) in turned.indexed) {
      expect(offset, offsetMoreOrLessEquals(straight[i], epsilon: 0.01));
    }
  });
}
