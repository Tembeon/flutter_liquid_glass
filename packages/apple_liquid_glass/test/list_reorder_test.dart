import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';
import 'support/windows.dart';

class const _List({
  final bool editing = true,
  final bool reorders = true,
  final bool grips = true,
  final int count = 4,
  final bool deletes = false,
  final bool menus = false,
  final bool box = false,
  final GlassListSelectionController<String>? selection,
}) extends StatefulWidget {
  @override
  State<_List> createState() => _ListState();
}

class _ListState() extends State<_List> {
  late List<String> ids = widget.count == 4
      ? ['One', 'Two', 'Three', 'Four']
      : [for (var i = 0; i < widget.count; i++) 'Row $i'];
  final List<(int, int)> moves = [];
  final List<String> deleted = [];

  void reorder(int from, int to) {
    moves.add((from, to));
    setState(() => ids.insert(to, ids.removeAt(from)));
  }

  @override
  Widget build(BuildContext context) {
    Widget row(BuildContext context, int i) => GlassListRow(
      key: ValueKey(ids[i]),
      title: Text(ids[i]),
      detail: const Text('94'),
      id: ids[i],
      accessories: [
        if (widget.deletes)
          GlassListAccessory.delete(onPressed: () => deleted.add(ids[i])),
        GlassListAccessory.reorder(hidden: !widget.grips),
      ],
    );
    Widget list = GlassListEditing(
      editing: widget.editing,
      selection: widget.selection,
      child: widget.box
          ? ListView(
              children: [
                GlassListSection(
                  ids: ids,
                  onReorderItem: widget.reorders ? reorder : null,
                  children: [
                    for (var i = 0; i < ids.length; i++) row(context, i),
                  ],
                ),
              ],
            )
          : CustomScrollView(
              slivers: [
                GlassSliverListSection(
                  ids: ids,
                  itemCount: ids.length,
                  onReorderItem: widget.reorders ? reorder : null,
                  itemBuilder: row,
                ),
              ],
            ),
    );
    if (widget.menus) {
      list = GlassListContextMenu(
        menuBuilder: (context, values) => [
          GlassMenuItem(title: 'Water', onPressed: () {}),
        ],
        child: list,
      );
    }
    return WidgetsApp(
      color: const Color(0xFF000000),
      builder: (context, _) => MediaQuery(
        data: MediaQuery.of(context).copyWith(size: const Size(402, 874)),
        child: GlassTestScope(child: list),
      ),
    );
  }
}

Finder _row(String id) => find.byKey(ValueKey(id));

Finder _grip(String id) =>
    find.descendant(of: _row(id), matching: find.byType(RawGlassReorderHandle));

Finder _shadowOf(String id) => find
    .ancestor(
      of: _row(id),
      matching: find.byWidgetPredicate(
        (widget) => '${widget.runtimeType}' == '_LiftShadow',
      ),
    )
    .first;

PaintPattern get _lifted => paints
  ..something(
    (method, arguments) =>
        method == #drawPath && (arguments[1] as Paint).maskFilter != null,
  );

void main() {
  testWidgets('in editing each row shows the grip 27 wide, its end 20 from '
      "the card's edge, and its value ends 8 before it", (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List());
    final row = tester.getRect(_row('One'));
    final grip = tester.getRect(_grip('One'));
    expect(grip.right, row.right);
    expect(grip.width, 47);
    expect(row.right - tester.getRect(find.text('94').first).right, 55);
    final glyph = tester.getRect(
      find.descendant(of: _grip('One'), matching: find.byType(CustomPaint)),
    );
    expect(glyph.left, grip.left);
    expect(glyph.size, const Size(27, 15));
    expect(glyph.center.dy, row.center.dy);
    expect(tester.getTopLeft(find.text('One')).dx - row.left, 20);
  });

  testWidgets('no grip out of editing, without onReorderItem, or on a row '
      'that hides it', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List(editing: false));
    expect(find.byType(RawGlassReorderHandle), findsNothing);
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List(reorders: false));
    expect(find.byType(RawGlassReorderHandle), findsNothing);
    expect(tester.getRect(find.text('94').first).right, 386 - 20);
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List(grips: false));
    expect(find.byType(RawGlassReorderHandle), findsNothing);
  });

  testWidgets('a touch on the grip lifts the row at once; it follows the '
      'finger, and a row gives way on the table spring once the held '
      "row's center passes the edge it will stand on", (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List());
    final one = tester.getRect(_row('One'));
    final two = tester.getRect(_row('Two'));
    final finger = await tester.startGesture(tester.getCenter(_grip('One')));
    await tester.pump();
    expect(_shadowOf('One'), _lifted);
    await finger.moveBy(const Offset(0, 20));
    await tester.pump(glassPumpStep);
    expect(tester.getRect(_row('One')).top, one.top + 20);
    await tester.pumpMotionFrames(3);
    expect(tester.getRect(_row('Two')).top, two.top);
    await finger.moveBy(const Offset(0, 8));
    await tester.pump(glassPumpStep);
    expect(tester.getRect(_row('One')).top, one.top + 28);
    final start = tester.binding.clock.now();
    await tester.pumpMotionFrames(6);
    final t = tester.binding.clock.now().difference(start).inMicroseconds / 1e6;
    const omega = 2 * math.pi / 0.3;
    final expected =
        one.top + one.height * (1 + omega * t) * math.exp(-omega * t);
    expect(
      tester.getRect(_row('Two')).top,
      moreOrLessEquals(expected, epsilon: 2.5),
    );
    await tester.pumpMotionFrames(40);
    expect(tester.getRect(_row('Two')).top, one.top);
    expect(tester.getRect(_row('One')).top, one.top + 28);
    await finger.up();
    await tester.settleMotion();
    final state = tester.state<_ListState>(find.byType(_List));
    expect(state.moves, [(0, 1)]);
    expect(state.ids, ['Two', 'One', 'Three', 'Four']);
    expect(tester.getRect(_row('One')).top, one.top + two.height);
    expect(_shadowOf('One'), isNot(_lifted));
  });

  testWidgets('a box section with ids reorders as the sliver section does: '
      'the held row follows the finger, the row it passes gives way, and '
      'the drop reports the move', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List(box: true));
    final one = tester.getRect(_row('One'));
    final two = tester.getRect(_row('Two'));
    final finger = await tester.startGesture(tester.getCenter(_grip('One')));
    await tester.pump();
    expect(_shadowOf('One'), _lifted);
    await finger.moveBy(const Offset(0, 28));
    await tester.pump(glassPumpStep);
    expect(tester.getRect(_row('One')).top, one.top + 28);
    await tester.pumpMotionFrames(40);
    expect(tester.getRect(_row('Two')).top, one.top);
    await finger.up();
    await tester.settleMotion();
    final state = tester.state<_ListState>(find.byType(_List));
    expect(state.moves, [(0, 1)]);
    expect(state.ids, ['Two', 'One', 'Three', 'Four']);
    expect(tester.getRect(_row('One')).top, one.top + two.height);
    expect(_shadowOf('One'), isNot(_lifted));
  });

  testWidgets('a dropped row lands on a critically damped spring of 0.0085 s '
      'a point, its shadow falling with it', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List());
    final one = tester.getRect(_row('One'));
    final finger = await tester.startGesture(tester.getCenter(_grip('One')));
    await tester.pump();
    await finger.moveBy(const Offset(0, 20));
    await tester.pump(glassPumpStep);
    await finger.up();
    await tester.pump();
    final start = tester.binding.clock.now();
    await tester.pumpMotionFrames(4);
    final t = tester.binding.clock.now().difference(start).inMicroseconds / 1e6;
    const omega = 2 * math.pi / (20 * 0.0085);
    final expected = one.top + 20 * (1 + omega * t) * math.exp(-omega * t);
    expect(
      tester.getRect(_row('One')).top,
      moreOrLessEquals(expected, epsilon: 1.5),
    );
    expect(
      tester.state<_ListState>(find.byType(_List)).moves,
      isEmpty,
    );
    await tester.pumpMotionFrames(30);
    expect(tester.getRect(_row('One')).top, one.top);
    expect(_shadowOf('One'), isNot(_lifted));
  });

  testWidgets('dragged down and back up past the same edge the row keeps '
      'its place and nothing is reordered', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List());
    final two = tester.getRect(_row('Two'));
    final finger = await tester.startGesture(tester.getCenter(_grip('Two')));
    await tester.pump();
    await finger.moveBy(const Offset(0, 40));
    await tester.pumpMotionFrames(30);
    expect(tester.getRect(_row('Three')).top, two.top);
    await finger.moveBy(const Offset(0, -80));
    await tester.pumpMotionFrames(30);
    expect(tester.getRect(_row('One')).top, two.top);
    await finger.moveBy(const Offset(0, 40));
    await tester.pumpMotionFrames(30);
    await finger.up();
    await tester.settleMotion();
    final state = tester.state<_ListState>(find.byType(_List));
    expect(state.moves, isEmpty);
    expect(tester.getRect(_row('Two')).top, two.top);
  });

  testWidgets('a row held at an end of the list scrolls it and stays under '
      'the finger, then lands where it was taken', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List(count: 40));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    final height = tester.getRect(_row('Row 1')).height;
    final from = tester.getCenter(_grip('Row 1'));
    final finger = await tester.startGesture(from);
    await tester.pump();
    final view = tester.getRect(find.byType(Scrollable));
    await finger.moveBy(Offset(0, view.bottom - 60 - from.dy));
    await tester.pumpMotionFrames(60);
    expect(scroll.position.pixels, 0);

    await finger.moveBy(const Offset(0, 50));
    await tester.pumpMotionFrames(60);
    final scrolled = scroll.position.pixels;
    expect(scrolled, greaterThan(200));
    expect(
      tester.getRect(_row('Row 1')).center.dy,
      closeTo(view.bottom - 10, 1),
    );

    await finger.moveBy(const Offset(0, -200));
    await tester.pumpMotionFrames(30);
    final still = scroll.position.pixels;
    await tester.pumpMotionFrames(30);
    expect(scroll.position.pixels, still);
    expect(
      tester.getRect(_row('Row 1')).center.dy,
      closeTo(view.bottom - 210, 1),
    );
    await finger.up();
    await tester.settleMotion();
    final (_, to) = tester.state<_ListState>(find.byType(_List)).moves.single;
    expect(to, closeTo(1 + (still + view.bottom - 210 - from.dy) / height, 1));

    final top = await tester.startGesture(
      tester.getCenter(_grip('Row 1')),
    );
    await tester.pump();
    await top.moveTo(Offset(from.dx, view.top + 10));
    await tester.pumpMotionFrames(120);
    expect(scroll.position.pixels, lessThan(still));
    await top.up();
    await tester.settleMotion();
  });

  testWidgets('a held row scrolls the list where a bar begins, not under it', (
    tester,
  ) async {
    iPhoneWithoutSafeArea.apply(tester);
    tester.view.padding = FakeViewPadding(
      bottom: 80 * tester.view.devicePixelRatio,
    );
    await tester.pumpWidget(const _List(count: 40, box: true));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    final height = tester.getRect(_row('Row 1')).height;
    final edge = tester.getRect(find.byType(Scrollable)).bottom - 80;
    final from = tester.getCenter(_grip('Row 1'));
    final finger = await tester.startGesture(from);
    await tester.pump();
    await finger.moveTo(Offset(from.dx, edge - height / 2 - 2));
    await tester.pumpMotionFrames(30);
    expect(scroll.position.pixels, 0);
    await finger.moveBy(const Offset(0, 12));
    await tester.pumpMotionFrames(30);
    expect(scroll.position.pixels, greaterThan(50));
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets('the grip holds the touch against the scroll around the list', (
    tester,
  ) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List());
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    final finger = await tester.startGesture(tester.getCenter(_grip('One')));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, -12));
      await tester.pump(glassPumpStep);
    }
    expect(scroll.position.pixels, 0);
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets('leaving editing during a drag puts the rows back without a '
      'call', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List());
    final one = tester.getRect(_row('One'));
    final finger = await tester.startGesture(tester.getCenter(_grip('One')));
    await tester.pump();
    await finger.moveBy(const Offset(0, 60));
    await tester.pumpMotionFrames(30);
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List(editing: false));
    await tester.pumpMotionFrames(40);
    await finger.up();
    await tester.pumpMotionFrames(10);
    expect(tester.state<_ListState>(find.byType(_List)).moves, isEmpty);
    expect(tester.getRect(_row('One')).top, one.top);
    expect(_shadowOf('One'), isNot(_lifted));
  });

  testWidgets('a screen reader reads Reorder beside the row, with move up and '
      'move down actions', (tester) async {
    final semantics = tester.ensureSemantics();
    iPhoneWithoutSafeArea.apply(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(supportsAnnounce: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const _List());
    final node = tester.getSemantics(_grip('Two'));
    final data = node.getSemanticsData();
    expect(data.label, 'Reorder, Two');
    expect(tester.getSemantics(find.text('Two')).label, 'Two\n94');
    final labels = {
      for (final id in data.customSemanticsActionIds ?? const <int>[])
        CustomSemanticsAction.getAction(id)!.label,
    };
    expect(labels, {'Move up', 'Move down'});
    final down = data.customSemanticsActionIds!.firstWhere(
      (id) => CustomSemanticsAction.getAction(id)!.label == 'Move down',
    );
    node.owner!.performAction(
      node.id,
      SemanticsAction.customAction,
      down,
    );
    await tester.pumpMotionFrames(40);
    expect(tester.state<_ListState>(find.byType(_List)).moves, [(1, 2)]);
    expect(
      [for (final said in tester.takeAnnouncements()) said.message],
      ['Moved, position 3 of 4'],
      reason: 'as a row to drag says where such an action moved it',
    );
    semantics.dispose();
  });

  testWidgets('a row that selects in editing keeps its title on the button '
      'that selects it, with a grip beside it', (tester) async {
    final semantics = tester.ensureSemantics();
    iPhoneWithoutSafeArea.apply(tester);
    final selection = GlassListSelectionController<String>();
    addTearDown(selection.dispose);
    await tester.pumpWidget(_List(selection: selection));
    final node = tester.getSemantics(find.text('Two'));
    expect(node.label, 'Two\n94');
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await tester.pumpMotionFrames(40);
    expect(selection.value, {'Two'});
    expect(
      tester
          .getSemantics(find.text('Two'))
          .getSemanticsData()
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    semantics.dispose();
  });

  test('a row gives way when the held center passes the edge the two will '
      'share after the swap, not the middle of the taller one', () {
    const heights = <double?>[53, 69.33, 53, 53];
    ListReorderPlacement at(double center) => ListReorder.place(
      heights.length,
      (i) => heights[i],
      at: 0,
      slotTop: 206,
      center: center,
    );
    expect(at(275).at, 0);
    expect(at(275.4).at, 1);
    expect(at(275.4).slotTop, moreOrLessEquals(275.33));
    expect(at(328.2).at, 1);
    expect(at(328.4).at, 2);
    expect(at(328.4).slotTop, moreOrLessEquals(328.33));
    ListReorderPlacement up(double center) => ListReorder.place(
      heights.length,
      (i) => heights[i],
      at: 2,
      slotTop: 328.33,
      center: center,
    );
    expect(up(328.4).at, 2);
    expect(up(328.33 - 69.33 + 53 - 0.1).at, 1);
    expect(up(328.33 - 69.33 + 53 + 0.1).at, 2);
  });

  test('a held row stands still under a still finger, however tall the rows '
      'beside it are', () {
    for (final (own, others) in [(69.0, 53.0), (100.0, 40.0), (40.0, 100.0)]) {
      for (var by = -200.0; by <= 200; by += 3) {
        final heights = [others, others, own, others, others];
        var (at, slot) = (2, 2 * others);
        final center = slot + own / 2 + by;
        int step() {
          final placed = ListReorder.place(
            heights.length,
            (i) => heights[i],
            at: at,
            slotTop: slot,
            center: center,
          );
          heights.insert(placed.at, heights.removeAt(at));
          (at, slot) = (placed.at, placed.slotTop);
          return at;
        }

        final first = step();
        expect([step(), step()], [first, first], reason: '$own by $by');
      }
    }
  });

  testWidgets('in a long lazy list a held row asks nothing of the rows out '
      'of view', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List(count: 100));
    final finger = await tester.startGesture(tester.getCenter(_grip('Row 3')));
    await tester.pump();
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(0, 12));
      await tester.pump(glassPumpStep);
    }
    await finger.up();
    await tester.settleMotion();
    expect(tester.state<_ListState>(find.byType(_List)).moves, [(3, 6)]);
  });

  testWidgets('a grip inside a row that deletes drags with sideways drift '
      'and leaves the Delete strip shut', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List(deletes: true));
    final finger = await tester.startGesture(tester.getCenter(_grip('One')));
    await tester.pump();
    for (var i = 0; i < 8; i++) {
      await finger.moveBy(const Offset(-6, 8));
      await tester.pump(glassPumpStep);
    }
    await finger.up();
    await tester.settleMotion();
    final state = tester.state<_ListState>(find.byType(_List));
    expect(state.moves, [(0, 1)]);
    expect(find.text('Delete'), findsNothing);
    expect(state.deleted, isEmpty);
  });

  testWidgets('a grip held still under a list context menu neither grows the '
      'row nor opens the menu', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List(menus: true));
    final rest = tester.getRect(_row('Two'));
    final finger = await tester.startGesture(tester.getCenter(_grip('Two')));
    await tester.pumpMotionFrames(70);
    expect(find.text('Water'), findsNothing);
    expect(tester.getRect(_row('Two')).size, rest.size);
    await finger.up();
    await tester.settleMotion();
    expect(find.text('Water'), findsNothing);
    expect(tester.state<_ListState>(find.byType(_List)).moves, isEmpty);
  });

  testWidgets('a drag that moves rows builds only what shows a place that '
      'changed', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    final built = <String>[];
    await tester.pumpWidget(
      _RawList(
        ids: const ['a', 'b', 'c', 'd', 'e'],
        row: (id) => _Row(id, onBuild: built.add),
      ),
    );
    expect(built, hasLength(10), reason: 'each row and its place');

    built.clear();
    final finger = await tester.startGesture(tester.getCenter(find.text('b')));
    await tester.pump(glassPumpStep);
    expect(built, isEmpty, reason: 'the row is held where it stands');
    await finger.moveBy(const Offset(0, 48));
    await tester.pump(glassPumpStep);
    expect(built, unorderedEquals(['c at 1', 'b at 2']));

    built.clear();
    await finger.cancel();
    await tester.settleMotion();
    expect(built, unorderedEquals(['b at 1', 'c at 2']));
  });

  testWidgets('a row the app keeps as one widget offers Move Down once rows '
      'follow it', (tester) async {
    final semantics = tester.ensureSemantics();
    iPhoneWithoutSafeArea.apply(tester);
    final rows = {for (final id in 'abc'.split('')) id: _Row(id)};
    Future<List<String?>> moves(List<String> ids) async {
      await tester.pumpWidget(_RawList(ids: ids, row: (id) => rows[id]!));
      return [
        for (final action
            in tester
                .getSemantics(find.text('b'))
                .getSemanticsData()
                .customSemanticsActionIds!)
          CustomSemanticsAction.getAction(action)!.label,
      ];
    }

    expect(await moves(['a', 'b']), ['Move up']);
    expect(
      await moves(['a', 'b', 'c']),
      unorderedEquals(['Move up', 'Move down']),
    );
    semantics.dispose();
  });

  testWidgets('a row builds again as what its builder read from the context '
      'changes', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    final list = SizedBox(
      height: 300,
      child: CustomScrollView(
        slivers: [
          RawGlassList(
            ids: const ['a'],
            itemBuilder: (context, id) =>
                Text('${MediaQuery.textScalerOf(context).scale(10)}'),
          ),
        ],
      ),
    );
    Widget app(double scale) => Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: list,
      ),
    );
    await tester.pumpWidget(app(1));
    expect(find.text('10.0'), findsOneWidget);
    await tester.pumpWidget(app(2));
    expect(find.text('20.0'), findsOneWidget);
  });

  for (final (way, act) in <(String, Future<void> Function(WidgetTester))>[
    (
      'slides to a new place',
      (tester) async {
        final list = tester.state<_ListState>(find.byType(_List));
        withSpring(
          Spring.smooth,
          // ignore: invalid_use_of_protected_member, the list's own change.
          () => list.setState(() => list.ids = ['Four', 'Two', 'Three', 'One']),
        );
        await tester.pumpMotionFrames(4);
      },
    ),
    (
      'lands from another drag',
      (tester) async {
        final finger = await tester.startGesture(
          tester.getCenter(_grip('Four')),
        );
        await finger.moveBy(const Offset(0, 60));
        await tester.pump(glassPumpStep);
        await finger.up();
        await tester.pumpMotionFrames(3);
      },
    ),
  ]) {
    testWidgets('a grip touched while its row $way lifts it from where it '
        'shows', (tester) async {
      iPhoneWithoutSafeArea.apply(tester);
      await tester.pumpWidget(const _List());
      final (first, last) = (
        tester.getCenter(_grip('One')),
        tester.getCenter(_grip('Four')),
      );
      await act(tester);
      final list = tester.state<_ListState>(find.byType(_List));
      final at = list.ids.indexOf('Four');
      final shown = tester.getTopLeft(_row('Four')).dy;
      // Touches meet a row where the list has put it already.
      final finger = await tester.startGesture(at == 3 ? last : first);
      await tester.pump(glassPumpStep);
      expect(_shadowOf('Four'), _lifted);
      expect(tester.getTopLeft(_row('Four')).dy, moreOrLessEquals(shown));
      await finger.moveBy(const Offset(0, 5));
      await tester.pump(glassPumpStep);
      expect(tester.getTopLeft(_row('Four')).dy, moreOrLessEquals(shown + 5));
      await finger.up();
      await tester.settleMotion();
    });
  }

  testWidgets('a row taken out of the very list the app passes, while a finger '
      'holds another, ends the drag without a call', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    for (final box in [false, true]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_List(box: box));
      final two = tester.getRect(_row('Two'));
      final finger = await tester.startGesture(tester.getCenter(_grip('Two')));
      await finger.moveBy(const Offset(0, 20));
      await tester.pump(glassPumpStep);
      final list = tester.state<_ListState>(find.byType(_List));
      // ignore: invalid_use_of_protected_member, the app drops a row of its own
      list.setState(() => list.ids.remove('Four'));
      await tester.pumpMotionFrames(40);
      expect(tester.takeException(), isNull);
      expect(tester.getRect(_row('Two')).top, two.top);
      expect(_shadowOf('Two'), isNot(_lifted));
      await finger.up();
      expect(list.moves, isEmpty);
    }
  });

  testWidgets('a finger whose drag a change of the rows ended leaves alone the '
      'row another finger lifts since', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    await tester.pumpWidget(const _List());
    final first = await tester.startGesture(tester.getCenter(_grip('Three')));
    await tester.pump(glassPumpStep);
    final list = tester.state<_ListState>(find.byType(_List));
    // ignore: invalid_use_of_protected_member, the app drops a row of its own
    list.setState(() => list.ids.remove('Four'));
    await tester.settleMotion();
    final one = tester.getRect(_row('One')).top;
    final second = await tester.startGesture(
      tester.getCenter(_grip('One')),
      pointer: 2,
    );
    await tester.pump(glassPumpStep);
    await first.moveBy(const Offset(0, 4));
    await tester.pump(glassPumpStep);
    expect(tester.getRect(_row('One')).top, moreOrLessEquals(one));
    await first.up();
    await second.moveBy(const Offset(0, 10));
    await tester.pump(glassPumpStep);
    expect(tester.getRect(_row('One')).top, moreOrLessEquals(one + 10));
    await second.up();
    await tester.settleMotion();
    expect(list.moves, isEmpty);
  });

  testWidgets('a held row whose list lays out anew under the finger goes back '
      'to its place without a leap', (tester) async {
    iPhoneWithoutSafeArea.apply(tester);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const _List());
    final finger = await tester.startGesture(tester.getCenter(_grip('Four')));
    await tester.pump(glassPumpStep);
    // Of the row as tall as it is drawn.
    double middle() => tester.getCenter(_shadowOf('Four')).dy;
    final held = middle();
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    await tester.pumpMotionFrames(3);
    expect(middle(), moreOrLessEquals(held));
    await finger.moveBy(const Offset(0, 5));
    await tester.pump(glassPumpStep);
    expect(middle(), moreOrLessEquals(held + 5));
    await finger.cancel();
    var last = held + 5;
    var most = 0.0;
    for (var i = 0; i < 60; i++) {
      await tester.pump(glassPumpStep);
      final now = middle();
      most = math.max(most, (now - last).abs());
      last = now;
    }
    expect(last - held, greaterThan(100));
    expect(most, lessThan((last - held) / 4));
  });

  group('with the keyboard', () {
    late List<String> ids;
    late List<(int, int)> moves;
    setUp(() {
      ids = [for (var i = 0; i < 40; i++) 'Row $i'];
      moves = [];
    });

    Future<void> pumpList(WidgetTester tester) {
      GlassTestWindows.iPhone.apply(tester);
      return tester.pumpWidget(
        GlassTestApp(
          home: StatefulBuilder(
            builder: (context, setState) => GlassPageScaffold(
              navigationBar: const GlassNavigationBar(title: Text('Plants')),
              toolbar: GlassToolbar(
                items: [
                  GlassBarItem(label: const Text('Add'), onPressed: () {}),
                ],
              ),
              child: GlassListEditing<Object?>(
                editing: true,
                child: Builder(
                  builder: (context) => CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: MediaQuery.paddingOf(context),
                        sliver: GlassSliverListSection(
                          ids: ids,
                          itemCount: ids.length,
                          onReorderItem: (from, to) {
                            moves.add((from, to));
                            setState(() => ids.insert(to, ids.removeAt(from)));
                          },
                          itemBuilder: (context, i) => GlassListRow(
                            key: ValueKey(ids[i]),
                            id: ids[i],
                            title: Text(ids[i]),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.settleMotion();
    }

    // The row whose grip has the focus.
    String? held() {
      final at = FocusManager.instance.primaryFocus?.context;
      return at?.findAncestorWidgetOfExactType<RawGlassReorderHandle>() == null
          ? null
          : (at!.findAncestorWidgetOfExactType<GlassListRow>()!.key!
                    as ValueKey<String>)
                .value;
    }

    Future<void> tabTo(WidgetTester tester, String id) async {
      for (var i = 0; i < 8 && held() != id; i++) {
        await press(tester, LogicalKeyboardKey.tab);
      }
      expect(held(), id);
    }

    testWidgets('Tab reaches the grips, and the arrows there move the row, '
        'which keeps them', (tester) async {
      await pumpList(tester);
      await tabTo(tester, 'Row 0');
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(moves, isEmpty);
      await press(tester, LogicalKeyboardKey.tab);
      expect(held(), 'Row 1');

      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(ids.take(4), ['Row 0', 'Row 2', 'Row 1', 'Row 3']);
      expect(held(), 'Row 1');
      await press(tester, LogicalKeyboardKey.arrowUp);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(ids.take(4), ['Row 1', 'Row 0', 'Row 2', 'Row 3']);
      expect(moves, [(1, 2), (2, 1), (1, 0)]);
      expect(held(), 'Row 1');
      await press(tester, LogicalKeyboardKey.tab);
      expect(held(), 'Row 0');
    });

    testWidgets('a row they move stays in sight, clear of the bars', (
      tester,
    ) async {
      await pumpList(tester);
      await tabTo(tester, 'Row 1');
      final top = tester.getRect(find.byType(GlassNavigationBar)).bottom;
      final bottom = tester.getRect(find.byType(GlassToolbar)).top;
      for (var i = 0; i < 20; i++) {
        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(
          tester.getRect(_row('Row 1')).bottom,
          lessThanOrEqualTo(bottom + 0.01),
        );
      }
      expect(ids.indexOf('Row 1'), 21);
      for (var i = 0; i < 20; i++) {
        await press(tester, LogicalKeyboardKey.arrowUp);
        expect(
          tester.getRect(_row('Row 1')).top,
          greaterThanOrEqualTo(top - 0.01),
        );
      }
      expect(ids.indexOf('Row 1'), 1);
      expect(held(), 'Row 1');
    });

    testWidgets('so does a row of a list that a page scrolls whole', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final page = ScrollController();
      addTearDown(page.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: StatefulBuilder(
            builder: (context, setState) => ListView(
              controller: page,
              children: [
                CustomScrollView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  slivers: [
                    RawGlassList(
                      ids: ids,
                      onReorderItem: (from, to) =>
                          setState(() => ids.insert(to, ids.removeAt(from))),
                      itemBuilder: (context, id) => GlassListRow(
                        key: ValueKey('$id'),
                        title: Text('$id'),
                        accessories: const [
                          GlassListAccessory.custom(
                            RawGlassReorderHandle(
                              child: SizedBox.square(dimension: 44),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      final height = tester.getSize(find.byType(GlassTestApp)).height;
      await tabTo(tester, 'Row 0');
      for (var i = 0; i < 25; i++) {
        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(
          tester.getRect(_row('Row 0')).bottom,
          lessThanOrEqualTo(height + 0.01),
        );
      }
      expect(ids.indexOf('Row 0'), 25);
      expect(page.offset, greaterThan(100));
    });

    testWidgets('the grip shows that the keyboard is on it', (tester) async {
      await pumpList(tester);
      Future<List<Object>> look(String id) async {
        final drawn = await boundaryPixels(
          tester,
          find.byType(RepaintBoundary).first,
        );
        final grip = tester.getRect(_grip(id));
        return [
          for (var x = grip.left; x < grip.right; x++)
            for (var y = grip.top; y < grip.bottom; y++) drawn.at(Offset(x, y)),
        ];
      }

      final (one, two) = (await look('Row 1'), await look('Row 2'));
      await tabTo(tester, 'Row 1');
      expect(await look('Row 1'), isNot(one));
      expect(await look('Row 2'), two);
    });
  });
}

class const _RawList({
  required final List<String> ids,
  required final Widget Function(String id) row,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const Color(0xFF000000),
    builder: (context, _) => CustomScrollView(
      slivers: [
        RawGlassList(
          ids: ids,
          onReorderItem: (_, _) {},
          itemBuilder: (context, id) => row(id as String),
        ),
      ],
    ),
  );
}

// A row that is all grip, beside a widget that shows its place.
class const _Row(final String id, {final ValueChanged<String>? onBuild})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    onBuild?.call('${RawGlassList.maybeIdOf(context)}');
    return RawGlassReorderHandle(
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            Text(id),
            Builder(
              builder: (context) {
                final at = RawGlassList.positionOf(context);
                onBuild?.call('$id at $at');
                return Text('at $at');
              },
            ),
          ],
        ),
      ),
    );
  }
}
