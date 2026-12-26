// What a swiped row tells its controller, what holds it while an action asks,
// and what an app sees of its actions on their way in, out and off.

import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/list_host.dart';
import 'support/painted_fills.dart';
import 'support/swipe_rows.dart';

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);

void main() {
  final log = <String>[];
  setUp(log.clear);

  GlassSwipeAction action(
    String title, {
    bool destructive = false,
    Color? color,
    Future<bool> Function()? confirm,
  }) => GlassSwipeAction(
    title: title,
    destructive: destructive,
    backgroundColor: color,
    confirm: confirm,
    onPressed: () => log.add(title),
  );

  Widget row(
    String name, {
    GlassSwipeActionsController? controller,
    List<GlassSwipeAction> leading = const [],
    List<GlassSwipeAction> trailing = const [],
    GlassSwipeActionsMotionStyle? motion,
  }) => GlassSwipeActions(
    key: ValueKey(name),
    controller: controller,
    leading: leading,
    trailing: trailing,
    style: GlassSwipeActionsStyle(motion: motion),
    child: GlassListRow(title: Text(name)),
  );

  Widget section(List<Widget> rows) =>
      listHost(GlassListSection(children: rows));

  GlassSwipeActionsController controlled() {
    final controller = GlassSwipeActionsController();
    addTearDown(controller.dispose);
    return controller;
  }

  double left(WidgetTester tester, String name) =>
      tester.getTopLeft(find.text(name)).dx;

  testWidgets('a controller tells of each side the row shows, under the finger '
      'as from code, and of nothing else', (tester) async {
    final controller = controlled();
    final heard = <GlassSwipeSide?>[];
    controller.addListener(() => heard.add(controller.openSide));
    await tester.pumpWidget(
      section([
        row(
          'a',
          controller: controller,
          leading: [action('Pin')],
          trailing: [action('Flag'), action('Mute')],
        ),
      ]),
    );
    List<GlassSwipeSide?> since() {
      final all = [...heard];
      heard.clear();
      return all;
    }

    final finger = await tester.startGesture(
      tester.getCenter(find.text('a')) + const Offset(100, 0),
    );
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(-10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(since(), [GlassSwipeSide.trailing]);
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(since(), [GlassSwipeSide.leading]);
    await finger.up();
    await tester.settleMotion();
    expect(since(), isEmpty);
    expect(controller.openSide, GlassSwipeSide.leading);
    controller.close();
    expect(since(), [null]);
    await tester.settleMotion();
    controller.open();
    await tester.settleMotion();
    expect(since(), [GlassSwipeSide.trailing]);
    await tester.tap(find.text('Flag'));
    expect(since(), [null]);
    expect(log, ['Flag']);
    await tester.settleMotion();
    expect(since(), isEmpty);
  });

  testWidgets('while an action asks nothing moves its row or runs another: no '
      'finger, no code and no other row', (tester) async {
    final controller = controlled();
    final other = controlled();
    var asked = 0;
    var answer = Completer<bool>();
    await tester.pumpWidget(
      section([
        row(
          'a',
          controller: controller,
          trailing: [
            action(
              'Ask',
              confirm: () {
                asked++;
                return answer.future;
              },
            ),
            action('Flag'),
          ],
        ),
        row('b', controller: other, trailing: [action('Mute')]),
      ]),
    );
    final home = left(tester, 'a');
    controller.open();
    await tester.settleMotion();
    final open = left(tester, 'a');
    expect(open, lessThan(home - 100));
    await tester.tap(find.text('Ask'));
    await tester.settleMotion();
    expect(asked, 1);

    await tester.tap(find.text('Ask'));
    await tester.tap(find.text('Flag'));
    final middle = tester.getCenter(find.byType(GlassListSection)).dx;
    await tester.dragFrom(
      Offset(middle, tester.getCenter(find.text('a')).dy),
      const Offset(200, 0),
      touchSlopX: 0,
    );
    await tester.settleMotion();
    controller.close();
    await tester.settleMotion();
    controller.open();
    other.open();
    await tester.settleMotion();
    expect(asked, 1);
    expect(log, isEmpty);
    expect(left(tester, 'a'), open);
    expect(controller.openSide, GlassSwipeSide.trailing);

    answer.complete(false);
    await tester.pump();
    await tester.settleMotion();
    expect(log, isEmpty);
    expect(left(tester, 'a'), home);

    // It is a row as any other again.
    answer = Completer<bool>();
    controller.open();
    await tester.settleMotion();
    await tester.tap(find.text('Ask'));
    answer.complete(true);
    await tester.pump();
    await tester.settleMotion();
    expect(asked, 2);
    expect(log, ['Ask']);
    expect(left(tester, 'a'), home);
  });

  testWidgets('a finger the system takes away leaves the row closed', (
    tester,
  ) async {
    final controller = controlled();
    await tester.pumpWidget(
      section([
        row('a', controller: controller, trailing: [action('Flag')]),
      ]),
    );
    final home = left(tester, 'a');
    final finger = await tester.startGesture(tester.getCenter(find.text('a')));
    for (var i = 0; i < 15; i++) {
      await finger.moveBy(const Offset(-10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(swipeCatchUp);
    expect(left(tester, 'a'), lessThan(home - 100));
    await finger.cancel();
    await tester.settleMotion();
    expect(left(tester, 'a'), home);
    expect(controller.openSide, isNull);
  });

  testWidgets('a row a full swipe has swept off waits for its app while '
      'another opens and closes', (tester) async {
    final other = controlled();
    await tester.pumpWidget(
      section([
        row('a', trailing: [action('Delete', destructive: true)]),
        row('b', controller: other, trailing: [action('Mute')]),
      ]),
    );
    final home = left(tester, 'a');
    await tester.drag(find.text('a'), const Offset(-380, 0), touchSlopX: 0);
    await tester.settleMotion();
    expect(log, ['Delete']);
    final swept = left(tester, 'a');
    expect(swept, lessThan(home - 300));
    other.open();
    await tester.settleMotion();
    expect(left(tester, 'a'), swept);
    other.close();
    await tester.settleMotion();
    expect(left(tester, 'a'), swept);
  });

  testWidgets('the actions fade in with the row from code, and out with it', (
    tester,
  ) async {
    final controller = controlled();
    await tester.pumpWidget(
      section([
        row(
          'a',
          controller: controller,
          trailing: [action('Flag', color: _red)],
        ),
      ]),
    );
    final view = tester.renderObject<RenderBox>(find.byType(GlassListSection));
    double opacity() => switch (paintedFills(view, _red)) {
      [final fill] => fill.opacity,
      _ => 0,
    };
    Future<List<double>> frames() async {
      final seen = <double>[];
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        seen.add(opacity());
      }
      return seen;
    }

    controller.open();
    final comes = await frames();
    expect(comes[2], lessThan(0.5));
    expect(comes.where((o) => o > 0.05 && o < 0.95).length, greaterThan(5));
    await tester.settleMotion();
    expect(opacity(), 1);
    controller.close();
    final goes = await frames();
    expect(goes[1], greaterThan(0.6));
    expect(goes.where((o) => o > 0.05 && o < 0.95).length, greaterThan(5));
    await tester.settleMotion();
    expect(opacity(), 0);
  });

  testWidgets("an app's spring for the actions scales them in, and not under "
      'Reduce Motion', (tester) async {
    Future<double> widest({Spring? spring, bool reduced = false}) async {
      final controller = GlassSwipeActionsController();
      await tester.pumpWidget(
        MotionTraitsOverride(
          key: UniqueKey(),
          reduceMotion: reduced,
          child: section([
            row(
              'a',
              controller: controller,
              trailing: [action('Flag', color: _red)],
              motion: GlassSwipeActionsMotionStyle(actionSpring: spring),
            ),
          ]),
        ),
      );
      final view = tester.renderObject<RenderBox>(
        find.byType(GlassListSection),
      );
      controller.open();
      var widest = 0.0;
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        for (final fill in paintedFills(view, _red)) {
          if (fill.whole.width > widest) widest = fill.whole.width;
        }
      }
      await tester.settleMotion();
      final rest = paintedFills(view, _red).single.whole.width;
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      return widest / rest;
    }

    const bouncy = Spring(duration: 0.4, bounce: 0.7);
    final own = await widest();
    expect(own, lessThan(1.1));
    expect(await widest(spring: bouncy), greaterThan(own + 0.1));
    expect(
      await widest(spring: bouncy, reduced: true),
      moreOrLessEquals(await widest(reduced: true), epsilon: 0.001),
    );
  });

  testWidgets('a deleted row goes off on the animation its app deletes it on, '
      'as the rows below close up', (tester) async {
    var names = ['a', 'b', 'c'];
    late StateSetter change;
    final controller = controlled();
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          change = setState;
          return listHost(
            GlassListSection(
              ids: names,
              children: [
                for (final name in names)
                  row(
                    name,
                    controller: name == 'b' ? controller : null,
                    trailing: [
                      action('Delete $name', destructive: true, color: _blue),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
    controller.open();
    await tester.settleMotion();
    final start = left(tester, 'b');
    final below = tester.getTopLeft(find.text('c')).dy;
    final end = tester.getTopLeft(find.text('b')).dy;
    await tester.tap(find.text('Delete b'));
    // Three times as slow as the list's own.
    withSpring(
      const Spring.response(1.5),
      () => change(() => names = ['a', 'c']),
    );
    await tester.pump();
    final width = tester.getSize(find.byType(GlassListSection)).width;
    var checked = 0;
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final row = find.text('b');
      if (row.evaluate().isEmpty) break;
      final up = (below - tester.getTopLeft(find.text('c')).dy) / (below - end);
      final off = (start - left(tester, 'b')) / width;
      if (up < 0.1 || up > 0.7) continue;
      checked++;
      expect(off, lessThan(up + 0.12), reason: 'frame $i');
    }
    expect(checked, greaterThan(5));
    await tester.settleMotion();
    expect(find.text('b'), findsNothing);
  });
}
