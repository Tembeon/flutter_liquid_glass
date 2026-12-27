// The bars as another page comes while the last one is still on its way out:
// they go on from where they are drawn.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

GlassBarItem _icon(String name) => GlassBarItem(
  key: ValueKey(name),
  icon: SizedBox.square(key: ValueKey('icon $name'), dimension: 20),
  semanticLabel: name,
  onPressed: () {},
);

GlassBarItem _words(String name) => GlassBarItem(
  key: ValueKey(name),
  label: Text(name),
  onPressed: () {},
);

final _source = MotionSource();

final _content = Center(
  child: GlassZoomSource(
    source: _source,
    child: const SizedBox.square(dimension: 80),
  ),
);

/// Under the pages with bars: a glass page without them, or a page of another
/// kind.
Route<void> _below({required bool glass}) => glass
    ? GlassPageRoute<void>(builder: (_) => GlassPageScaffold(child: _content))
    : PageRouteBuilder<void>(
        pageBuilder: (_, _, _) =>
            ColoredBox(color: const Color(0xFFFFFFFF), child: _content),
      );

Route<void> _page(
  String name, {
  bool zooms = false,
  bool bar = true,
  bool toolbar = true,
}) => GlassPageRoute<void>(
  source: zooms ? _source : null,
  builder: (_) => GlassPageScaffold(
    navigationBar: bar
        ? GlassNavigationBar(
            automaticallyImplyLeading: false,
            leading: [_icon('Add')],
            title: Text(name),
            trailing: [_icon('Share')],
          )
        : null,
    toolbar: toolbar ? GlassToolbar(items: [_words('Send $name')]) : null,
    child: const SizedBox.expand(),
  ),
);

void main() {
  late GlobalKey<NavigatorState> navigator;
  setUp(() => navigator = GlobalKey());

  void push(Route<void> route) =>
      unawaited(navigator.currentState!.push(route));

  Future<void> show(
    WidgetTester tester, {
    required bool glass,
    TextDirection direction = TextDirection.ltr,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        textDirection: direction,
        home: const GlassPageScaffold(child: SizedBox.expand()),
      ),
    );
    await tester.settleMotion();
    push(_below(glass: glass));
    await tester.settleMotion();
  }

  for (final glass in [true, false]) {
    final under = glass ? 'a glass page' : 'a page of another kind';
    for (final (what, zooms, zoomsIn, bar, toolbar) in [
      ('page', false, false, true, true),
      ('page as the last one zooms back', true, false, true, true),
      ('page that zooms', false, true, true, true),
      ('page without a navigation bar', false, false, false, true),
      ('page without a toolbar', false, false, true, false),
      ('page without either', false, false, false, false),
    ]) {
      testWidgets('they go on over $under to the next $what', (tester) async {
        await show(tester, glass: glass);
        for (final gap in [0, 3, 4, 6, 9, 13]) {
          push(_page('one', zooms: zooms));
          await tester.settleMotion();
          final probe = GlassContinuityProbe(tester)
            ..cuts = (jump) => !jump.widget.contains('_BarIslands');
          await probe.pump(3);
          navigator.currentState!.pop();
          await probe.pump(gap);
          push(_page('two', zooms: zoomsIn, bar: bar, toolbar: toolbar));
          await probe.pump(90);
          expect(probe.takeJumps(), isEmpty, reason: '$gap frames later');
          navigator.currentState!.pop();
          await tester.settleMotion();
        }
      });
    }

    for (final direction in TextDirection.values) {
      testWidgets('the navigation bar comes back over $under no further than '
          'its place, ${direction.name}', (tester) async {
        final add = find.byKey(const ValueKey('icon Add'));
        await show(tester, glass: glass, direction: direction);
        for (final gap in [3, 6, 9, 13]) {
          push(_page('one'));
          await tester.settleMotion();
          final place = tester.getRect(add).center.dx;
          double aside() =>
              (tester.getRect(add).center.dx - place) *
              (direction == TextDirection.ltr ? 1 : -1);
          navigator.currentState!.pop();
          await tester.pumpMotionFrames(gap);
          push(_page('two'));
          var was = aside();
          expect(was, greaterThan(50));
          for (var i = 0; i < 60; i++) {
            await tester.pump(glassPumpStep);
            final now = aside();
            expect(now, inInclusiveRange(-0.5, was + 0.5), reason: '$gap, $i');
            was = now;
          }
          expect(was, moreOrLessEquals(0, epsilon: 0.5));
          navigator.currentState!.pop();
          await tester.settleMotion();
        }
      });
    }
  }

  testWidgets('the navigation bar of the page below, on its way back, goes '
      'again as the next page has none', (tester) async {
    await show(tester, glass: true);
    push(_page('below'));
    await tester.settleMotion();
    final add = find.byKey(const ValueKey('icon Add'), skipOffstage: false);
    final place = tester.getRect(add).center.dx;
    for (final gap in [3, 6, 9, 13]) {
      push(_page('one', bar: false));
      await tester.settleMotion();
      navigator.currentState!.pop();
      await tester.pumpMotionFrames(gap);
      push(_page('two', bar: false));
      var was = tester.getRect(add).center.dx - place;
      expect(was, inExclusiveRange(-402, 0));
      for (var i = 0; i < 30; i++) {
        await tester.pump(glassPumpStep);
        final now = tester.getRect(add).center.dx - place;
        expect(now, inInclusiveRange(-402.5, was + 0.5), reason: '$gap, $i');
        was = now;
      }
      await tester.settleMotion();
      navigator.currentState!.pop();
      await tester.settleMotion();
    }
  });
}
