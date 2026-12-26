import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _side = GlassListRowAnimation.pose(
  insert: MotionPose(offset: Offset(200, 0)),
  remove: MotionPose(offset: Offset(0, 80), opacity: 0),
);

late ValueNotifier<List<String>> _names;

Widget _list(
  List<String> names, {
  GlassListRowAnimation animation = _side,
  bool sliver = false,
  TextDirection direction = TextDirection.ltr,
  bool reduceMotion = false,
}) {
  _names = ValueNotifier(names);
  return MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Directionality(
      textDirection: direction,
      child: GlassTestScope(
        child: ValueListenableBuilder(
          valueListenable: _names,
          builder: (context, names, _) => CustomScrollView(
            slivers: [
              if (sliver)
                GlassSliverListSection(
                  ids: names,
                  rowAnimation: animation,
                  itemCount: names.length,
                  itemBuilder: (context, i) => _row(names[i]),
                )
              else
                SliverToBoxAdapter(
                  child: GlassListSection(
                    ids: names,
                    rowAnimation: animation,
                    children: [for (final name in names) _row(name)],
                  ),
                ),
              const SliverToBoxAdapter(
                child: SizedBox(key: ValueKey('below'), height: 20),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _row(String name) =>
    GlassListRow(key: ValueKey(name), title: Text(name));

Offset _at(WidgetTester tester, String name) =>
    tester.getTopLeft(find.byKey(ValueKey(name)));

Future<void> _change(WidgetTester tester, List<String> names) {
  withSpring(Spring.smooth, () => _names.value = names);
  return tester.pump();
}

void main() {
  for (final sliver in [false, true]) {
    final kind = sliver ? 'a lazy section' : 'a section';
    testWidgets('a row of $kind comes in from the pose the app gives and '
        'leaves into the other, while the rows make room', (tester) async {
      await tester.pumpWidget(_list(['a', 'c'], sliver: sliver));
      await tester.settleMotion();
      final a = _at(tester, 'a');
      final c = _at(tester, 'c');
      await _change(tester, ['a', 'b', 'c']);
      await tester.pump(glassPumpStep);
      expect(_at(tester, 'b').dx - a.dx, inInclusiveRange(150, 200));
      expect(_at(tester, 'b').dy, moreOrLessEquals(c.dy, epsilon: 0.1));
      expect(_at(tester, 'c').dy, lessThan(c.dy + 20));
      await tester.settleMotion();
      final b = _at(tester, 'b');
      expect(b, c);
      expect(_at(tester, 'c').dy, greaterThan(c.dy + 40));

      await _change(tester, ['a', 'c']);
      await tester.pump(const Duration(milliseconds: 100));
      expect(_at(tester, 'b').dx, b.dx);
      expect(_at(tester, 'b').dy, greaterThan(b.dy + 10));
      await tester.settleMotion();
      expect(find.byKey(const ValueKey('b')), findsNothing);
    });

    testWidgets("the rows of $kind and what is below move on the app's spring, "
        'and jump as ever without a withSpring', (tester) async {
      GlassListRowAnimation on(MotionAnimation? animation) =>
          GlassListRowAnimation.pose(
            insert: const MotionPose(opacity: 0),
            animation: animation,
          );
      // How far past their places the last row and what is below it go.
      Future<({double row, double below})> past(
        GlassListRowAnimation animation,
      ) async {
        await tester.pumpWidget(
          _list(['a', 'c'], animation: animation, sliver: sliver),
        );
        await tester.settleMotion();
        await _change(tester, ['a', 'b', 'c']);
        var row = 0.0;
        var below = 0.0;
        for (var frame = 0; frame < 40; frame++) {
          await tester.pump(glassPumpStep);
          row = math.max(row, _at(tester, 'c').dy);
          below = math.max(below, _at(tester, 'below').dy);
        }
        await tester.settleMotion();
        return (
          row: row - _at(tester, 'c').dy,
          below: below - _at(tester, 'below').dy,
        );
      }

      final table = await past(on(null));
      expect(table.row, lessThan(0.1));
      expect(table.below, lessThan(0.1));
      final own = await past(on(const Spring(bounce: 0.4)));
      expect(own.row, greaterThan(3));
      expect(own.below, closeTo(own.row, 0.1));

      final c = _at(tester, 'c');
      _names.value = ['c'];
      await tester.pump();
      expect(_at(tester, 'c').dy, lessThan(c.dy - 80));
      final home = _at(tester, 'c');
      await tester.settleMotion();
      expect(_at(tester, 'c'), home);
    });

    testWidgets('the rows $kind starts with come in one after another where '
        'the animation has them appear', (tester) async {
      const animation = GlassListRowAnimation.pose(
        insert: MotionPose(offset: Offset(200, 0)),
        stagger: Duration(milliseconds: 100),
        appears: true,
      );
      final names = ['a', 'b', 'c'];
      await tester.pumpWidget(
        _list(names, animation: animation, sliver: sliver),
      );
      await tester.pump(const Duration(milliseconds: 60));
      final left = [for (final name in names) _at(tester, name).dx];
      expect(left[0], lessThan(left[1]));
      expect(left[1], left[2]);
      await tester.settleMotion();
      expect({for (final name in names) _at(tester, name).dx}, hasLength(1));
      expect(_at(tester, 'a').dx, lessThan(left[0]));
    });
  }

  testWidgets('a pose goes with the reading direction, the ways of iOS do '
      'not', (tester) async {
    Future<double> cameFrom(GlassListRowAnimation animation) async {
      await tester.pumpWidget(
        _list(['a'], animation: animation, direction: TextDirection.rtl),
      );
      await tester.settleMotion();
      await _change(tester, ['a', 'b']);
      await tester.pump(glassPumpStep);
      final start = _at(tester, 'b').dx;
      await tester.settleMotion();
      return start - _at(tester, 'b').dx;
    }

    expect(await cameFrom(_side), lessThan(-150));
    expect(await cameFrom(GlassListRowAnimation.right), greaterThan(150));
  });

  testWidgets('under Reduce Motion a row fades in its place', (tester) async {
    await tester.pumpWidget(_list(['a'], reduceMotion: true));
    await tester.settleMotion();
    await _change(tester, ['a', 'b']);
    await tester.pump(glassPumpStep);
    final start = _at(tester, 'b').dx;
    await tester.settleMotion();
    expect(_at(tester, 'b').dx, start);
  });
}
