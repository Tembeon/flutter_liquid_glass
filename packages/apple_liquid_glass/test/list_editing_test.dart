import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/list_host.dart';

final _marks = find.byWidgetPredicate(
  (widget) => '${widget.runtimeType}' == '_EditMark',
);

Rect _markBox(WidgetTester tester, int index) => tester.getRect(
  find
      .descendant(of: _marks.at(index), matching: find.byType(CustomPaint))
      .last,
);

void main() {
  for (final (layout, inset) in [
    (GlassListLayout.insetGrouped, 20.0),
    (GlassListLayout.grouped, 16.0),
    (GlassListLayout.plain, 16.0),
  ]) {
    testWidgets('editing in a ${layout.name} list puts the text at 60, the '
        'control 19.17 in and the separator from the text to $inset before '
        'the end, and hides the accessories', (tester) async {
      await tester.pumpWidget(
        listHost(
          GlassListEditing(
            editing: true,
            child: GlassListSection(
              layout: layout,
              children: [
                GlassListRow(
                  title: const Text('One'),
                  accessories: [
                    const GlassListAccessory.custom(
                      SizedBox(key: Key('switch'), width: 51),
                    ),
                    const GlassListAccessory.disclosureIndicator(),
                    GlassListAccessory.delete(onPressed: () {}),
                  ],
                ),
                GlassListRow(
                  title: const Text('Two'),
                  accessories: [GlassListAccessory.delete(onPressed: () {})],
                ),
              ],
            ),
          ),
        ),
      );
      final row = tester.getRect(find.byType(GlassListRow).first);
      expect(tester.getTopLeft(find.text('One')).dx - row.left, 60);
      final box = _markBox(tester, 0);
      expect(box.left - row.left, moreOrLessEquals(19.17));
      expect(box.width, moreOrLessEquals(25.67));
      expect(box.height, moreOrLessEquals(25.67));
      expect(box.center.dy, moreOrLessEquals(row.center.dy));
      expect(find.byKey(const Key('switch')), findsNothing);
      expect(
        find.byType(GlassListRow).first,
        paints..something((method, arguments) {
          if (method != #drawRect) return false;
          final rect = arguments[0] as Rect;
          return rect.height == 1 &&
              rect.left == 60 &&
              rect.right == row.width - inset;
        }),
      );
    });
  }

  testWidgets('a symbol moves the text 40 further past the control', (
    tester,
  ) async {
    await tester.pumpWidget(
      listHost(
        GlassListEditing(
          editing: true,
          child: GlassListSection(
            children: [
              GlassListRow(
                leading: const Icon(IconData(0x41)),
                title: const Text('One'),
                accessories: [GlassListAccessory.delete(onPressed: () {})],
              ),
            ],
          ),
        ),
      ),
    );
    final row = tester.getRect(find.byType(GlassListRow));
    expect(tester.getTopLeft(find.text('One')).dx - row.left, 100);
  });

  testWidgets('the minus reveals the Delete action, whose tap deletes; the '
      'row takes no press while editing', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      listHost(
        GlassListEditing(
          editing: true,
          child: GlassListSection(
            children: [
              GlassListRow(
                title: const Text('One'),
                onPressed: () => log.add('pressed'),
                accessories: [
                  GlassListAccessory.delete(
                    onPressed: () => log.add('deleted'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('One'));
    await tester.settleMotion();
    expect(log, isEmpty);
    expect(find.text('Delete'), findsNothing);
    await tester.tapAt(_markBox(tester, 0).center);
    await tester.settleMotion();
    expect(find.text('Delete'), findsOneWidget);
    final row = tester.getRect(find.byType(GlassListRow));
    expect(tester.getRect(find.text('Delete')).right, lessThan(row.right));
    await tester.tap(find.text('Delete'));
    await tester.settleMotion();
    expect(log, ['deleted']);
  });

  testWidgets('the plus inserts; out of editing the row presses as before', (
    tester,
  ) async {
    final log = <String>[];
    Widget list({required bool editing}) => listHost(
      GlassListEditing(
        editing: editing,
        child: GlassListSection(
          children: [
            GlassListRow(
              title: const Text('One'),
              onPressed: () => log.add('pressed'),
              accessories: [
                GlassListAccessory.insert(onPressed: () => log.add('inserted')),
              ],
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(list(editing: true));
    await tester.tapAt(_markBox(tester, 0).center);
    await tester.settleMotion();
    expect(log, ['inserted']);
    await tester.pumpWidget(list(editing: false));
    await tester.settleMotion();
    expect(_marks, findsNothing);
    final row = tester.getRect(find.byType(GlassListRow));
    expect(tester.getTopLeft(find.text('One')).dx - row.left, 20);
    await tester.tap(find.text('One'));
    await tester.settleMotion();
    expect(log, ['inserted', 'pressed']);
  });

  testWidgets('the controls read as Delete and Insert buttons of their row', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      listHost(
        GlassListEditing(
          editing: true,
          child: GlassListSection(
            children: [
              GlassListRow(
                title: const Text('One'),
                accessories: [GlassListAccessory.delete(onPressed: () {})],
              ),
              GlassListRow(
                title: const Text('Two'),
                accessories: [GlassListAccessory.insert(onPressed: () {})],
              ),
            ],
          ),
        ),
      ),
    );
    for (final label in ['Delete, One', 'Insert, Two']) {
      final data = tester
          .getSemantics(find.bySemanticsLabel(label))
          .getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
    }
    semantics.dispose();
  });

  testWidgets('selecting editing toggles a row by its value on a tap, one '
      'selection across sections, and fills a selected row', (tester) async {
    final selection = GlassListSelectionController<Object>({'b'});
    addTearDown(selection.dispose);
    Widget list() => listHost(
      StatefulBuilder(
        builder: (context, setState) => GlassListEditing(
          editing: true,
          selection: selection,
          child: Column(
            children: [
              GlassListSection(
                children: [
                  GlassListRow(
                    title: const Text('A'),
                    id: 'a',
                    accessories: [GlassListAccessory.delete(onPressed: () {})],
                  ),
                  const GlassListRow(title: Text('B'), id: 'b'),
                ],
              ),
              const GlassListSection(
                children: [GlassListRow(title: Text('C'), id: 'c')],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(list());
    expect(_marks, findsNWidgets(3));
    final row = tester.getRect(find.byType(GlassListRow).first);
    expect(tester.getTopLeft(find.text('A')).dx - row.left, 60);
    expect(
      find.byType(GlassListRow).at(1),
      paints..path(color: const Color(0xFFD1D1D6)),
    );
    expect(
      find.byType(GlassListRow).first,
      isNot(paints..path(color: const Color(0xFFD1D1D6))),
    );
    await tester.tap(find.text('A'));
    await tester.settleMotion();
    await tester.tap(find.text('C'));
    await tester.settleMotion();
    expect(selection.value, {'a', 'b', 'c'});
    await tester.tap(find.text('B'));
    await tester.settleMotion();
    expect(selection.value, {'a', 'c'});
    expect(find.bySemanticsLabel(RegExp('^Delete')), findsNothing);
  });

  testWidgets('a row without a value or an edit callback keeps its own '
      'layout in editing', (tester) async {
    await tester.pumpWidget(
      listHost(
        const GlassListEditing(
          editing: true,
          child: GlassListSection(children: [GlassListRow(title: Text('One'))]),
        ),
      ),
    );
    expect(_marks, findsNothing);
    final row = tester.getRect(find.byType(GlassListRow));
    expect(tester.getTopLeft(find.text('One')).dx - row.left, 20);
  });

  testWidgets('going into editing moves the text to 60 on the table spring, '
      'critically damped at 0.3, with the control sliding and fading in; '
      'coming out moves it all back', (tester) async {
    Widget list({required bool editing}) => listHost(
      GlassListEditing(
        editing: editing,
        child: GlassListSection(
          children: [
            GlassListRow(
              title: const Text('One'),
              accessories: [GlassListAccessory.delete(onPressed: () {})],
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(list(editing: false));
    final row = tester.getRect(find.byType(GlassListRow));
    double text() => tester.getTopLeft(find.text('One')).dx - row.left;
    expect(text(), 20);
    await tester.pumpWidget(list(editing: true));
    final start = tester.binding.clock.now();
    await tester.pumpMotionFrames(6);
    final t = tester.binding.clock.now().difference(start).inMicroseconds / 1e6;
    const omega = 2 * math.pi / 0.3;
    final p = 1 - (1 + omega * t) * math.exp(-omega * t);
    expect(text(), moreOrLessEquals(20 + 40 * p, epsilon: 1.5));
    expect(_marks, findsOneWidget);
    expect(_markBox(tester, 0).left - row.left, lessThan(19.17));
    await tester.settleMotion();
    expect(text(), moreOrLessEquals(60));
    expect(_markBox(tester, 0).left - row.left, moreOrLessEquals(19.17));
    await tester.pumpWidget(list(editing: false));
    await tester.pumpMotionFrames(6);
    expect(text(), greaterThan(21));
    expect(text(), lessThan(59));
    expect(_marks, findsOneWidget);
    await tester.settleMotion();
    expect(text(), moreOrLessEquals(20));
    expect(_marks, findsNothing);
  });

  for (final direction in TextDirection.values) {
    testWidgets("a row's text stays before the row's end and off its detail in "
        'each frame into editing and out of it, turned back in the middle '
        '(${direction.name})', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final ltr = direction == TextDirection.ltr;
      for (final (title, subtitle, detail, leading, crosses) in const [
        ('Title', null, 'Detail', false, false),
        ('xxxxxxxxxxxx', null, 'Detail', false, true),
        ('xxxxxxxxxx', null, 'value of', false, true),
        ('xxxxxxxxxx xxxxxxxx', null, null, false, false),
        ('xxxxxxxxxxxxxxxxxx', null, null, false, false),
        ('Title', 'yyyyyyyyyyyyyyyyyyyyyyyyyyyy', null, false, false),
        ('xxxxxxxxxx xxxxxx', null, null, true, false),
        ('xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx', null, 'Detail', false, false),
      ]) {
        Widget app({required bool editing}) => listHost(
          Directionality(
            textDirection: direction,
            child: GlassListEditing(
              editing: editing,
              child: GlassListSection(
                onReorderItem: (_, _) {},
                ids: const [0],
                children: [
                  GlassListRow(
                    leading: leading ? const Icon(IconData(0x41)) : null,
                    title: Text(title),
                    subtitle: subtitle == null ? null : Text(subtitle),
                    detail: detail == null ? null : Text(detail),
                    accessories: [
                      GlassListAccessory.delete(onPressed: () {}),
                      const GlassListAccessory.reorder(),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(app(editing: false));
        final texts = [title, ?subtitle, ?detail];
        final start = leading ? 60 : 20;
        void expectApart(String at) {
          final row = tester.getRect(find.byType(GlassListRow));
          final rects = [
            for (final text in texts) tester.getRect(find.text(text)),
          ];
          final ahead = ltr
              ? rects.first.left - row.left
              : row.right - rects.first.right;
          // The content's end goes 35 points as its start goes 40.
          final end = 20 + (ahead - start) * 35 / 40;
          for (final (i, rect) in rects.indexed) {
            expect(
              ltr ? row.right - rect.right : rect.left - row.left,
              greaterThan(end - 0.5),
              reason: '"${texts[i]}" $at',
            );
          }
          // One that goes under the text and comes up again crosses its end by
          // a straight line.
          final rests = ahead == start || ahead == start + 40;
          if (detail != null && (!crosses || rests)) {
            final both = rects.first.intersect(rects.last);
            expect(
              math.min(both.width, both.height),
              lessThan(0.5),
              reason: '"$title" over "$detail" $at',
            );
          }
        }

        for (final (editing, frames) in [
          (true, 60),
          (false, 60),
          (true, 4),
          (false, 3),
          (true, 60),
          (false, 5),
          (true, 4),
          (false, 60),
        ]) {
          await tester.pumpWidget(app(editing: editing));
          expectApart('as editing is $editing');
          for (var frame = 0; frame < frames; frame++) {
            await tester.pump(glassPumpStep);
            expectApart('in frame $frame of editing $editing');
          }
        }
      }
    });

    testWidgets('a row that fits out of editing between the insets of editing '
        'lays its text out once each way (${direction.name})', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      var laid = 0;
      Widget app({required bool editing}) => listHost(
        Directionality(
          textDirection: direction,
          child: GlassListEditing(
            editing: editing,
            child: GlassListSection(
              children: [
                GlassListRow(
                  title: _Laid(
                    onLaid: () => laid++,
                    child: const Text('Title'),
                  ),
                  detail: const Text('Detail'),
                  accessories: [GlassListAccessory.delete(onPressed: () {})],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpWidget(app(editing: false));
      for (final editing in [true, false, true, false]) {
        laid = 0;
        await tester.pumpWidget(app(editing: editing));
        await tester.settleMotion();
        expect(laid, lessThanOrEqualTo(1));
      }
    });

    testWidgets('an accessory that always shows takes a tap where it is drawn '
        'in each frame of an editing change, but under the grip '
        '(${direction.name})', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      var taps = 0;
      const custom = Key('custom');
      Widget app({required bool editing}) => listHost(
        Directionality(
          textDirection: direction,
          child: GlassListEditing(
            editing: editing,
            child: GlassListSection(
              onReorderItem: (_, _) {},
              ids: const [0],
              children: [
                GlassListRow(
                  title: const Text('Title'),
                  accessories: [
                    GlassListAccessory.custom(
                      GestureDetector(
                        onTap: () => taps++,
                        child: const ColoredBox(
                          key: custom,
                          color: Color(0xFF00FF00),
                          child: SizedBox(width: 40, height: 30),
                        ),
                      ),
                      displayed: GlassListAccessoryDisplay.always,
                    ),
                    GlassListAccessory.delete(onPressed: () {}),
                    const GlassListAccessory.reorder(),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpWidget(app(editing: false));
      for (final (editing, frames) in [
        (true, 8),
        (false, 5),
        (true, 40),
        (false, 40),
      ]) {
        await tester.pumpWidget(app(editing: editing));
        for (var frame = 0; frame < frames; frame++) {
          await tester.pump(glassPumpStep);
          taps = 0;
          final at = tester.getCenter(find.byKey(custom));
          await tester.tapAt(at);
          final grips = find.byType(RawGlassReorderHandle);
          final covered =
              grips.evaluate().isNotEmpty && tester.getRect(grips).contains(at);
          if (covered) continue;
          expect(taps, 1, reason: 'frame $frame of editing $editing');
        }
      }
    });

    testWidgets('a row whose text wraps or whose detail goes under it in '
        'editing moves its text, its detail and the rows below without a jump '
        '(${direction.name})', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final ltr = direction == TextDirection.ltr;
      // From the row's start to the text's, and from its end to the detail's.
      double ahead(Rect row, Rect text) =>
          ltr ? text.left - row.left : row.right - text.right;
      double behind(Rect row, Rect detail) =>
          ltr ? row.right - detail.right : detail.left - row.left;
      for (final (title, detail) in [
        ('Title', 'Detail'),
        ('xxxxxxxx yyyyyyyyy', null),
        ('xxxxxxxxxxxxxxxxxxx yyyyyyyyyyyyyyyyyyy', null),
        ('xxxxxxxxxx', 'value of'),
      ]) {
        Widget app({required bool editing}) => listHost(
          Directionality(
            textDirection: direction,
            child: GlassListEditing(
              editing: editing,
              child: GlassListSection(
                onReorderItem: (_, _) {},
                ids: const [0, 1],
                children: [
                  GlassListRow(
                    title: Text(title),
                    detail: detail == null ? null : Text(detail),
                    accessories: [
                      GlassListAccessory.delete(onPressed: () {}),
                      const GlassListAccessory.reorder(),
                    ],
                  ),
                  const GlassListRow(title: Text('Below')),
                ],
              ),
            ),
          ),
        );
        Rect row() => tester.getRect(find.byType(GlassListRow).first);
        double text() => ahead(row(), tester.getRect(find.text(title)));
        double? end() => detail == null
            ? null
            : behind(row(), tester.getRect(find.text(detail)));
        double below() => tester.getTopLeft(find.text('Below')).dy;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(app(editing: false));
        final rests = {false: (text(), end())};
        for (final editing in [true, false]) {
          await tester.pumpWidget(app(editing: editing));
          var laid = below();
          var (lastText, lastEnd) = (text(), end());
          expect(lastText, moreOrLessEquals(rests[!editing]!.$1));
          for (var frame = 0; frame < 60; frame++) {
            await tester.pump(glassPumpStep);
            final (textNow, endNow) = (text(), end());
            expect((textNow - lastText).abs(), lessThan(8));
            if (below() != laid) {
              expect(title, isNot('Title'));
              expect((below() - laid).abs(), lessThan(8));
              laid = below();
            }
            if (endNow != null && title == 'Title') {
              expect((endNow - lastEnd!).abs(), lessThan(8));
            }
            (lastText, lastEnd) = (textNow, endNow);
          }
          rests[editing] = (lastText, lastEnd);
          expect(lastText, moreOrLessEquals(editing ? 60 : 20));
          if (title == 'Title') {
            expect(lastEnd, moreOrLessEquals(editing ? 55 : 20));
          }
        }
      }
    });
  }

  for (final direction in TextDirection.values) {
    for (final (name, title, subtitle, detail) in const [
      ('goes under its title', 'xxxxxxxxxx', null, 'value of'),
      ('goes under a subtitle', 'Stop 0', 'xxxxxx yyyyyy', 'value of'),
    ]) {
      testWidgets('a detail that $name as its row goes into editing slides '
          'there and back by a straight line, with the row '
          '(${direction.name})', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final ltr = direction == TextDirection.ltr;
        Widget app({required bool editing}) => listHost(
          Directionality(
            textDirection: direction,
            child: GlassListEditing(
              editing: editing,
              child: GlassListSection(
                onReorderItem: (_, _) {},
                ids: const [0],
                children: [
                  GlassListRow(
                    title: Text(title),
                    subtitle: subtitle == null ? null : Text(subtitle),
                    detail: Text(detail),
                    accessories: [
                      GlassListAccessory.delete(onPressed: () {}),
                      const GlassListAccessory.reorder(),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        // Where a text starts in the row, in the reading direction.
        Offset at(String text) {
          final row = tester.getRect(find.byType(GlassListRow));
          final rect = tester.getRect(find.text(text));
          return Offset(
            ltr ? rect.left - row.left : row.right - rect.right,
            rect.top - row.top,
          );
        }

        Future<List<(Offset, Offset)>> edit({
          required bool editing,
          int frames = 60,
        }) async {
          final way = [(at(title), at(detail))];
          await tester.pumpWidget(app(editing: editing));
          way.add((at(title), at(detail)));
          for (var frame = 0; frame < frames; frame++) {
            await tester.pump(glassPumpStep);
            way.add((at(title), at(detail)));
          }
          return way;
        }

        await tester.pumpWidget(app(editing: false));
        final out = at(detail);
        final into = await edit(editing: true);
        final back = await edit(editing: false);
        expect(at(detail), offsetMoreOrLessEquals(out, epsilon: 0.01));
        for (final way in [into, back]) {
          final (from, to) = (way.first.$2, way.last.$2);
          expect(to.dy, isNot(moreOrLessEquals(from.dy, epsilon: 3)));
          expect((to.dx - from.dx).abs(), greaterThan(60));
          for (final (i, (words, value)) in way.indexed) {
            // As far on its way as the title is on its own, both ways at once.
            final share =
                (words.dx - way.first.$1.dx) /
                (way.last.$1.dx - way.first.$1.dx);
            final due = Offset.lerp(from, to, share)!;
            expect(value.dx, closeTo(due.dx, 0.5), reason: 'frame $i');
            expect(value.dy, closeTo(due.dy, 0.5), reason: 'frame $i');
          }
        }

        // Turned back on its way.
        await edit(editing: true, frames: 8);
        final turned = await edit(editing: false);
        for (final way in [into, back, turned]) {
          for (var i = 1; i < way.length; i++) {
            expect(
              (way[i].$2 - way[i - 1].$2).distance,
              lessThan(0.25 * (into.last.$2 - into.first.$2).distance + 1),
              reason: 'frame $i',
            );
          }
        }
        expect(at(detail), offsetMoreOrLessEquals(out, epsilon: 0.01));
      });
    }
  }

  testWidgets('a row kept alive out of view goes into editing and out of it '
      'with the list', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Widget app({required bool editing}) => listHost(
      GlassListEditing(
        editing: editing,
        child: CustomScrollView(
          controller: scroll,
          slivers: [
            GlassSliverListSection(
              itemCount: 60,
              itemBuilder: (context, i) => GlassListRow(
                title: i == 0 ? const _Kept() : Text('Row $i'),
                accessories: [
                  GlassListAccessory.delete(onPressed: () {}),
                  const GlassListAccessory.disclosureIndicator(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(app(editing: false));
    final row = tester.getRect(find.byType(GlassListRow).first);
    double text() => tester.getTopLeft(find.byType(_Kept)).dx - row.left;
    expect(text(), 20);
    for (final editing in [true, false]) {
      scroll.jumpTo(1500);
      await tester.pump();
      expect(find.byType(_Kept), findsNothing);
      expect(find.byType(_Kept, skipOffstage: false), findsOneWidget);
      await tester.pumpWidget(app(editing: editing));
      for (var frame = 0; frame < 6; frame++) {
        await tester.pump(glassPumpStep);
        expect(tester.takeException(), isNull, reason: 'frame $frame');
      }
      // Back in view on the way.
      scroll.jumpTo(0);
      await tester.settleMotion();
      expect(text(), moreOrLessEquals(editing ? 60 : 20));
    }
  });

  testWidgets('a sliver row deleted in a withSpring is read by no one while '
      'it leaves, without moving to another render parent, and is gone once '
      'it rests', (tester) async {
    final semantics = tester.ensureSemantics();
    final rows = ValueNotifier(['One', 'Two', 'Three']);
    addTearDown(rows.dispose);
    await tester.pumpWidget(
      listHost(
        CustomScrollView(
          slivers: [
            GlassListEditing(
              editing: true,
              child: ValueListenableBuilder(
                valueListenable: rows,
                builder: (context, ids, _) => GlassSliverListSection(
                  ids: ids,
                  itemCount: ids.length,
                  itemBuilder: (context, i) => GlassListRow(
                    title: Text(ids[i]),
                    accessories: [
                      GlassListAccessory.delete(
                        onPressed: () => withSpring(
                          Spring.smooth,
                          () => rows.value = [...ids]..removeAt(i),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    _expectRead(tester, indexes: [0, 1, 2], labels: ['One', 'Two', 'Three']);
    final two = _probeOf(tester, 'Two');
    final twoParent = two.parent!;
    expect(twoParent.toStringShallow(), contains('index: 1'));

    await tester.tapAt(_markBox(tester, 1).center);
    await tester.settleMotion();
    await tester.tap(find.text('Delete'));
    await tester.pumpMotionFrames(6);
    expect(find.text('Two'), findsOneWidget);
    expect(_probeOf(tester, 'Two'), same(two));
    expect(two.parent, same(twoParent));
    expect(twoParent.toStringShallow(), contains('index: leaving'));
    _expectRead(tester, indexes: [0, 1], labels: ['One', 'Three']);

    await tester.settleMotion();
    expect(find.text('Two'), findsNothing);
    _expectRead(tester, indexes: [0, 1], labels: ['One', 'Three']);

    final three = _probeOf(tester, 'Three');
    final threeParent = three.parent;
    rows.value = ['Three'];
    await tester.settleMotion();
    expect(_probeOf(tester, 'Three'), same(three));
    expect(three.parent, same(threeParent));
    _expectRead(tester, indexes: [0], labels: ['Three']);
    semantics.dispose();
  });

  testWidgets('a row that deletes keeps its content as editing starts and '
      'ends', (tester) async {
    var made = 0;
    Widget app({required bool editing}) => listHost(
      GlassListEditing(
        editing: editing,
        child: GlassListSection(
          children: [
            GlassListRow(
              title: _Content(onMade: () => made++),
              accessories: [GlassListAccessory.delete(onPressed: () {})],
            ),
          ],
        ),
      ),
    );
    for (final editing in [false, true, false]) {
      await tester.pumpWidget(app(editing: editing));
      await tester.settleMotion();
    }
    expect(made, 1);
  });

  for (final into in [false, true]) {
    testWidgets('a row whose text wraps anew ${into ? 'into' : 'out of'} '
        'editing moves the rows below at the pace of the change', (
      tester,
    ) async {
      var editing = !into;
      late StateSetter set;
      await tester.pumpWidget(
        listHost(
          textScaler: const TextScaler.linear(2),
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return GlassListEditing(
                editing: editing,
                child: GlassListSection(
                  ids: const ['a', 'b'],
                  children: [
                    GlassListRow(
                      title: const Text('Milk cups'),
                      accessories: [
                        GlassListAccessory.delete(onPressed: () {}),
                      ],
                    ),
                    const GlassListRow(title: Text('below')),
                  ],
                ),
              );
            },
          ),
        ),
      );
      await tester.settleMotion();
      double top() => tester.getTopLeft(find.text('below')).dy;
      final from = top();
      withSpring(Spring.smooth, () => set(() => editing = into));
      var last = from;
      var most = 0.0;
      for (var i = 0; i < 60; i++) {
        await tester.pump(glassPumpStep);
        most = math.max(most, (top() - last).abs());
        last = top();
      }
      final way = (last - from).abs();
      expect(way, greaterThan(25), reason: 'the text wraps anew');
      expect(most, lessThan(way / 4));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  }

  for (final direction in TextDirection.values) {
    for (final image in [false, true]) {
      testWidgets('the words of a row stay where they stand while its text '
          'wraps anew and its detail goes under it in editing'
          '${image ? ', beside an image' : ''} (${direction.name})', (
        tester,
      ) async {
        GlassTestWindows.iPhone.apply(tester);
        final editing = ValueNotifier(false);
        addTearDown(editing.dispose);
        var pressed = 0;
        await tester.pumpWidget(
          listHost(
            textScaler: const TextScaler.linear(1.35),
            Directionality(
              textDirection: direction,
              child: ValueListenableBuilder(
                valueListenable: editing,
                builder: (_, on, _) => GlassListEditing<int>(
                  editing: on,
                  child: GlassListSection(
                    ids: const [0, 1],
                    onReorderItem: (_, _) {},
                    children: [
                      GlassListRow(
                        leading: image
                            ? GestureDetector(
                                key: const ValueKey('image'),
                                behavior: HitTestBehavior.opaque,
                                onTap: () => pressed++,
                                child: const SizedBox.square(dimension: 20),
                              )
                            : null,
                        title: GestureDetector(
                          onTap: () => pressed++,
                          child: const Text('Stop 0'),
                        ),
                        subtitle: const Text('far from 0'),
                        detail: const Text('0 km'),
                        accessories: [
                          GlassListAccessory.delete(onPressed: () {}),
                          const GlassListAccessory.reorder(),
                        ],
                      ),
                      const GlassListRow(title: Text('Below')),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.settleMotion();
        double top(String text) => tester.getTopLeft(find.text(text)).dy;
        final (title, subtitle) = (top('Stop 0'), top('far from 0'));
        for (final on in [true, false]) {
          final from = top('Below');
          withSpring(Spring.smooth, () => editing.value = on);
          await tester.pump();
          var last = from;
          var most = 0.0;
          for (var frame = 0; frame < 60; frame++) {
            final reason = 'editing $on, frame $frame';
            expect(top('Stop 0'), moreOrLessEquals(title), reason: reason);
            expect(
              top('far from 0'),
              moreOrLessEquals(subtitle),
              reason: reason,
            );
            most = math.max(most, (top('Below') - last).abs());
            last = top('Below');
            pressed = 0;
            await tester.tap(find.text('Stop 0'));
            expect(pressed, 1, reason: reason);
            if (image) {
              final shown = find.byKey(const ValueKey('image'));
              expect(
                tester.getCenter(shown).dy,
                moreOrLessEquals(
                  tester.getCenter(find.byType(GlassListRow).first).dy,
                  epsilon: 1e-6,
                ),
                reason: reason,
              );
              await tester.tap(shown);
              expect(pressed, 2, reason: reason);
            }
            await tester.pump(glassPumpStep);
          }
          final way = (last - from).abs();
          expect(way, greaterThan(18), reason: 'the row wraps anew');
          expect(most, lessThan(way / 4));
        }
        expect(top('Stop 0'), title);
      });
    }
  }

  testWidgets('a row whose content grows with its room out of editing moves '
      'the rows below at the pace of the change', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final editing = ValueNotifier(true);
    addTearDown(editing.dispose);
    await tester.pumpWidget(
      listHost(
        ValueListenableBuilder(
          valueListenable: editing,
          builder: (_, on, _) => GlassListEditing<int>(
            editing: on,
            child: GlassListSection(
              ids: const [0, 1],
              children: [
                GlassListRow(
                  title: const AspectRatio(aspectRatio: 2, child: SizedBox()),
                  accessories: [GlassListAccessory.delete(onPressed: () {})],
                ),
                const GlassListRow(title: Text('Below')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    double top() => tester.getTopLeft(find.text('Below')).dy;
    final from = top();
    withSpring(Spring.smooth, () => editing.value = false);
    var last = from;
    var most = 0.0;
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(glassPumpStep);
      most = math.max(most, (top() - last).abs());
      last = top();
    }
    expect(tester.binding.hasScheduledFrame, isFalse);
    final way = last - from;
    expect(way, greaterThan(18));
    expect(most, lessThan(way / 4));
  });

  testWidgets('a row on its way out of editing is as tall as its text at once '
      'when that gets larger', (tester) async {
    var editing = true;
    var scale = 1.0;
    late StateSetter set;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return listHost(
            textScaler: TextScaler.linear(scale),
            GlassListEditing(
              editing: editing,
              child: GlassListSection(
                ids: const ['milk'],
                onReorderItem: (_, _) {},
                children: const [
                  GlassListRow(
                    title: Text('Milk cups'),
                    accessories: [GlassListAccessory.reorder()],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    await tester.settleMotion();
    double height() => tester.getSize(find.byType(GlassListRow)).height;
    withSpring(Spring.smooth, () => set(() => editing = false));
    await tester.pumpMotionFrames(4);
    set(() => scale = 3);
    await tester.pumpMotionFrames(1);
    final larger = height();
    await tester.settleMotion();
    expect(larger, height());
  });

  testWidgets('a list that goes back into editing in any frame its marks fade '
      'out in is read throughout', (tester) async {
    final semantics = tester.ensureSemantics();
    final editing = ValueNotifier(false);
    addTearDown(editing.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: editing,
          builder: (context, on, _) => GlassListEditing<int>(
            editing: on,
            child: GlassListSection(
              children: [
                GlassListRow(
                  title: const Text('Note'),
                  onPressed: () {},
                  accessories: [GlassListAccessory.delete(onPressed: () {})],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    Future<void> turn({required bool on, required int frames}) async {
      withSpring(Spring.smooth, () => editing.value = on);
      for (var i = 0; i < frames; i++) {
        await tester.pump(glassPumpStep);
        expect(tester.takeException(), isNull);
      }
    }

    // The row takes no tap while it is edited: other widgets read it as the
    // mark's opacity comes to 0.
    for (var frames = 18; frames < 32; frames++) {
      await turn(on: true, frames: 60);
      expect(
        find.semantics.byLabel('Delete, Note'),
        findsOne,
        reason: '$frames',
      );
      await turn(on: false, frames: frames);
    }
    semantics.dispose();
  });
}

RenderObject _probeOf(WidgetTester tester, String title) {
  RenderObject? node = tester.renderObject(find.text(title));
  while (node != null && '${node.runtimeType}' != '_RenderProbe') {
    node = node.parent;
  }
  return node!;
}

// The indexes the list's semantics give its rows, and the row titles read,
// in the semantics tree's order.
void _expectRead(
  WidgetTester tester, {
  required List<int> indexes,
  required List<String> labels,
}) {
  final readIndexes = <int>[];
  final readLabels = <String>[];
  void visit(SemanticsNode node) {
    if (node.indexInParent case final index?) readIndexes.add(index);
    for (final title in ['One', 'Two', 'Three']) {
      if (node.label.split('\n').contains(title)) readLabels.add(title);
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  expect(readIndexes, indexes);
  expect(readLabels, labels);
}

class const _Content({required final VoidCallback onMade})
    extends StatefulWidget {
  @override
  State<_Content> createState() => _ContentState();
}

class _ContentState() extends State<_Content> {
  @override
  void initState() {
    super.initState();
    widget.onMade();
  }

  @override
  Widget build(BuildContext context) => const Text('One');
}

class const _Kept() extends StatefulWidget {
  @override
  State<_Kept> createState() => _KeptState();
}

class _KeptState() extends State<_Kept> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return const Text('Kept');
  }
}

/// Tells of each layout of its [child].
class const _Laid({
  required final VoidCallback onLaid,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderLaid createRenderObject(BuildContext context) => _RenderLaid(onLaid);
}

class _RenderLaid(final VoidCallback onLaid) extends RenderProxyBox {
  @override
  void performLayout() {
    onLaid();
    super.performLayout();
  }
}
