// Rows that are dragged between the sections of a list: the data, the card
// around the gap in every frame, and what else a row can do.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag.dart'
    show MotionDragScopeInternal;
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass/src/motion_laws/list_row_animation.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Three sections that take each other's rows, the last one empty.
class const _Lists({
  final bool box = false,
  final GlassListLayout layout = GlassListLayout.insetGrouped,
  final Widget Function(String item)? row,
  final Widget? above,
}) extends StatefulWidget {
  @override
  State<_Lists> createState() => _ListsState();
}

class _ListsState() extends State<_Lists> {
  Map<String, List<String>> lists = {
    'One': ['a0', 'a1', 'a2', 'a3'],
    'Two': ['b0', 'b1', 'b2'],
    'Three': [],
  };
  final Map<String, int> builds = {};

  GlassListDrag<String> _drag(String name) => GlassListDrag<String>(
    semanticLabel: name,
    onDrop: (drop) => setState(() {
      lists = {
        for (final MapEntry(:key, :value) in lists.entries)
          key: key == name ? drop.into(value) : drop.outOf(value),
      };
    }),
  );

  void _reorder(String name, int from, int to) => setState(() {
    final list = [...lists[name]!];
    list.insert(to, list.removeAt(from));
    lists = {...lists, name: list};
  });

  Widget _row(String item) => Builder(
    builder: (context) {
      builds.update(item, (n) => n + 1, ifAbsent: () => 1);
      return widget.row?.call(item) ??
          GlassListRow(title: Text(item), onPressed: () {});
    },
  );

  @override
  Widget build(BuildContext context) => GlassListBackground(
    child: widget.box
        ? ListView(
            children: [
              ?widget.above,
              for (final MapEntry(:key, :value) in lists.entries)
                GlassListSection(
                  layout: widget.layout,
                  header: Text(key),
                  ids: value,
                  drag: _drag(key),
                  children: [for (final item in value) _row(item)],
                ),
            ],
          )
        : CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: widget.above),
              for (final MapEntry(:key, :value) in lists.entries)
                GlassSliverListSection(
                  layout: widget.layout,
                  header: Text(key),
                  ids: value,
                  itemCount: value.length,
                  itemBuilder: (context, i) => _row(value[i]),
                  onReorderItem: (from, to) => _reorder(key, from, to),
                  drag: _drag(key),
                ),
            ],
          ),
  );
}

const _none = SizedBox.shrink();

void main() {
  DragSession? held(WidgetTester tester) => DragPlaces.of(tester.view).held;

  Future<void> show(WidgetTester tester, Widget lists) async {
    tester.view
      ..physicalSize = const Size(402, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(child: GlassTestApp(home: lists)),
    );
    await tester.settleMotion();
  }

  Future<_ListsState> open(WidgetTester tester, Widget lists) async {
    await show(tester, lists);
    return tester.state(find.byType(_Lists));
  }

  Future<ByteData> pixels(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary).first,
    );
    late ByteData data;
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      data = (await image.toByteData())!;
      image.dispose();
    });
    return data;
  }

  test('a section tells the inspector that its rows are dragged', () {
    final drag = GlassListDrag<String>(onDrop: (_) {});
    for (final section in [
      GlassListSection(
        ids: const ['a'],
        drag: drag,
        children: const [_none],
      ),
      GlassSliverListSection(
        ids: const ['a'],
        drag: drag,
        itemCount: 1,
        itemBuilder: (_, _) => _none,
      ),
    ]) {
      expect(
        section.toDiagnosticsNode().getProperties().map(
          (each) => each.name,
        ),
        contains('drag'),
      );
    }
  });

  testWidgets(
    'a drag says the same in the look of the motion library and in the '
    "glass one's English",
    (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        GlassTestApp(
          home: Builder(
            builder: (at) {
              context = at;
              return _none;
            },
          ),
        ),
      );
      final glass = MotionDragScopeInternal.lookOf(context);
      expect(glass.runtimeType, isNot(MotionDragLook));
      List<String?> said(MotionDragLook look) => [
        look.moveUp(context),
        look.moveDown(context),
        for (final operation in MotionDragOperation.values) ...[
          look.sendTo(context, 'Done', operation),
          for (final news in MotionDragNews.values)
            for (final place in [null, 'Done'])
              // A thing is somewhere once it is over a place or in it.
              for (final at in [
                null,
                if (news == .over || news == .dropped) 2,
              ])
                look.tell(
                  context,
                  news,
                  operation: operation,
                  place: place,
                  at: at,
                  of: at == null ? null : 5,
                ),
        ],
      ];
      expect(said(glass), said(const MotionDragLook()));
    },
  );

  for (final box in [false, true]) {
    for (final layout in GlassListLayout.values) {
      testWidgets('a row goes from one section into another without a jump, '
          '${layout.name}${box ? ' in a box' : ''}', (tester) async {
        final state = await open(tester, _Lists(box: box, layout: layout));
        final probe = GlassContinuityProbe(tester)
          // The platter that fades in under a row as opaque as itself.
          ..cuts = (jump) => jump.toString().contains('_Platter');
        await probe.pump(3);
        final from = tester.getCenter(find.text('a3'));
        final to = tester.getCenter(find.text('b1'));
        final finger = await tester.startGesture(from);
        await probe.pump(40);
        for (var i = 1; i <= 30; i++) {
          await finger.moveTo(Offset.lerp(from, to, i / 30)!);
          await tester.pump(glassPumpStep);
          probe.sample(driven: (to - from).distance / 30);
        }
        await probe.pump(30);
        await finger.up();
        await probe.pump(70);
        await tester.settleMotion();
        expect(probe.takeJumps(), isEmpty);
        expect(state.lists, {
          'One': ['a0', 'a1', 'a2'],
          'Two': ['b0', 'b1', 'a3', 'b2'],
          'Three': <String>[],
        });
        await tester.dragGlassItem(
          find.text('a0'),
          onto: find.text('Three'),
          at: const Alignment(0, 2),
        );
        expect(state.lists['Three'], ['a0']);
        expect(tester.binding.hasScheduledFrame, isFalse);
      });
    }
  }

  testWidgets('the card has no hole in any frame, and ends where its rows do', (
    tester,
  ) async {
    await open(tester, const _Lists());
    final page = (await pixels(tester)).getUint32(4 * 402 * 100 + 4 * 4);
    final from = tester.getCenter(find.text('a1'));
    final finger = await tester.startGesture(from);
    await tester.pumpMotionFrames(36);
    // Aside, so that the hand leaves the cards' far side free to look at.
    const aside = Offset(-250, 0);
    Future<void> look(String at) async {
      final data = await pixels(tester);
      bool isPage(double x, double y) =>
          data.getUint32(4 * (402 * y.round() + x.round())) == page;
      // Down the middle of the cards' last 60 points: page, card, page, card,
      // page, whatever the rows do.
      var changes = 0;
      var last = true;
      for (var y = 60; y < 560; y++) {
        final now = isPage(330, y.toDouble());
        if (now != last) changes++;
        last = now;
      }
      expect(changes, 4, reason: at);
    }

    for (var i = 1; i <= 40; i++) {
      await finger.moveTo(
        from + Offset(aside.dx * (i / 6).clamp(0, 1), i > 6 ? (i - 6) * 7 : 0),
      );
      await tester.pump(glassPumpStep);
      await look('carried, frame $i');
    }
    await finger.up();
    for (var i = 0; i < 40; i++) {
      await tester.pump(glassPumpStep);
      if (i > 24) await look('landing, frame $i');
    }
    await tester.settleMotion();
    await look('at rest');
  });

  testWidgets('a card that a drag parted is whole again once all has landed', (
    tester,
  ) async {
    await open(tester, const _Lists());
    List<String> cards() => [
      for (final draw in (GlassContinuityProbe(tester)..sample()).drawn)
        if (draw.contains('_SliverCardFill')) draw,
    ];
    expect(cards(), isEmpty);
    final finger = await tester.liftGlassItem(find.text('a1'));
    await tester.pumpMotionFrames(20);
    await finger.moveTo(tester.getCenter(find.text('b1')));
    await tester.pumpMotionFrames(60);
    expect(cards(), isNotEmpty);
    await finger.up();
    await tester.settleMotion();
    expect(cards(), isEmpty);
  });

  testWidgets('a gap that moves builds the rows whose place it changes, and '
      'none again', (tester) async {
    final state = await open(tester, const _Lists());
    final finger = await tester.liftGlassItem(find.text('a0'));
    await tester.pumpMotionFrames(10);
    state.builds.clear();
    for (var i = 0; i < 40; i++) {
      await finger.moveBy(const Offset(0, 9));
      await tester.pump(glassPumpStep);
    }
    expect(state.builds, isEmpty);
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets('what shows stays in its place as a group is lifted that goes on '
      'above the view', (tester) async {
    final items = [for (var i = 0; i < 400; i++) i];
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await show(
      tester,
      CustomScrollView(
        controller: controller,
        slivers: [
          GlassSliverListSection(
            ids: items,
            itemCount: items.length,
            itemBuilder: (context, i) => GlassListRow(title: Text('Row $i')),
            drag: GlassListDrag<int>(
              carries: (item) => [for (var i = 0; i < 20; i++) i, item],
              onDrop: (_) {},
            ),
          ),
        ],
      ),
    );
    controller.jumpTo(5000);
    await tester.settleMotion();
    final first = items.firstWhere(
      (i) =>
          find.text('Row $i').evaluate().isNotEmpty &&
          tester.getTopLeft(find.text('Row $i')).dy > 200,
    );
    List<double> tops() => [
      for (final i in [first - 1, first + 1, first + 4])
        tester.getTopLeft(find.text('Row $i')).dy,
    ];
    final before = tops();
    final mouse = await tester.startGesture(
      tester.getCenter(find.text('Row $first')),
      kind: PointerDeviceKind.mouse,
    );
    await mouse.moveBy(const Offset(0, 6));
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(glassPumpStep);
      expect(tops(), before, reason: 'frame $frame');
    }
    expect(held(tester)?.items, hasLength(21));
    await mouse.cancel();
    await tester.settleMotion();
    expect(tops(), before);
    expect(controller.offset, 5000);
  });

  testWidgets('a group that includes rows above the view lands where the gap '
      'is, in the order of the list, and what shows stays', (tester) async {
    var items = [for (var i = 0; i < 100; i++) i];
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await show(
      tester,
      StatefulBuilder(
        builder: (context, setState) => CustomScrollView(
          controller: controller,
          slivers: [
            GlassSliverListSection(
              ids: items,
              itemCount: items.length,
              itemBuilder: (context, i) =>
                  GlassListRow(title: Text('Row ${items[i]}')),
              drag: GlassListDrag<int>(
                // One far above the view, two the list keeps ready there, and
                // two that show, as a set of what was clicked has them.
                carries: (_) => [43, 41, 34, 33, 3],
                onDrop: (drop) => setState(() => items = drop.into(items)),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Row 40'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.settleMotion();
    await Scrollable.ensureVisible(
      tester.element(find.text('Row 40')),
      alignment: 0.3,
    );
    await tester.settleMotion();
    expect(
      tester.getTopLeft(find.text('Row 34', skipOffstage: false)).dy,
      lessThan(0),
    );
    double top(int i) => tester.getTopLeft(find.text('Row $i')).dy;
    final before = {for (var i = 36; i < 41; i++) i: top(i)};
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Row 41')),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(0, 6));
    void expectStill(String when) {
      for (final MapEntry(:key, :value) in before.entries) {
        expect(top(key), moreOrLessEquals(value, epsilon: 0.01), reason: when);
      }
    }

    for (var frame = 0; frame < 40; frame++) {
      await tester.pump(glassPumpStep);
      expectStill('lifted, frame $frame');
    }
    expect(held(tester)!.items, [3, 33, 34, 41, 43]);
    // Past the row 44, which stands where the row 42 stood and went up.
    await gesture.moveTo(tester.getCenter(find.text('Row 44')));
    for (var frame = 0; frame < 40; frame++) {
      await tester.pump(glassPumpStep);
      expectStill('held, frame $frame');
    }
    await gesture.up();
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(glassPumpStep);
      expectStill('dropped, frame $frame');
    }
    await tester.settleMotion();
    final at = items.indexOf(3);
    expect(at, inInclusiveRange(38, 40));
    expect(items.sublist(at, at + 5), [3, 33, 34, 41, 43]);
    for (final i in [3, 33, 34, 41, 43]) {
      expect(top(i), inInclusiveRange(before[40]!, 800), reason: 'row $i');
    }
  });

  testWidgets('a row that lands goes on to its place as another comes in above '
      'it in the very frames that end its flight', (tester) async {
    final landing = <bool>{};
    for (var frames = 24; frames < 40; frames++) {
      var rows = [for (var i = 0; i < 40; i++) 'a$i'];
      late StateSetter set;
      await show(
        tester,
        StatefulBuilder(
          key: ValueKey(frames),
          builder: (context, setState) {
            set = setState;
            return CustomScrollView(
              slivers: [
                GlassSliverListSection(
                  ids: rows,
                  itemCount: rows.length,
                  itemBuilder: (context, i) =>
                      GlassListRow(title: Text(rows[i])),
                  drag: GlassListDrag<String>(
                    onDrop: (drop) => setState(() => rows = drop.into(rows)),
                  ),
                ),
              ],
            );
          },
        ),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.text('a2')),
      );
      await tester.pumpMotionFrames(40);
      await finger.moveBy(const Offset(0, -150));
      await tester.pumpMotionFrames(40);
      await finger.up();
      await tester.pumpMotionFrames(frames);
      landing.add(DragPlaces.of(tester.view).landing.isNotEmpty);

      double middle() => tester.getCenter(find.text('a2').last).dy;
      var last = middle();
      withSpring(Spring.snappy, () => set(() => rows = ['new', ...rows]));
      for (var i = 0; i < 30; i++) {
        await tester.pump(glassPumpStep);
        expect(
          middle(),
          closeTo(last, 12),
          reason: 'frame $i of a row that comes $frames frames after the drop',
        );
        last = middle();
      }
      expect(rows.take(3), ['new', 'a2', 'a0']);
    }
    expect(landing, {true, false});
  });

  testWidgets('a group of thousands is lifted and dropped with the rows in '
      'view alone built', (tester) async {
    var items = [for (var i = 0; i < 3000; i++) i];
    final built = <int>{};
    final drops = <MotionDrop<int>>[];
    tester.view
      ..physicalSize = const Size(402, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GlassTestApp(
        home: StatefulBuilder(
          builder: (context, setState) => CustomScrollView(
            scrollCacheExtent: const ScrollCacheExtent.pixels(250),
            slivers: [
              GlassSliverListSection(
                ids: items,
                itemCount: items.length,
                itemBuilder: (context, i) {
                  built.add(items[i]);
                  return GlassListRow(title: Text('Row ${items[i]}'));
                },
                drag: GlassListDrag<int>(
                  // All but the first two.
                  carries: (item) => items.skip(2).toList(),
                  onDrop: (drop) => setState(() {
                    drops.add(drop);
                    items = drop.into(items);
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Row 2')),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(0, 10));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.text('Row 0')));
    await tester.settleMotion();
    expect(built, hasLength(lessThan(60)), reason: 'in the hand');
    await gesture.up();
    await tester.settleMotion();
    expect(drops.single.items, hasLength(2998));
    expect(items.take(2), [2, 3]);
    expect(items.skip(2998), [0, 1]);
    expect(built, hasLength(lessThan(60)), reason: 'dropped');

    // Let go where they lay, nothing is dropped, and all are back.
    final back = await tester.startGesture(
      tester.getCenter(find.text('Row 4')),
      kind: PointerDeviceKind.mouse,
    );
    await back.moveBy(const Offset(0, 6));
    await tester.settleMotion();
    await back.cancel();
    await tester.settleMotion();
    expect(drops, hasLength(1));
    expect(find.text('Row 6'), findsOneWidget);
    expect(built, hasLength(lessThan(60)), reason: 'put back');
  });

  testWidgets('what comes from elsewhere finds a gap as tall as it is, and a '
      'thing of another type none', (tester) async {
    final state = await open(
      tester,
      const _Lists(
        above: Row(
          children: [
            MotionDragSource<String>(
              item: 'new',
              child: SizedBox(width: 90, height: 80, child: Text('new')),
            ),
            MotionDragSource<int>(
              item: 7,
              child: SizedBox(width: 90, height: 80, child: Text('seven')),
            ),
          ],
        ),
      ),
    );
    final row = tester.getCenter(find.text('a2'));
    for (final (name, opens) in [('seven', 0.0), ('new', 80.0)]) {
      final before = tester.getCenter(find.text('a3')).dy;
      final finger = await tester.liftGlassItem(find.text(name));
      await finger.moveTo(row - const Offset(0, 10));
      await tester.pumpMotionFrames(60);
      expect(
        tester.getCenter(find.text('a3')).dy - before,
        opens,
        reason: name,
      );
      await finger.up();
      await tester.settleMotion();
    }
    expect(state.lists['One'], hasLength(5));
    expect(state.lists['One'], contains('new'));
  });

  testWidgets('a handle still reorders its section in editing', (
    tester,
  ) async {
    final state = await open(
      tester,
      GlassListEditing(
        editing: true,
        child: _Lists(
          row: (item) => GlassListRow(
            title: Text(item),
            accessories: const [GlassListAccessory.reorder()],
          ),
        ),
      ),
    );
    final grip = tester.getCenter(find.byType(RawGlassReorderHandle).first);
    final finger = await tester.startGesture(grip);
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(0, 6));
      await tester.pump(glassPumpStep);
    }
    expect(held(tester), isNull);
    await finger.up();
    await tester.settleMotion();
    expect(state.lists['One'], ['a1', 'a2', 'a0', 'a3']);
  });

  testWidgets('a row with a menu and swipe actions is lifted, swiped and '
      'opened', (tester) async {
    final state = await open(
      tester,
      GlassListContextMenu<String>(
        menuBuilder: (context, ids) => [
          GlassMenuItem(title: 'Copy', onPressed: () {}),
        ],
        child: _Lists(
          row: (item) => GlassSwipeActions(
            trailing: [GlassSwipeAction(title: 'Delete', onPressed: () {})],
            child: GlassListRow(title: Text(item), onPressed: () {}),
          ),
        ),
      ),
    );
    final finger = await tester.startGesture(
      tester.getCenter(find.text('a0')),
    );
    await tester.pumpMotionFrames(80);
    expect(find.text('Copy'), findsOneWidget);
    final to = tester.getCenter(find.text('b0'));
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(0, -10));
      await tester.pump(glassPumpStep);
    }
    expect(held(tester)?.lead.value, 'a0');
    await finger.moveTo(to);
    await tester.pumpMotionFrames(40);
    await finger.up();
    await tester.settleMotion();
    expect(state.lists['Two'], contains('a0'));
    await tester.swipeGlassRow(find.text('a1'));
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('a row swiped open closes in the hand', (tester) async {
    final state = await open(
      tester,
      _Lists(
        row: (item) => GlassSwipeActions(
          trailing: [GlassSwipeAction(title: 'Delete', onPressed: () {})],
          child: GlassListRow(title: Text(item), onPressed: () {}),
        ),
      ),
    );
    final home = tester.getTopLeft(find.text('a1')).dx;
    await tester.swipeGlassRow(find.text('a1'));
    expect(tester.getTopLeft(find.text('a1')).dx, lessThan(home));
    final mouse = await tester.startGesture(
      Offset(200, tester.getCenter(find.text('a1')).dy),
      kind: PointerDeviceKind.mouse,
    );
    await mouse.moveBy(const Offset(0, 10));
    await tester.settleMotion();
    expect(held(tester)?.lead.value, 'a1');
    expect(find.text('Delete'), findsNothing);
    await mouse.moveTo(tester.getCenter(find.text('b1')));
    await tester.settleMotion();
    await mouse.up();
    await tester.settleMotion();
    expect(state.lists['Two'], contains('a1'));
    expect(tester.getTopLeft(find.text('a1')).dx, home);
  });

  testWidgets('a carried row takes the room larger text needs', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(
      tester,
      _Lists(
        row: (item) => GlassListRow(
          title: Text(item),
          subtitle: const Text('Something longer about it, on two lines'),
          onPressed: () {},
        ),
      ),
    );
    final mouse = await tester.startGesture(
      Offset(200, tester.getCenter(find.text('a1')).dy),
      kind: PointerDeviceKind.mouse,
    );
    await mouse.moveBy(const Offset(0, 10));
    await tester.settleMotion();
    expect(held(tester)?.lead.value, 'a1');
    double tall() => tester
        .getSize(
          find.ancestor(
            of: find.text('a1'),
            matching: find.byType(GlassListRow),
          ),
        )
        .height;
    final small = tall();
    await mouse.moveTo(tester.getCenter(find.text('b1')));
    await tester.settleMotion();
    // It overflowed the size it was lifted at.
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await tester.settleMotion();
    expect(tall(), greaterThan(small * 1.3));
    await mouse.up();
    await tester.settleMotion();
  });

  test('rows give way to a drag on the spring they do to a reorder', () {
    expect(DragSprings.giveWay, ListRowPlannerInternal.tableSpring);
  });

  for (var seed = 0; seed < 6; seed++) {
    // UIKit's reorder waits a little longer to pass a row taller than the held
    // one, which was measured there and not for a drag.
    testWidgets(
      'a drag and a reorder open the gap at the same place among rows '
      'no taller than the held one ($seed)',
      (tester) async {
        final random = math.Random(seed);
        final ids = [for (var i = 0; i < 9; i++) '$i'];
        final held = ids[random.nextInt(ids.length)];
        final heights = {
          for (final id in ids)
            id: id == held ? 80.0 : 30.0 + random.nextInt(50),
        };
        // Where the held row stands with the finger at each of [ways].
        Future<List<int>> places(
          List<double> ways, {
          required bool drags,
        }) async {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            GlassTestApp(
              home: Align(
                alignment: Alignment.topCenter,
                child: CustomScrollView(
                  slivers: [
                    RawGlassList(
                      ids: ids,
                      onReorderItem: (_, _) {},
                      drag: drags
                          ? GlassListDrag<String>(onDrop: (_) {})
                          : null,
                      itemBuilder: (context, id) {
                        final row = SizedBox(
                          height: heights[id],
                          child: Text(
                            '$id at ${RawGlassList.positionOf(context)}',
                          ),
                        );
                        return drags ? row : RawGlassReorderHandle(child: row);
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.settleMotion();
          final row = find.textContaining('$held at', skipOffstage: false);
          var top = 0.0;
          for (final id in ids.takeWhile((id) => id != held)) {
            top += heights[id]!;
          }
          final from = Offset(200, top + heights[held]! / 2);
          final finger = await tester.startGesture(from);
          await tester.pumpMotionFrames(40);
          final found = <int>[];
          for (final by in ways) {
            await finger.moveTo(Offset(200, by));
            await tester.pumpMotionFrames(40);
            found.add(
              int.parse(tester.widget<Text>(row).data!.split(' at ').last),
            );
          }
          await finger.up();
          await tester.settleMotion();
          return found;
        }

        final ways = [
          for (var i = 0; i < 14; i++) 20 + random.nextDouble() * 500,
        ];
        expect(
          await places(ways, drags: true),
          await places(ways, drags: false),
          reason: '$held of $heights by $ways',
        );
      },
    );
  }
}
