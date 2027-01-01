// A popover that stands while its page scrolls, at a row that a lazy list lets
// go of out of view: it goes off the screen with the row, whole, and comes back
// with it, as at a row that stays built.

import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _source = 20;
const _count = 60;
const _extent = 50.0;

// The row in the middle of them, and where the lists start to show it.
const double _start = _source * _extent - 300;

Widget _view(
  ScrollController scroll,
  double cache,
  Widget sliver, {
  Axis axis = Axis.vertical,
  bool reverse = false,
}) => CustomScrollView(
  controller: scroll,
  scrollDirection: axis,
  reverse: reverse,
  scrollCacheExtent: ScrollCacheExtent.pixels(cache),
  slivers: [
    const SliverToBoxAdapter(child: SizedBox.square(dimension: 30)),
    sliver,
  ],
);

final _lists =
    <
      String,
      Widget Function(
        ScrollController scroll,
        double cache,
        IndexedWidgetBuilder row,
      )
    >{
      'a list': (scroll, cache, row) => _view(
        scroll,
        cache,
        SliverList.builder(itemCount: _count, itemBuilder: row),
      ),
      'a list whose rows have one extent': (scroll, cache, row) => _view(
        scroll,
        cache,
        SliverFixedExtentList.builder(
          itemExtent: _extent,
          itemCount: _count,
          itemBuilder: row,
        ),
      ),
      'a list from the bottom up': (scroll, cache, row) => _view(
        scroll,
        cache,
        reverse: true,
        SliverList.builder(itemCount: _count, itemBuilder: row),
      ),
      'a grid': (scroll, cache, row) => _view(
        scroll,
        cache,
        SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisExtent: _extent,
          ),
          itemCount: _count * 3,
          itemBuilder: (context, i) =>
              i % 3 == 2 ? row(context, i ~/ 3) : const SizedBox(),
        ),
      ),
      'a strip': (scroll, cache, row) => _view(
        scroll,
        cache,
        axis: Axis.horizontal,
        SliverList.builder(itemCount: _count, itemBuilder: row),
      ),
      'a strip right to left': (scroll, cache, row) => Directionality(
        textDirection: TextDirection.rtl,
        child: _view(
          scroll,
          cache,
          axis: Axis.horizontal,
          SliverList.builder(itemCount: _count, itemBuilder: row),
        ),
      ),
      'a strip in a list': (scroll, cache, row) => _view(
        scroll,
        cache,
        SliverList.builder(
          itemCount: _count,
          itemBuilder: (context, i) => SizedBox(
            height: _extent,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 20,
              itemBuilder: (context, j) =>
                  j == 3 ? row(context, i) : const SizedBox(width: _extent),
            ),
          ),
        ),
      ),
      'a SliverJumpList': (scroll, cache, row) => _view(
        scroll,
        cache,
        SliverJumpList.builder(itemCount: _count, itemBuilder: row),
      ),
      'a SliverMotionList': (scroll, cache, row) => _view(
        scroll,
        cache,
        SliverMotionList(
          ids: [for (var i = 0; i < _count; i++) i],
          itemBuilder: row,
        ),
      ),
      'pages': (scroll, cache, row) => _view(
        scroll,
        cache,
        SliverFillViewport(
          viewportFraction: 0.25,
          delegate: SliverChildBuilderDelegate(row, childCount: 20),
        ),
      ),
    };

const _content = Key('content');

void _show(
  BuildContext source, {
  double height = 120,
  GlassAnchor? anchor,
  bool takesFocus = true,
  Set<GlassPopoverArrowDirection> sides = GlassPopoverArrowDirection.any,
}) => unawaited(
  showGlassPopover<void>(
    context: source,
    anchor: anchor ?? GlassAnchor.context(source),
    modal: false,
    takesFocus: takesFocus,
    permittedArrowDirections: sides,
    adaptation: GlassPopoverAdaptation.none,
    builder: (_) => SizedBox(key: _content, width: 120, height: height),
  ),
);

void main() {
  for (final MapEntry(key: name, value: list) in _lists.entries) {
    for (final height in [120.0, 400.0]) {
      testWidgets('a popover $height points high goes along with a row that '
          '$name lets go of', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final source = name == 'pages' ? 4 : _source;
        Future<List<Rect>> walk({required double cache}) async {
          final scroll = ScrollController(initialScrollOffset: _start);
          addTearDown(scroll.dispose);
          late BuildContext row;
          await tester.pumpWidget(
            GlassTestApp(
              key: UniqueKey(),
              home: list(
                scroll,
                cache,
                (context, i) => Builder(
                  builder: (context) {
                    if (i == source) row = context;
                    return const SizedBox.square(dimension: _extent);
                  },
                ),
              ),
            ),
          );
          _show(row, height: height);
          await tester.settleMotion();
          final places = <Rect>[];
          void look() => places.add(tester.getRect(find.byKey(_content)));
          look();
          for (final way in [-1, 1, 1, -1]) {
            for (var i = 0; i < 24; i++) {
              scroll.jumpTo(scroll.offset + way * 20);
              await tester.pump(glassPumpStep);
              look();
            }
          }
          for (final to in [
            scroll.position.minScrollExtent,
            _start,
            scroll.position.maxScrollExtent,
            _start,
          ]) {
            scroll.jumpTo(to);
            await tester.pump(glassPumpStep);
            look();
          }
          return places;
        }

        final built = await walk(cache: 10000);
        final lazy = await walk(cache: 0);
        expect(built.toSet().length, greaterThan(20));
        for (final (i, place) in lazy.indexed) {
          expect(
            place,
            rectMoreOrLessEquals(built[i], epsilon: 0.01),
            reason: 'in frame $i',
          );
        }
      });
    }
  }

  // A list of fields, with the place of [_source] in its middle.
  Future<ScrollController> showFields(
    WidgetTester tester, {
    required FocusNode focus,
    bool keepsAlive = true,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = ScrollController(initialScrollOffset: _start);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ListView.builder(
          controller: scroll,
          scrollCacheExtent: const ScrollCacheExtent.pixels(0),
          addAutomaticKeepAlives: keepsAlive,
          itemExtent: _extent,
          itemCount: _count,
          itemBuilder: (context, i) =>
              i == _source ? GlassTextField(focusNode: focus) : Text('$i'),
        ),
      ),
    );
    return scroll;
  }

  Finder field() => find.byType(GlassTextField, skipOffstage: false);
  Rect placeOf(WidgetTester tester) => tester.getRect(find.byKey(_content));

  testWidgets('a popover at the text of a field goes along with the row, with '
      'the focus in the field or not', (tester) async {
    for (final takesFocus in [false, true]) {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final scroll = await showFields(tester, focus: focus);
      focus.requestFocus();
      await tester.pump();
      _show(
        tester.element(field()),
        anchor: GlassAnchor.text(focus),
        takesFocus: takesFocus,
        sides: const {.up, .down},
      );
      await tester.settleMotion();
      expect(focus.hasPrimaryFocus, !takesFocus);
      final was = placeOf(tester);
      for (var i = 0; i < 30; i++) {
        scroll.jumpTo(scroll.offset + 40);
        await tester.pump(glassPumpStep);
        expect(tester.takeException(), isNull);
      }
      expect(placeOf(tester).bottom, lessThan(0));
      scroll.jumpTo(_start);
      await tester.pump(glassPumpStep);
      expect(placeOf(tester), rectMoreOrLessEquals(was, epsilon: 0.01));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the list lets go of the row once the popover has closed', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final scroll = await showFields(tester, focus: focus);
    _show(tester.element(field()));
    await tester.settleMotion();
    scroll.jumpTo(0);
    await tester.pump();
    expect(field(), findsOne);
    Navigator.of(tester.element(find.byKey(_content))).pop();
    await tester.settleMotion();
    expect(find.byKey(_content), findsNothing);
    await tester.pump();
    expect(field(), findsNothing);
  });

  testWidgets('at a row of a list that keeps none alive a popover stays where '
      'the row was last', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final scroll = await showFields(tester, focus: focus, keepsAlive: false);
    _show(tester.element(field()));
    await tester.settleMotion();
    final was = placeOf(tester);
    scroll.jumpTo(_start - 1000);
    await tester.pump();
    expect(field(), findsNothing);
    expect(placeOf(tester), was);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a popover stays where it was as the app takes its row out while '
      'it is out of view', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = ScrollController(initialScrollOffset: _start);
    addTearDown(scroll.dispose);
    late BuildContext row;
    Widget app({required int count}) => GlassTestApp(
      home: ListView.builder(
        controller: scroll,
        scrollCacheExtent: const ScrollCacheExtent.pixels(0),
        itemExtent: _extent,
        itemCount: count,
        itemBuilder: (context, i) => Builder(
          builder: (context) {
            if (i == _source) row = context;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpWidget(app(count: _count));
    _show(row);
    await tester.settleMotion();
    scroll.jumpTo(0);
    await tester.pump();
    final was = placeOf(tester);
    await tester.pumpWidget(app(count: _source));
    expect(row.mounted, isFalse);
    expect(placeOf(tester), was);
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the list lets go of a row that the popover no longer points at, '
      'and keeps the one it does', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = ScrollController(initialScrollOffset: _start);
    addTearDown(scroll.dispose);
    final rows = <int, BuildContext>{};
    final motion = PopoverMotion(clock: MotionClock.instance);
    motion.open(motion.clock.now);
    Future<void> show({required int at}) => tester.pumpWidget(
      GlassTestApp(
        home: Stack(
          children: [
            ListView.builder(
              controller: scroll,
              scrollCacheExtent: const ScrollCacheExtent.pixels(0),
              itemExtent: _extent,
              itemCount: _count,
              itemBuilder: (context, i) => Builder(
                builder: (context) {
                  rows[i] = context;
                  return const SizedBox();
                },
              ),
            ),
            if (rows[at] case final row?)
              MotionScope(
                motion: motion,
                child: RawGlassPopover(
                  motion: motion,
                  anchor: GlassAnchor.context(row),
                  backgroundBuilder: (context, details) =>
                      GlassPopoverBackground(details: details),
                  child: const SizedBox(key: _content, width: 99, height: 99),
                ),
              ),
          ],
        ),
      ),
    );
    await show(at: _source);
    await show(at: _source);
    await show(at: _source + 1);
    await tester.settleMotion();
    scroll.jumpTo(0);
    await tester.pump();
    expect(rows[_source]!.mounted, isFalse);
    expect(rows[_source + 1]!.mounted, isTrue);
  });
}
