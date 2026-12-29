import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _window = Size(1194, 834);

/// The farthest the content goes in a frame: its spring at its fastest takes
/// 32 of the sidebar's 280 points.
const _step = 34.0;

class const _Page(final String name) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      leading: [
        GlassBarItem(
          onPressed: () {},
          semanticLabel: 'Item',
          icon: SizedBox.square(key: ValueKey('$name item'), dimension: 24),
        ),
      ],
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          key: ValueKey('$name picture'),
          color: const Color(0xFF30B0C7),
        ),
        SafeArea(child: SizedBox.expand(key: ValueKey('$name clear'))),
      ],
    ),
  );
}

/// The layout with the sidebar beside the content, or over it.
GlassTabLayoutPolicy _layout({required bool beside}) =>
    GlassTabLayoutPolicy.custom((_, _) => .sidebar(beside: beside));

typedef _Seen = ({double picture, double clear, double item});

final class _App(
  final WidgetTester tester, {
  final TextDirection direction = TextDirection.ltr,
  final bool list = false,
  final bool beside = true,
  final bool reduceMotion = false,
}) {
  final controller = GlassTabController();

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
              layout: _layout(beside: beside),
              tabs: [
                for (final name in ['One', 'Two'])
                  GlassTab(
                    id: name,
                    icon: const SizedBox.square(dimension: 24),
                    label: Text(name),
                    builder: (_) => _Page(name),
                    detailPlaceholderBuilder: list
                        ? (_) => const Text('Detail')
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

  double _left(String key) {
    final rect = tester.getRect(find.byKey(ValueKey(key)));
    return direction == TextDirection.ltr
        ? rect.left
        : _window.width - rect.right;
  }

  _Seen see() => (
    picture: _left('One picture'),
    clear: _left('One clear'),
    item: _left('One item'),
  );

  /// Lets the content come to rest after [change]: the page stands still, and
  /// what keeps clear of the side goes one way with no jump.
  Future<List<_Seen>> follow(VoidCallback change) async {
    final seen = [see()];
    change();
    await tester.pump();
    seen.add(see());
    for (var i = 0; i < 90; i++) {
      await tester.pump(glassPumpStep);
      seen.add(see());
    }
    await tester.settleMotion();
    seen.add(see());
    for (final (name, at) in [
      ('clear', (_Seen seen) => seen.clear),
      ('item', (_Seen seen) => seen.item),
    ]) {
      final way = at(seen.last) - at(seen.first);
      for (var i = 1; i < seen.length; i++) {
        final by = at(seen[i]) - at(seen[i - 1]);
        expect(by.abs(), lessThan(_step), reason: '$name, frame ${i - 1}');
        expect(by * way.sign, greaterThan(-0.1), reason: '$name, frame $i');
      }
    }
    expect(seen.map((seen) => seen.picture), everyElement(0));
    return seen;
  }
}

double _spring(double seconds) {
  if (seconds <= 0) return 0;
  final angle = 2 * math.pi / 0.338 * seconds;
  return 1 - (1 + angle) * math.exp(-angle);
}

void main() {
  for (final direction in TextDirection.values) {
    for (final list in [false, true]) {
      testWidgets(
        'the content moves out of the way of a sidebar that shows beside it '
        'and back as it hides, on the spring of iOS: '
        '${list ? 'a list beside its pages' : 'a page'}, ${direction.name}',
        (tester) async {
          final app = _App(tester, direction: direction, list: list);
          await app.pump();
          final hides = await app.follow(
            () => app.controller.showsSidebar = false,
          );
          final shows = await app.follow(
            () => app.controller.showsSidebar = true,
          );
          final step =
              glassPumpStep.inMicroseconds / Duration.microsecondsPerSecond;
          for (var i = 0; i < 60; i++) {
            expect(
              hides[i + 1].clear,
              moreOrLessEquals(
                280 * (1 - _spring(i * step - 0.13)),
                epsilon: 1.5,
              ),
              reason: 'hides, frame $i',
            );
            expect(
              shows[i + 1].clear,
              moreOrLessEquals(280 * _spring(i * step), epsilon: 1.5),
              reason: 'shows, frame $i',
            );
          }
          expect(shows.last, hides.first);
        },
      );
    }
  }

  testWidgets('the content goes back from where it is when the sidebar hides '
      'on its way in', (tester) async {
    final app = _App(tester);
    await app.pump();
    app.controller.showsSidebar = false;
    await tester.settleMotion();
    app.controller.showsSidebar = true;
    await tester.pump();
    await tester.pumpMotionFrames(6);
    var last = app.see().clear;
    expect(last, inExclusiveRange(0, 280));
    app.controller.showsSidebar = false;
    for (var i = 0; i < 90; i++) {
      await tester.pump(glassPumpStep);
      final now = app.see().clear;
      expect((now - last).abs(), lessThan(_step), reason: 'frame $i');
      last = now;
    }
    expect(last, moreOrLessEquals(0, epsilon: 0.1));
  });

  testWidgets('the content makes room for a rail that comes out of the button, '
      'and gives it back as the rail grows into a sidebar over it', (
    tester,
  ) async {
    final app = _App(tester, beside: false);
    await app.pump();
    expect(app.see().clear, 0);
    final rail = await app.follow(() {
      app.controller
        ..showsSidebarAsRail = true
        ..showsSidebar = true;
    });
    expect(rail.last.clear, 72);
    final over = await app.follow(
      () => app.controller.showsSidebarAsRail = false,
    );
    expect(over.last.clear, 0);
  });

  testWidgets('under Reduce Motion the content moves with the sidebar too', (
    tester,
  ) async {
    final app = _App(tester, reduceMotion: true);
    await app.pump();
    app.controller.showsSidebar = false;
    await tester.pump();
    expect(app.see().clear, 280);
    await tester.pump(const Duration(milliseconds: 200));
    expect(app.see().clear, inExclusiveRange(1, 279));
    await tester.settleMotion();
    expect(app.see().clear, 0);
  });
}
