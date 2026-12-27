import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/swipe_rows.dart';

const _spring = Spring.response(0.4);

class const _Notes({
  required final List<String> notes,
  final bool swipe = false,
  final GlassListRowAnimation animation = GlassListRowAnimation.automatic,
  final bool box = false,
  final Widget? footer,
}) extends StatefulWidget {
  @override
  State<_Notes> createState() => _NotesState();
}

class _NotesState() extends State<_Notes> {
  late List<String> notes = widget.notes;
  final List<String> pressed = [];
  final List<String> actions = [];

  void change(List<String> next) => setState(() => notes = next);

  Widget _row(String note) {
    final row = GlassListRow(
      key: ValueKey(note),
      title: Text(note),
      onPressed: () => pressed.add(note),
    );
    if (!widget.swipe) return row;
    return GlassSwipeActions(
      trailing: [
        GlassSwipeAction(
          title: 'Delete',
          destructive: true,
          onPressed: () {
            actions.add('delete $note');
            withSpring(
              _spring,
              () => change([
                for (final other in notes)
                  if (other != note) other,
              ]),
            );
          },
        ),
        GlassSwipeAction(
          title: 'Flag',
          onPressed: () => actions.add('flag $note'),
        ),
      ],
      child: row,
    );
  }

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: const MediaQueryData(),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: GlassTestScope(
        child: widget.box
            ? ListView(
                children: [
                  GlassListSection(
                    ids: notes,
                    rowAnimation: widget.animation,
                    footer: widget.footer,
                    children: [for (final note in notes) _row(note)],
                  ),
                ],
              )
            : CustomScrollView(
                slivers: [
                  GlassSliverListSection(
                    ids: notes,
                    itemCount: notes.length,
                    rowAnimation: widget.animation,
                    footer: widget.footer,
                    itemBuilder: (context, i) => _row(notes[i]),
                  ),
                ],
              ),
      ),
    ),
  );
}

double _top(WidgetTester tester, String note) =>
    tester.getTopLeft(find.byKey(ValueKey(note))).dy;

double _left(WidgetTester tester, String note) =>
    tester.getTopLeft(find.byKey(ValueKey(note))).dx;

class const _Names({
  required final Map<int, String> names,
  required super.child,
}) extends InheritedWidget {
  static Map<int, String> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Names>()!.names;

  @override
  bool updateShouldNotify(_Names oldWidget) => names != oldWidget.names;
}

void main() {
  testWidgets('a row built again goes on being clipped as it was, and follows '
      'the ends of its card no second time', (tester) async {
    await tester.pumpWidget(const _Notes(notes: ['a', 'b', 'c']));
    final list = tester.state<_NotesState>(find.byType(_Notes));
    List<CustomClipper<RSuperellipse>> clippers() => [
      for (final note in ['a', 'b', 'c'])
        ...tester
            .renderObjectList<RenderClipRSuperellipse>(
              find.ancestor(
                of: find.byKey(ValueKey(note)),
                matching: find.byType(ClipRSuperellipse),
              ),
            )
            .map((clip) => clip.clipper)
            .nonNulls,
    ];
    final before = clippers();
    expect(before, hasLength(3));

    list.change(['a', 'b', 'c']);
    await tester.pump();
    expect(clippers(), [for (final clipper in before) same(clipper)]);
  });

  testWidgets('a row inserted inside withSpring pushes the rows below it '
      'down on a spring', (tester) async {
    await tester.pumpWidget(const _Notes(notes: ['a', 'b', 'c']));
    final list = tester.state<_NotesState>(find.byType(_Notes));
    final b = _top(tester, 'b');
    final pitch = b - _top(tester, 'a');

    withSpring(_spring, () => list.change(['a', 'x', 'b', 'c']));
    await tester.pump(glassPumpStep);
    expect(_top(tester, 'b'), closeTo(b, 1));
    await tester.pumpMotionFrames(6);
    expect(_top(tester, 'b'), greaterThan(b + 1));
    expect(_top(tester, 'b'), lessThan(b + pitch - 1));
    await tester.settleMotion();
    expect(_top(tester, 'b'), closeTo(b + pitch, 0.5));
  });

  testWidgets("rows move on UIKit's table spring, critically damped at "
      '0.3, whatever spring the change came with', (tester) async {
    await tester.pumpWidget(const _Notes(notes: ['a', 'b', 'c']));
    final list = tester.state<_NotesState>(find.byType(_Notes));
    final b = _top(tester, 'b');
    final pitch = b - _top(tester, 'a');
    withSpring(_spring, () => list.change(['a', 'x', 'b', 'c']));
    await tester.pump(glassPumpStep);
    final start = tester.binding.clock.now();
    await tester.pumpMotionFrames(6);
    final t = tester.binding.clock.now().difference(start).inMicroseconds / 1e6;
    const omega = 2 * math.pi / 0.3;
    final expected = b + pitch * (1 - (1 + omega * t) * math.exp(-omega * t));
    expect(_top(tester, 'b'), moreOrLessEquals(expected, epsilon: 2.5));
  });

  testWidgets("an inserted row comes down from one row up, as UIKit's "
      'automatic insert', (tester) async {
    await tester.pumpWidget(const _Notes(notes: ['a', 'b']));
    final list = tester.state<_NotesState>(find.byType(_Notes));
    final a = _top(tester, 'a');
    final b = _top(tester, 'b');
    withSpring(_spring, () => list.change(['a', 'x', 'b']));
    await tester.pump(glassPumpStep);
    await tester.pump(glassPumpStep);
    expect(_top(tester, 'x'), lessThan(b - 1));
    expect(_top(tester, 'x'), greaterThan(a - 1));
    await tester.settleMotion();
    expect(_top(tester, 'x'), closeTo(b, 0.5));
  });

  testWidgets('a box section with ids animates its rows as the sliver '
      'section does: an inserted row comes down, the rows below give way, '
      'a deleted row leaves', (tester) async {
    await tester.pumpWidget(const _Notes(notes: ['a', 'b'], box: true));
    final list = tester.state<_NotesState>(find.byType(_Notes));
    final a = _top(tester, 'a');
    final b = _top(tester, 'b');
    final pitch = b - a;
    withSpring(_spring, () => list.change(['a', 'x', 'b']));
    await tester.pump(glassPumpStep);
    await tester.pump(glassPumpStep);
    expect(_top(tester, 'x'), lessThan(b - 1));
    expect(_top(tester, 'x'), greaterThan(a - 1));
    expect(_top(tester, 'b'), lessThan(b + pitch - 1));
    await tester.settleMotion();
    expect(_top(tester, 'x'), closeTo(b, 0.5));
    expect(_top(tester, 'b'), closeTo(b + pitch, 0.5));
    withSpring(_spring, () => list.change(['a', 'b']));
    await tester.settleMotion();
    expect(find.byKey(const ValueKey('x')), findsNothing);
    expect(_top(tester, 'b'), closeTo(b, 0.5));
  });

  testWidgets('a row deleted with fade fades out where it stands', (
    tester,
  ) async {
    await tester.pumpWidget(
      const _Notes(
        notes: ['a', 'b', 'c'],
        animation: GlassListRowAnimation.fade,
      ),
    );
    final list = tester.state<_NotesState>(find.byType(_Notes));
    final b = _top(tester, 'b');
    withSpring(_spring, () => list.change(['a', 'c']));
    await tester.pumpMotionFrames(4);
    expect(_top(tester, 'b'), closeTo(b, 0.5));
    RenderObject? box = tester.renderObject(find.byKey(const ValueKey('b')));
    int? alpha;
    while (box != null && alpha == null) {
      if (box.debugLayer case final MotionTransitionLayer layer) {
        alpha = layer.alpha;
      }
      box = box.parent;
    }
    expect(alpha, lessThan(255));
    await tester.settleMotion();
    expect(find.text('b'), findsNothing);
  });

  testWidgets('a deleted row stays drawn, unfaded, while the rows below it '
      "slide up over it, as UIKit's automatic delete", (tester) async {
    await tester.pumpWidget(const _Notes(notes: ['a', 'b', 'c']));
    final list = tester.state<_NotesState>(find.byType(_Notes));
    final b = _top(tester, 'b');
    final c = _top(tester, 'c');

    withSpring(_spring, () => list.change(['a', 'c']));
    await tester.pump(glassPumpStep);
    expect(find.text('b'), findsOneWidget);
    expect(_top(tester, 'c'), closeTo(c, 1));
    await tester.pumpMotionFrames(4);
    expect(_top(tester, 'b'), closeTo(b, 0.5));
    expect(_top(tester, 'c'), lessThan(c - 1));
    await tester.settleMotion();
    expect(find.text('b'), findsNothing);
    expect(_top(tester, 'c'), closeTo(b, 0.5));
  });

  testWidgets('a deleted row leaves as it was, and its app is not asked for '
      'it again, whatever its builder read from the context changes', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    var names = {1: 'One', 2: 'Two', 3: 'Three'};
    var scale = 1.0;
    late StateSetter set;
    final asked = <Object>[];
    await tester.pumpWidget(
      GlassTestScope(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: _Names(
                  names: names,
                  child: Builder(
                    builder: (context) {
                      final ids = [..._Names.of(context).keys];
                      return CustomScrollView(
                        slivers: [
                          GlassSliverListSection(
                            ids: ids,
                            itemCount: ids.length,
                            itemBuilder: (context, i) => GlassListRow(
                              title: Text(_Names.of(context)[ids[i]]!),
                            ),
                          ),
                          RawGlassList(
                            ids: ids,
                            itemBuilder: (context, id) {
                              asked.add(id);
                              return Text(
                                '${_Names.of(context)[id]!} at '
                                '${MediaQuery.textScalerOf(context).scale(1)}',
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    withSpring(_spring, () => set(() => names = {1: 'One', 3: 'Three'}));
    asked.clear();
    await tester.pump();
    await tester.pumpMotionFrames(2);
    expect(find.text('Two'), findsOneWidget);
    expect(find.text('Two at 1.0'), findsOneWidget);
    // The text size changes while the row is on its way out.
    set(() => scale = 2);
    await tester.pumpMotionFrames(2);
    expect(find.text('Two'), findsOneWidget);
    expect(find.text('Two at 1.0'), findsOneWidget);
    expect(find.text('Three at 2.0'), findsOneWidget);
    await tester.settleMotion();
    expect(find.text('Two'), findsNothing);
    expect(find.text('Two at 1.0'), findsNothing);
    expect(asked, isNot(contains(2)));
    // The id comes back with other content.
    withSpring(
      _spring,
      () => set(() => names = {1: 'One', 2: 'Again', 3: 'Three'}),
    );
    await tester.settleMotion();
    expect(find.text('Again'), findsOneWidget);
    expect(find.text('Again at 2.0'), findsOneWidget);
  });

  testWidgets('a swipe opens the trailing actions; a tap on an action '
      'performs it and closes the row', (tester) async {
    await tester.pumpWidget(const _Notes(notes: ['a', 'b'], swipe: true));
    final list = tester.state<_NotesState>(find.byType(_Notes));
    final left = _left(tester, 'a');
    expect(find.text('Delete'), findsNothing);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('a'))),
    );
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(-12, 0));
      await tester.pump(glassPumpStep);
    }
    // The row comes up with a finger that rests.
    await tester.pump(swipeCatchUp);
    expect(_left(tester, 'a'), lessThan(left - 80));
    await gesture.up();
    await tester.settleMotion();
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Flag'), findsOneWidget);
    final open = _left(tester, 'a');
    expect(open, lessThan(left - 150));

    await tester.tap(find.text('Flag'));
    await tester.settleMotion();
    expect(list.actions, ['flag a']);
    expect(list.pressed, isEmpty);
    expect(_left(tester, 'a'), closeTo(left, 0.5));
  });

  testWidgets('a tap on an open row closes it without pressing it', (
    tester,
  ) async {
    await tester.pumpWidget(const _Notes(notes: ['a', 'b'], swipe: true));
    final list = tester.state<_NotesState>(find.byType(_Notes));
    final left = _left(tester, 'a');
    await tester.drag(
      find.byKey(const ValueKey('a')),
      const Offset(-200, 0),
      touchSlopX: 0,
    );
    await tester.settleMotion();
    expect(_left(tester, 'a'), lessThan(left - 100));

    final top = tester.getTopLeft(find.byType(GlassSwipeActions).first).dy;
    await tester.tapAt(Offset(left + 30, top + 20));
    await tester.settleMotion();
    expect(_left(tester, 'a'), closeTo(left, 0.5));
    expect(list.pressed, isEmpty);
  });

  testWidgets('a full swipe performs the first action, which deletes the '
      'row', (tester) async {
    await tester.pumpWidget(const _Notes(notes: ['a', 'b'], swipe: true));
    final list = tester.state<_NotesState>(find.byType(_Notes));
    final a = _top(tester, 'a');
    final width = tester.getSize(find.byKey(const ValueKey('a'))).width;
    await tester.drag(
      find.byKey(const ValueKey('a')),
      Offset(-width, 0),
      touchSlopX: 0,
    );
    await tester.settleMotion();
    expect(list.actions, ['delete a']);
    expect(find.text('a'), findsNothing);
    expect(_top(tester, 'b'), closeTo(a, 0.5));
  });

  testWidgets('one row of a list is open at a time', (tester) async {
    await tester.pumpWidget(const _Notes(notes: ['a', 'b'], swipe: true));
    final left = _left(tester, 'a');
    await tester.drag(
      find.byKey(const ValueKey('a')),
      const Offset(-200, 0),
      touchSlopX: 0,
    );
    await tester.settleMotion();
    await tester.drag(
      find.byKey(const ValueKey('b')),
      const Offset(-200, 0),
      touchSlopX: 0,
    );
    await tester.settleMotion();
    expect(_left(tester, 'a'), closeTo(left, 0.5));
    expect(_left(tester, 'b'), lessThan(left - 100));
  });

  testWidgets('accessibility offers the actions as custom actions', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(const _Notes(notes: ['a'], swipe: true));
    final list = tester.state<_NotesState>(find.byType(_Notes));
    final node = tester.getSemantics(find.text('a'));
    final data = node.getSemanticsData();
    expect(data.customSemanticsActionIds, hasLength(2));
    final flag = CustomSemanticsAction.getIdentifier(
      const CustomSemanticsAction(label: 'Flag'),
    );
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(
        type: SemanticsAction.customAction,
        viewId: tester.view.viewId,
        nodeId: node.id,
        arguments: flag,
      ),
    );
    expect(list.actions, ['flag a']);
    semantics.dispose();
  });

  int? alphaOf(WidgetTester tester, String note) {
    RenderObject? box = tester.renderObject(find.byKey(ValueKey(note)));
    while (box != null) {
      if (box.debugLayer case final MotionTransitionLayer layer) {
        return layer.alpha;
      }
      box = box.parent;
    }
    return null;
  }

  int paintIndex(WidgetTester tester, String note) {
    RenderObject? box = tester.renderObject(find.byKey(ValueKey(note)));
    while (box != null && box.debugLayer is! MotionTransitionLayer) {
      box = box.parent;
    }
    final layer = box!.debugLayer!;
    var index = 0;
    var sibling = layer.parent!.firstChild;
    while (sibling != null && !identical(sibling, layer)) {
      index++;
      sibling = sibling.nextSibling;
    }
    return index;
  }

  testWidgets('an inserted row slides out from under the row above it', (
    tester,
  ) async {
    await tester.pumpWidget(const _Notes(notes: ['a', 'b']));
    final list = tester.state<_NotesState>(find.byType(_Notes));
    withSpring(_spring, () => list.change(['a', 'x', 'b']));
    await tester.pump(glassPumpStep);
    await tester.pump(glassPumpStep);
    expect(paintIndex(tester, 'x'), lessThan(paintIndex(tester, 'a')));
    await tester.settleMotion();
    expect(paintIndex(tester, 'x'), greaterThan(paintIndex(tester, 'a')));
  });

  for (final box in [false, true]) {
    for (final (what, from, to) in const [
      ('one at the end', ['a', 'b'], ['a', 'b', 'x']),
      ('two at the end', ['a', 'b'], ['a', 'b', 'x', 'y']),
      ('more than there were', ['a'], ['a', 'x', 'y', 'z', 'w']),
      ('some at the end, one above', ['a', 'b'], ['a', 'v', 'b', 'x', 'y']),
      ('several in the middle', ['a', 'b'], ['a', 'x', 'y', 'z', 'b']),
      ('several in place of the last', ['a', 'b'], ['a', 'x', 'y', 'z']),
      ('several into none', <String>[], ['x', 'y', 'z']),
    ]) {
      testWidgets('the footer of a ${box ? 'box' : 'sliver'} section stays '
          'right under its last row as rows come: $what', (tester) async {
        await tester.pumpWidget(
          _Notes(notes: from, box: box, footer: const Text('Footer')),
        );
        await tester.pump();
        final list = tester.state<_NotesState>(find.byType(_Notes));
        double footer() => tester.getTopLeft(find.text('Footer')).dy;
        final keys = {...from, ...to}.map(ValueKey.new);
        // Null while every row is still above the section's start.
        double? last() => keys
            .where((key) => find.byKey(key).evaluate().isNotEmpty)
            .map((key) => tester.getRect(find.byKey(key)).bottom)
            .fold(null, (a, b) => a == null ? b : math.max(a, b));
        final was = footer();
        withSpring(_spring, () => list.change(to));
        await tester.pump();
        expect(footer(), moreOrLessEquals(was, epsilon: 0.01));
        final gaps = <double>[];
        while (tester.binding.hasScheduledFrame) {
          if (last() case final last?) gaps.add(footer() - last);
          await tester.pump(glassPumpStep);
        }
        gaps.add(footer() - last()!);
        expect(gaps.length, greaterThan(20));
        expect(footer(), greaterThan(was));
        for (final (i, gap) in gaps.indexed) {
          expect(gap, moreOrLessEquals(gaps.last, epsilon: 0.05), reason: '$i');
        }
      });
    }
  }

  testWidgets('a section scrolled to its end whose rows leave until it is '
      'shorter than the view goes back to its start on their spring', (
    tester,
  ) async {
    final notes = [for (var i = 0; i < 16; i++) 'note $i'];
    await tester.pumpWidget(
      _Notes(notes: notes, footer: const Text('Footer')),
    );
    final scroll = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pump();
    final list = tester.state<_NotesState>(find.byType(_Notes));
    withSpring(_spring, () => list.change([...notes.take(7), notes.last]));
    await tester.pump(glassPumpStep);
    double last() => tester.getBottomLeft(find.byKey(ValueKey(notes.last))).dy;
    final gap = tester.getTopLeft(find.text('Footer')).dy - last();
    final (from, way) = (last(), scroll.pixels);
    expect(way, greaterThan(100));
    final lasts = <double>[];
    final lefts = <double>[];
    while (tester.binding.hasScheduledFrame) {
      await tester.pump(glassPumpStep);
      lasts.add(last());
      lefts.add(scroll.pixels / way);
      expect(
        tester.getTopLeft(find.text('Footer')).dy - last(),
        moreOrLessEquals(gap, epsilon: 0.05),
      );
    }
    expect(lefts.length, greaterThan(20));
    expect(lefts.last, 0);
    for (final (i, left) in lefts.indexed) {
      expect(
        lasts[i],
        moreOrLessEquals(lasts.last + (from - lasts.last) * left, epsilon: 0.2),
        reason: 'frame $i',
      );
    }
    // On the way in every frame of it, and not there at once.
    expect(lefts.take(12).toSet(), hasLength(12));
    expect(lefts[5], inExclusiveRange(0.1, 0.9));
  });

  testWidgets('a deleted last row slides up under the row above it with the '
      'end of the list, as opaque as it was', (tester) async {
    await tester.pumpWidget(const _Notes(notes: ['a', 'b', 'c']));
    final list = tester.state<_NotesState>(find.byType(_Notes));
    final height = tester.getSize(find.byKey(const ValueKey('c'))).height;
    double top(String note) => tester.getTopLeft(find.byKey(ValueKey(note))).dy;
    final from = top('c');
    withSpring(_spring, () => list.change(['a', 'b']));
    await tester.pumpMotionFrames(4);
    expect(alphaOf(tester, 'c'), anyOf(isNull, 255));
    expect(top('c'), inExclusiveRange(from - height, from));
    expect(paintIndex(tester, 'c'), lessThan(paintIndex(tester, 'b')));
    var last = top('c');
    for (var i = 0; i < 60 && find.text('c').evaluate().isNotEmpty; i++) {
      last = top('c');
      await tester.pump(glassPumpStep);
    }
    expect(last, moreOrLessEquals(from - height, epsilon: 0.5));
    expect(find.text('c'), findsNothing);
  });

  testWidgets('rows deleted out of the middle go up under the rows that stay, '
      'not over them', (tester) async {
    await tester.pumpWidget(
      const _Notes(notes: ['a', 'b', 'c', 'd', 'e']),
    );
    final list = tester.state<_NotesState>(find.byType(_Notes));
    final kept = tester.getRect(find.byKey(const ValueKey('a')));
    withSpring(_spring, () => list.change(['a', 'e']));
    var met = 0;
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(glassPumpStep);
      for (final note in ['b', 'c', 'd']) {
        final row = find.byKey(ValueKey(note));
        if (row.evaluate().isEmpty) continue;
        if (tester.getRect(row).top > kept.bottom - 1) continue;
        met++;
        expect(paintIndex(tester, note), lessThan(paintIndex(tester, 'a')));
      }
    }
    expect(met, greaterThan(5));
  });

  for (final (deleted, left) in const [
    ('the last two', ['a', 'b']),
    ('the last and one above', ['b', 'c']),
    ('all but the last', ['d']),
    ('all but the first', ['a']),
  ]) {
    testWidgets('rows deleted at once, $deleted, never show past the end of '
        'the list', (tester) async {
      const notes = ['a', 'b', 'c', 'd'];
      await tester.pumpWidget(const _Notes(notes: notes));
      final list = tester.state<_NotesState>(find.byType(_Notes));
      final height = tester.getSize(find.byKey(const ValueKey('a'))).height;
      final start = tester.getTopLeft(find.byKey(const ValueKey('a'))).dy;
      withSpring(_spring, () => list.change(left));
      var end = double.infinity;
      for (var i = 0; i < 60; i++) {
        await tester.pump(glassPumpStep);
        final shown = [
          for (final note in notes)
            if (find.byKey(ValueKey(note)).evaluate().isNotEmpty)
              tester.getRect(find.byKey(ValueKey(note))).bottom,
        ];
        if (shown.isEmpty) break;
        final bottom = shown.reduce(math.max);
        expect(bottom, lessThanOrEqualTo(end + 0.01));
        end = bottom;
      }
      expect(end, moreOrLessEquals(start + left.length * height, epsilon: 0.5));
    });
  }
}
