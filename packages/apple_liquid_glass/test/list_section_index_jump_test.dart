import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _letters = [
  for (var c = 'A'.codeUnitAt(0); c <= 'Z'.codeUnitAt(0); c++)
    String.fromCharCode(c),
];

const _header = 28.0;
const _rows = 6;
const _height = 874.0;
const _top = 62.0;

typedef _RowHeight = double Function(int section, int row);

// A lazy list estimates the rows it has not built from those it has: the
// first row of each section shorter than the rest puts the sections below
// higher than they are, taller puts them lower.
final _shorterFirst = (
  'shorter',
  (int s, int r) => r == 0 ? 20.0 : 60.0 + (s * 7 + r * 13) % 30,
);
final _tallerFirst = (
  'taller',
  (int s, int r) => r == 0 ? 90.0 : 30.0 + (s * 5 + r * 11) % 20,
);

Widget _app({
  required _RowHeight rowHeight,
  required ScrollController controller,
  int from = 0,
  int sections = 26,
  int Function(int index)? sectionForTitle,
}) => MediaQuery(
  data: const MediaQueryData(
    size: Size(402, _height),
    padding: EdgeInsets.only(top: _top, bottom: 34),
  ),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassTestScope(
      child: GlassSectionIndex(
        titles: _letters,
        sectionForTitle: sectionForTitle,
        child: CustomScrollView(
          controller: controller,
          slivers: [
            for (var section = from; section < sections; section++)
              GlassSectionIndexTarget(
                key: ValueKey(section),
                sliver: SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: _header,
                        child: Text('Section $section'),
                      ),
                    ),
                    SliverList.builder(
                      itemCount: _rows,
                      itemBuilder: (context, row) => SizedBox(
                        height: rowHeight(section, row),
                        child: Text('Row $section.$row'),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  ),
);

// The list's own plain sections, which register with the index, each
// header 22 points below the rows above it.
Widget _listApp({
  required _RowHeight rowHeight,
  required ScrollController controller,
}) => MediaQuery(
  data: const MediaQueryData(
    size: Size(402, _height),
    padding: EdgeInsets.only(top: _top, bottom: 34),
  ),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassTestScope(
      child: GlassSectionIndex(
        titles: _letters,
        child: CustomScrollView(
          controller: controller,
          slivers: [
            for (var section = 0; section < 26; section++)
              GlassSliverListSection(
                layout: GlassListLayout.plain,
                header: Text('Section $section'),
                itemCount: _rows,
                itemBuilder: (context, row) => SizedBox(
                  height: 44 + rowHeight(section, row),
                  child: Text('Row $section.$row'),
                ),
              ),
          ],
        ),
      ),
    ),
  ),
);

Widget _anyRows({
  required GlassListLayout layout,
  required List<int> counts,
  required bool byIds,
  required double firstRow,
  required ScrollController controller,
  required Key key,
}) => MediaQuery(
  key: key,
  data: const MediaQueryData(
    size: Size(402, _height),
    padding: EdgeInsets.only(top: _top, bottom: 34),
  ),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassTestScope(
      child: GlassSectionIndex(
        titles: _letters,
        child: CustomScrollView(
          controller: controller,
          slivers: [
            for (final (section, count) in counts.indexed)
              GlassSliverListSection(
                layout: layout,
                header: Text('Section $section'),
                itemCount: count,
                ids: byIds
                    ? [for (var row = 0; row < count; row++) (section, row)]
                    : null,
                itemBuilder: (context, row) => SizedBox(
                  height: row == 0
                      ? firstRow
                      : 44 + (section * 7919 + row * 104729) % 9 * 13,
                  child: Text('Row $section.$row'),
                ),
              ),
          ],
        ),
      ),
    ),
  ),
);

// Where [section] starts in the content, all rows laid out.
double _start(int section, _RowHeight rowHeight) {
  var at = 0.0;
  for (var s = 0; s < section; s++) {
    at += _header;
    for (var r = 0; r < _rows; r++) {
      at += rowHeight(s, r);
    }
  }
  return at;
}

Future<void> _pick(WidgetTester tester, int title) async {
  final strip = tester.getRect(find.byType(InputRegion).last);
  final first = strip.center.dy - _letters.length * 13.56 / 2;
  await tester.tapAt(Offset(strip.center.dx, first + title * 13.56 + 6));
  await tester.pump();
}

Future<ScrollController> _pumpList(
  WidgetTester tester,
  _RowHeight rowHeight, {
  int sections = 26,
  int Function(int index)? sectionForTitle,
}) async {
  tester.view.physicalSize = const Size(402, _height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = ScrollController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    _app(
      rowHeight: rowHeight,
      controller: controller,
      sections: sections,
      sectionForTitle: sectionForTitle,
    ),
  );
  return controller;
}

void main() {
  for (final (name, rowHeight) in [_shorterFirst, _tallerFirst]) {
    testWidgets('a pick puts the top of a section not built yet at the top '
        'of the safe area in the frame of the jump, its first row $name than '
        'the rest', (tester) async {
      final controller = await _pumpList(tester, rowHeight);
      expect(find.text('Section 12'), findsNothing);
      expect(
        controller.position.maxScrollExtent,
        isNot(moreOrLessEquals(_start(26, rowHeight) - _height, epsilon: 1)),
      );

      await _pick(tester, 12);
      expect(tester.getTopLeft(find.text('Section 12')).dy, _top);
      expect(controller.offset, moreOrLessEquals(_start(12, rowHeight) - _top));
      expect(controller.position.activity, isA<IdleScrollActivity>());
      await tester.pump();
      expect(controller.offset, moreOrLessEquals(_start(12, rowHeight) - _top));

      await _pick(tester, 3);
      expect(tester.getTopLeft(find.text('Section 3')).dy, _top);
      expect(controller.position.activity, isA<IdleScrollActivity>());
    });

    testWidgets('a pick of a section too near the end to reach the top stops '
        'at the end in the frame of the jump, without a bounce, its first '
        'row $name than the rest', (tester) async {
      final controller = await _pumpList(tester, rowHeight);
      await _pick(tester, 25);
      final end = _start(26, rowHeight) - _height;
      expect(controller.offset, moreOrLessEquals(end));
      expect(controller.position.maxScrollExtent, moreOrLessEquals(end));
      expect(tester.getBottomLeft(find.text('Row 25.5')).dy, _height);
      expect(controller.position.activity, isA<IdleScrollActivity>());
      expect(tester.binding.transientCallbackCount, 0);
    });
  }

  // Rows of any height, of which a section reckons its length by those it has
  // laid out, scrolled to from anywhere.
  for (final (kind, layout, byIds) in [
    ('plain sections', GlassListLayout.plain, false),
    ('plain sections with ids', GlassListLayout.plain, true),
    ('inset grouped sections', GlassListLayout.insetGrouped, false),
    ('inset grouped sections with ids', GlassListLayout.insetGrouped, true),
  ]) {
    testWidgets('each pick puts the header of its section at the top of the '
        'safe area or stops at the end, in $kind of rows of any height', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(402, _height);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final (seed, most) in [(0, 40), (2, 40), (4, 6), (6, 6), (18, 6)]) {
        final random = math.Random(seed);
        final counts = [for (var s = 0; s < 26; s++) 1 + random.nextInt(most)];
        final controller = ScrollController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _anyRows(
            layout: layout,
            counts: counts,
            byIds: byIds,
            firstRow: seed % 4 == 0 ? 20 : 120,
            controller: controller,
            key: ValueKey(seed),
          ),
        );
        final header = switch (layout) {
          GlassListLayout.plain => _top + 4,
          _ => _top + 11.67,
        };

        for (var i = 0; i < 25; i++) {
          if (random.nextBool()) {
            final by = random.nextDouble() * 1500 - 700;
            for (var frame = 0; frame < 5; frame++) {
              controller.jumpTo(
                (controller.offset + by).clamp(
                  0,
                  controller.position.maxScrollExtent,
                ),
              );
              await tester.pump(const Duration(milliseconds: 16));
            }
          }
          final from = controller.offset.round();
          final title = 1 + random.nextInt(25);
          await _pick(tester, title);

          final reason = 'seed $seed, pick $i of $title from $from';
          final end = controller.position.maxScrollExtent;
          expect(controller.offset, lessThanOrEqualTo(end), reason: reason);
          final at = tester.getTopLeft(find.text('Section $title')).dy;
          expect(
            at,
            controller.offset < end - 0.01
                ? moreOrLessEquals(header, epsilon: 0.01)
                : greaterThan(header - 0.01),
            reason: reason,
          );
        }
      }
    });
  }

  for (final layout in GlassListLayout.values) {
    testWidgets('in a page with a bar each pick stops at the end or short of '
        'it in the frame of the jump, without a bounce, in $layout', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(402, _height);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassPageScaffold(
            navigationBar: const GlassNavigationBar(title: Text('Contacts')),
            child: GlassSectionIndex(
              titles: _letters,
              child: CustomScrollView(
                controller: controller,
                slivers: [
                  SliverSafeArea(
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        for (var section = 0; section < 26; section++)
                          GlassSliverListSection(
                            layout: layout,
                            header: Text('Section $section'),
                            itemCount: 2 + section % 2,
                            itemBuilder: (context, row) =>
                                GlassListRow(title: Text('Row $section.$row')),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final position = controller.position;
      for (final title in [20, 21, 22, 23, 24, 25, 22, 25, 23, 0, 25]) {
        await _pick(tester, title);
        expect(controller.position, same(position), reason: 'pick of $title');
        expect(
          position.pixels,
          lessThanOrEqualTo(position.maxScrollExtent),
          reason: 'pick of $title',
        );
        final landed = position.pixels;
        expect(position.activity, isA<IdleScrollActivity>());
        await tester.pump(const Duration(milliseconds: 100));
        expect(controller.offset, landed, reason: 'pick of $title');
      }
    });
  }

  for (final (name, rowHeight) in [_shorterFirst, _tallerFirst]) {
    testWidgets('a pick lands on its section where the scroll behavior changes '
        'in the frame of the jump, its first row $name than the rest', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(402, _height);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final list = _app(rowHeight: rowHeight, controller: controller);
      await tester.pumpWidget(
        ListenableBuilder(
          listenable: controller,
          builder: (context, _) => ScrollConfiguration(
            behavior: const ScrollBehavior().copyWith(
              physics: controller.hasClients && controller.offset > 0
                  ? const BouncingScrollPhysics()
                  : const ClampingScrollPhysics(),
            ),
            child: list,
          ),
        ),
      );
      final before = controller.position;
      await _pick(tester, 12);
      expect(controller.position, isNot(same(before)));
      expect(tester.getTopLeft(find.text('Section 12')).dy, _top);
      expect(controller.offset, moreOrLessEquals(_start(12, rowHeight) - _top));
    });
  }

  testWidgets('sectionForTitle names the section a title jumps to', (
    tester,
  ) async {
    final (_, rowHeight) = _shorterFirst;
    final controller = await _pumpList(
      tester,
      rowHeight,
      sectionForTitle: (index) => math.max(0, 25 - index - 4),
    );
    await _pick(tester, 5);
    expect(tester.getTopLeft(find.text('Section 16')).dy, _top);
    expect(controller.offset, moreOrLessEquals(_start(16, rowHeight) - _top));
  });

  testWidgets('a pick with no section to go to leaves the list where it is', (
    tester,
  ) async {
    final (_, rowHeight) = _shorterFirst;
    final controller = await _pumpList(tester, rowHeight, sections: 10);
    await _pick(tester, 20);
    expect(controller.offset, 0);
  });

  testWidgets('a list that moves to another parent as it stands still goes '
      'to its sections', (tester) async {
    final (_, rowHeight) = _tallerFirst;
    tester.view.physicalSize = const Size(402, _height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final page = GlobalKey();
    final list = KeyedSubtree(
      key: page,
      child: _app(rowHeight: rowHeight, controller: controller),
    );
    await tester.pumpWidget(list);
    await _pick(tester, 4);
    expect(tester.getTopLeft(find.text('Section 4')).dy, _top);

    await tester.pumpWidget(SizedBox.expand(child: list));
    await _pick(tester, 9);
    expect(tester.getTopLeft(find.text('Section 9')).dy, _top);
  });

  testWidgets('a section put in above the others takes the first title', (
    tester,
  ) async {
    final (_, rowHeight) = _tallerFirst;
    tester.view.physicalSize = const Size(402, _height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(rowHeight: rowHeight, controller: controller, from: 1),
    );
    await tester.pumpWidget(_app(rowHeight: rowHeight, controller: controller));
    await _pick(tester, 4);
    expect(tester.getTopLeft(find.text('Section 4')).dy, _top);
    await _pick(tester, 0);
    expect(controller.offset, 0);
    expect(tester.getTopLeft(find.text('Section 0')).dy, 0);
  });

  for (final (name, rowHeight) in [_shorterFirst, _tallerFirst]) {
    testWidgets('a pick puts the header of a plain list section not built '
        'yet at the top of the safe area in the frame of the jump, its first '
        'row $name than the rest', (tester) async {
      tester.view.physicalSize = const Size(402, _height);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _listApp(rowHeight: rowHeight, controller: controller),
      );
      final label = tester.getTopLeft(find.text('Section 0')).dy - 22;
      expect(find.text('Section 12'), findsNothing);

      await _pick(tester, 12);
      expect(
        tester.getTopLeft(find.text('Section 12')).dy,
        moreOrLessEquals(_top + label),
      );
      expect(controller.position.activity, isA<IdleScrollActivity>());
      await tester.pump();
      expect(
        tester.getTopLeft(find.text('Section 12')).dy,
        moreOrLessEquals(_top + label),
      );

      await _pick(tester, 3);
      expect(
        tester.getTopLeft(find.text('Section 3')).dy,
        moreOrLessEquals(_top + label),
      );
    });
  }
}
