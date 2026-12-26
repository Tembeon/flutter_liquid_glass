// A bar's items that come and go by a transition of the app's own
// (GlassBarItemStyle.transition).
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

GlassBarItem _icon(String name) => GlassBarItem(
  key: ValueKey(name),
  icon: SizedBox.square(
    key: ValueKey('icon $name'),
    dimension: 20,
    child: const ColoredBox(color: Color(0xFF204060)),
  ),
  semanticLabel: name,
  onPressed: () {},
);

// Up from below its place and out over it, fading.
const _rises = ContentTransition.pose(
  insert: MotionPose(offset: Offset(0, 30), opacity: 0),
  remove: MotionPose(offset: Offset(0, -30), opacity: 0),
);

void main() {
  Future<void> show(
    WidgetTester tester,
    List<String> items, {
    ContentTransition transition = _rises,
    bool reduceMotion = false,
    TextDirection textDirection = TextDirection.ltr,
  }) => tester.pumpWidget(
    GlassTestApp(
      textDirection: textDirection,
      theme: GlassThemeData(
        styles: [
          GlassToolbar.styleFrom(itemTransition: transition),
          GlassNavigationBar.styleFrom(itemTransition: transition),
        ],
      ),
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(402, 874),
          padding: const EdgeInsets.only(top: 62, bottom: 34),
          disableAnimations: reduceMotion,
        ),
        child: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            trailing: [for (final name in items) _icon(name)],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
  Rect at(WidgetTester tester, String name) =>
      tester.getRect(find.byKey(ValueKey('icon $name')));

  testWidgets('an item stands across in its place and wears the pose alone, '
      'at its size', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await show(tester, ['a', 'b']);
    await tester.settleMotion();
    final a = at(tester, 'a');
    final b = at(tester, 'b');
    await show(tester, ['b']);
    await tester.settleMotion();
    await show(tester, ['a', 'b']);
    await tester.pump(glassPumpStep);
    expect(at(tester, 'a').center.dx, moreOrLessEquals(a.center.dx));
    expect(at(tester, 'a').top, greaterThan(a.top + 25));
    await tester.settleMotion();
    expect((at(tester, 'a'), at(tester, 'b')), (a, b));

    await show(tester, ['b']);
    var rises = a.top;
    for (var i = 0; i < 12; i++) {
      await tester.pump(glassPumpStep);
      final now = at(tester, 'a');
      expect(now.center.dx, moreOrLessEquals(a.center.dx, epsilon: 0.01));
      expect(now.top, lessThanOrEqualTo(rises + 0.5));
      rises = now.top;
    }
    expect(rises, lessThan(a.top - 10));
  });

  testWidgets('nothing jumps as an item that comes is taken back, and comes '
      'again', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await show(tester, ['b']);
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester)..sample();
    for (final (items, frames) in [
      (['a', 'b'], 12),
      (['b'], 6),
      (['a', 'b'], 60),
      (['b'], 12),
      (['a', 'b', 'c'], 7),
      (['c'], 60),
    ]) {
      await show(tester, items);
      await probe.pump(frames);
    }
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('it goes across the bar as the bar reads, and under Reduce '
      'Motion fades in its place', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    const across = ContentTransition.slide(offset: Offset(40, 0));
    for (final direction in TextDirection.values) {
      await show(tester, ['b'], transition: across, textDirection: direction);
      await tester.settleMotion();
      await show(
        tester,
        ['a', 'b'],
        transition: across,
        textDirection: direction,
      );
      await tester.pump(glassPumpStep);
      final from = at(tester, 'a').center.dx;
      await tester.settleMotion();
      expect(
        from - at(tester, 'a').center.dx,
        direction == TextDirection.ltr ? greaterThan(30) : lessThan(-30),
      );
    }
    await show(tester, ['b'], transition: across, reduceMotion: true);
    await tester.settleMotion();
    await show(tester, ['a', 'b'], transition: across, reduceMotion: true);
    await tester.pump(glassPumpStep);
    final from = at(tester, 'a').center.dx;
    await tester.settleMotion();
    expect(at(tester, 'a').center.dx, moreOrLessEquals(from));
  });
}
