import 'dart:ui';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _window = Size(1194, 834);

/// A page as a map is: a picture that fills its box, and what keeps clear of
/// the safe area over it.
class const _FullPage(final String name) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    _builds[name] = (_builds[name] ?? 0) + 1;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          key: ValueKey('$name picture'),
          color: const Color(0xFF30B0C7),
        ),
        SafeArea(child: SizedBox.expand(key: ValueKey('$name clear'))),
        _SafeReader(name),
      ],
    );
  }
}

class const _SafeReader(final String name) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    MediaQuery.paddingOf(context);
    _reads[name] = (_reads[name] ?? 0) + 1;
    return const SizedBox.shrink();
  }
}

final _builds = <String, int>{};
final _reads = <String, int>{};

typedef _Seen = ({double edge, Rect picture, Rect clear});

/// A tab scaffold whose sidebar stands beside [_FullPage]s, seen from its
/// leading side in both directions.
final class _App(
  final WidgetTester tester, {
  final TextDirection direction = TextDirection.ltr,
  final bool list = false,
  final bool reduceMotion = false,
}) {
  final controller = GlassTabController();

  Finder get _divider => find.byWidgetPredicate(
    (widget) =>
        widget is InputRegion &&
        widget.mouseCursor == SystemMouseCursors.resizeColumn,
  );

  // The sidebar's divider is the last: it lies over the tab's own.
  Offset get divider => tester.getCenter(_divider.last);

  Future<void> pump() async {
    addTearDown(controller.dispose);
    tester.view
      ..physicalSize = _window
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GlassTestApp(
        home: Directionality(
          textDirection: direction,
          child: GlassTraitsOverride(
            data: GlassTraitsOverrideData(reduceMotion: reduceMotion),
            child: GlassTabScaffold(
              controller: controller,
              tabs: [
                for (final name in ['One', 'Two'])
                  GlassTab(
                    id: name,
                    icon: const SizedBox.square(dimension: 24),
                    label: Text(name),
                    builder: (_) => _FullPage(name),
                    detailPlaceholderBuilder: list
                        ? (_) => const _FullPage('Detail')
                        : null,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
  }

  Rect _fromLeading(Rect rect) => direction == TextDirection.ltr
      ? rect
      : Rect.fromLTRB(
          _window.width - rect.right,
          rect.top,
          _window.width - rect.left,
          rect.bottom,
        );

  Rect _of(String key) =>
      _fromLeading(tester.getRect(find.byKey(ValueKey(key))));

  _Seen see([String page = 'One']) => (
    edge: _fromLeading(Rect.fromCircle(center: divider, radius: 0)).left,
    picture: _of('$page picture'),
    clear: _of('$page clear'),
  );

  /// Checks what stands where in this frame and in [frames] more: the page
  /// where it stood, what keeps clear of the side at its edge.
  Future<List<double>> follow(String during, {int frames = 0}) async {
    final edges = <double>[];
    for (var i = 0; i <= frames; i++) {
      if (i > 0) await tester.pump(glassPumpStep);
      final seen = see();
      expect(seen.picture.left, 0, reason: '$during, frame $i');
      expect(
        seen.clear.left,
        moreOrLessEquals(seen.edge),
        reason: '$during, frame $i',
      );
      if (!list) {
        expect(seen.picture, Offset.zero & _window, reason: during);
        expect(seen.clear.right, _window.width, reason: during);
      }
      edges.add(seen.edge);
    }
    return edges;
  }

  Future<TestGesture> grab() async {
    final hand = await tester.startGesture(
      divider,
      kind: PointerDeviceKind.mouse,
    );
    addTearDown(hand.removePointer);
    return hand;
  }

  Future<void> move(TestGesture hand, double by) async {
    await hand.moveBy(Offset(direction == TextDirection.ltr ? by : -by, 0));
    await tester.pump();
  }
}

void main() {
  setUp(() {
    _builds.clear();
    _reads.clear();
  });

  for (final direction in TextDirection.values) {
    for (final list in [false, true]) {
      final name =
          '${list ? 'a list beside its pages' : 'a page'}, '
          '${direction.name}';

      testWidgets('what fills the window stands still under the sidebar as a '
          'hand moves its edge and lets go: $name', (tester) async {
        final app = _App(tester, direction: direction, list: list);
        await app.pump();
        final hand = await app.grab();
        for (final by in [21.0, 20.0, 20.0, -90.0, -20.0]) {
          await app.move(hand, by);
          await app.follow('under the hand');
        }
        final left = app.see().edge;
        expect(left, lessThan(240));
        await hand.up();
        expect(await app.follow('let go', frames: 5), everyElement(left));
      });

      testWidgets('what fills the window stands still as the sidebar folds '
          'into its rail and back: $name', (tester) async {
        final app = _App(tester, direction: direction, list: list);
        await app.pump();
        app.controller.showsSidebarAsRail = true;
        await tester.pump();
        final folds = await app.follow('folding', frames: 60);
        expect(folds.first, 280);
        expect(folds[8], inExclusiveRange(72, 280), reason: 'on a spring');
        expect(folds.last, moreOrLessEquals(72, epsilon: 0.1));
        await tester.settleMotion();
        app.controller.showsSidebarAsRail = false;
        await tester.pump();
        final opens = await app.follow('opening', frames: 60);
        expect(opens.first, 72);
        expect(opens.last, moreOrLessEquals(280, epsilon: 0.1));
      });
    }
  }

  testWidgets('what fills the window stands still under Reduce Motion too', (
    tester,
  ) async {
    final app = _App(tester, reduceMotion: true);
    await app.pump();
    app.controller.showsSidebarAsRail = true;
    await tester.pump();
    await app.follow('folding', frames: 60);
    await tester.settleMotion();
    expect(app.see().edge, 72);
  });

  testWidgets('a width the app gives moves the content in the frame it moves '
      'the edge', (tester) async {
    final app = _App(tester);
    await app.pump();
    app.controller.sidebarWidth = 340;
    await tester.pump();
    final edges = await app.follow('a new width', frames: 5);
    expect(edges, everyElement(340));
  });

  testWidgets('a page keeps clear of the sidebar in the frame a hinge takes '
      'room of it or gives it back', (tester) async {
    final app = _App(tester);
    app.controller.sidebarWidth = 400;
    await app.pump();
    expect(app.see().edge, 400);
    tester.view.displayFeatures = const [
      DisplayFeature(
        bounds: Rect.fromLTWH(300, 0, 20, 834),
        type: DisplayFeatureType.hinge,
        state: DisplayFeatureState.postureFlat,
      ),
    ];
    await tester.pump();
    expect(await app.follow('a hinge', frames: 5), everyElement(300));
    tester.view.displayFeatures = const [];
    await tester.pump();
    expect(await app.follow('no hinge', frames: 5), everyElement(400));
  });

  testWidgets('a hand on the edge builds what reads the safe area of the page '
      'on the screen, and no page', (tester) async {
    final app = _App(tester);
    await app.pump();
    final navigator = Navigator.of(
      tester.element(find.byKey(const ValueKey('One clear'))),
    );
    navigator
        .push(
          GlassPageRoute<void>(builder: (_) => const _FullPage('Next')),
        )
        .ignore();
    await tester.settleMotion();
    final builds = {..._builds};
    final reads = {..._reads};
    final hand = await app.grab();
    for (var i = 0; i < 5; i++) {
      await app.move(hand, 10);
    }
    expect(_builds, builds);
    expect(_reads['One'], reads['One'], reason: 'covered');
    expect(_reads['Next'], reads['Next']! + 5);
    await hand.up();
    await tester.settleMotion();
    navigator.pop();
    await tester.pump();
    await tester.pump(glassPumpStep);
    final seen = app.see();
    expect(
      seen.clear.left - seen.picture.left,
      seen.edge,
      reason: 'seen again',
    );
  });
}
