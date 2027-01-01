// Rows that run to the edges of a screen held sideways: what they hold stands
// beside the notch, and what they fill goes under it.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

const _screen = Size(874, 402);
const _safe = EdgeInsets.only(left: 62, right: 47);
const _picture = ValueKey('picture');
const _fill = Color(0xFFFFCC00);
const _press = Color(0xFF0000FF);
const _line = Color(0xFFFF0000);
const _page = Color(0xFF00FF00);

Widget _app(
  Widget sliver, {
  TextDirection direction = TextDirection.ltr,
  EdgeInsets padding = _safe,
}) => MediaQuery(
  data: MediaQueryData(size: _screen, padding: padding),
  child: Directionality(
    textDirection: direction,
    child: GlassTestScope(
      child: RepaintBoundary(
        key: _picture,
        child: ColoredBox(
          color: _page,
          child: CustomScrollView(slivers: [sliver]),
        ),
      ),
    ),
  ),
);

const _style = GlassListStyle(
  backgroundColor: WidgetStatePropertyAll(_fill),
  overlayColor: WidgetStatePropertyAll(_press),
  separatorColor: WidgetStatePropertyAll(_line),
);

void _sideways(WidgetTester tester) => const GlassTestWindow(
  '874 x 402 at 1x',
  size: _screen,
  devicePixelRatio: 1,
).apply(tester);

bool _reads(({int r, int g, int b, int a}) pixel, Color color) =>
    (pixel.r - color.r * 255).abs() < 3 &&
    (pixel.g - color.g * 255).abs() < 3 &&
    (pixel.b - color.b * 255).abs() < 3;

void main() {
  for (final direction in TextDirection.values) {
    final rtl = direction == TextDirection.rtl;
    // How far [rect] stands in from the leading and the trailing edge.
    ({double start, double end}) inset(Rect rect) => rtl
        ? (start: _screen.width - rect.right, end: rect.left)
        : (start: rect.left, end: _screen.width - rect.right);
    final start = rtl ? _safe.right : _safe.left;
    final end = rtl ? _safe.left : _safe.right;

    for (final layout in [GlassListLayout.grouped, GlassListLayout.plain]) {
      testWidgets('a ${layout.name} row fills the screen from edge to edge and '
          'holds its content, its separator and its header in the safe area, '
          '${direction.name}', (tester) async {
        _sideways(tester);
        await tester.pumpWidget(
          _app(
            direction: direction,
            GlassSliverListSection(
              layout: layout,
              style: _style,
              header: const Text('Header'),
              itemCount: 2,
              itemBuilder: (context, i) => GlassListRow(
                title: Text('Row $i'),
                accessories: const [
                  GlassListAccessory.custom(
                    SizedBox.square(key: ValueKey('mark'), dimension: 20),
                  ),
                ],
                onPressed: () {},
              ),
            ),
          ),
        );
        final row = tester.getRect(find.byType(GlassListRow).first);
        expect((row.left, row.right), (0, _screen.width));
        expect(
          inset(tester.getRect(find.text('Row 0'))).start,
          moreOrLessEquals(start + 16),
        );
        expect(
          inset(tester.getRect(find.text('Header'))).start,
          moreOrLessEquals(start + 16),
        );
        expect(
          inset(tester.getRect(find.byKey(const ValueKey('mark')).first)).end,
          greaterThanOrEqualTo(end),
        );

        Future<RgbaPixels> pixels() =>
            boundaryPixels(tester, find.byKey(_picture));
        var shown = await pixels();
        for (final x in [2.0, _screen.width - 2]) {
          expect(_reads(shown.at(Offset(x, row.center.dy)), _fill), isTrue);
        }
        // The line between the two rows.
        final lined = [
          for (var x = 0; x < _screen.width; x++)
            if (!_reads(shown.at(Offset(x + 0.5, row.bottom - 0.5)), _fill)) x,
        ];
        final line = inset(
          Rect.fromLTRB(lined.first + 0.0, 0, lined.last + 1.0, 1),
        );
        expect(line.start, moreOrLessEquals(start + 20, epsilon: 1));
        expect(line.end, moreOrLessEquals(end + 16, epsilon: 1));

        final finger = await tester.startGesture(Offset(4, row.center.dy));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        shown = await pixels();
        for (final x in [2.0, _screen.width - 2]) {
          expect(
            _reads(shown.at(Offset(x, row.center.dy)), _press),
            isTrue,
            reason: 'pressed at $x',
          );
        }
        await finger.up();
        await tester.settleMotion();
      });
    }

    testWidgets('a plain row opens on actions that stand in the safe area, '
        '${direction.name}', (tester) async {
      _sideways(tester);
      var trashed = 0;
      // Where the two actions and the title of the open row stand, from the
      // trailing edge.
      Future<List<double>> open(EdgeInsets padding) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _app(
            direction: direction,
            padding: padding,
            GlassSliverListSection(
              layout: GlassListLayout.plain,
              itemCount: 1,
              itemBuilder: (context, i) => GlassSwipeActions(
                trailing: [
                  GlassSwipeAction(title: 'Trash', onPressed: () => trashed++),
                  GlassSwipeAction(title: 'Flag', onPressed: () {}),
                ],
                child: const GlassListRow(title: Text('Row')),
              ),
            ),
          ),
        );
        final rest = tester.getCenter(find.text('Row')).dx;
        await tester.swipeGlassRow(find.text('Row'));
        return [
          for (final title in ['Trash', 'Flag'])
            inset(tester.getRect(find.text(title))).end,
          (tester.getCenter(find.text('Row')).dx - rest).abs(),
        ];
      }

      final bare = await open(EdgeInsets.zero);
      final beside = await open(_safe);
      for (final (i, place) in beside.indexed) {
        expect(place, moreOrLessEquals(bare[i] + end, epsilon: 0.01));
      }
      await tester.tap(find.text('Trash'));
      expect(trashed, 1);
      await tester.settleMotion();
    });

    testWidgets(
      'the marks, the grip and the info button of a grouped row stand '
      'in the safe area, ${direction.name}',
      (tester) async {
        _sideways(tester);
        var told = 0;
        Widget list({required bool editing}) => _app(
          direction: direction,
          GlassListEditing<int>(
            editing: editing,
            child: GlassSliverListSection(
              layout: GlassListLayout.grouped,
              ids: const [0, 1],
              itemCount: 2,
              onReorderItem: (_, _) {},
              itemBuilder: (context, i) => GlassListRow(
                title: Text('Row $i'),
                accessories: [
                  GlassListAccessory.delete(onPressed: () {}),
                  const GlassListAccessory.reorder(),
                  GlassListAccessory.detail(onPressed: () => told++),
                ],
              ),
            ),
          ),
        );
        await tester.pumpWidget(list(editing: false));
        final info = tester.getRect(
          find.bySemanticsLabel(RegExp('More info')).first,
        );
        expect(inset(info).end, greaterThanOrEqualTo(end - 1));
        await tester.tapAt(info.center);
        expect(told, 1);

        await tester.pumpWidget(list(editing: true));
        await tester.settleMotion();
        final delete = tester.getRect(
          find.bySemanticsLabel(RegExp('Delete')).first,
        );
        final grip = tester.getRect(
          find.bySemanticsLabel(RegExp('Reorder')).first,
        );
        expect(inset(delete).start, greaterThanOrEqualTo(start - 1));
        expect(inset(grip).end, greaterThanOrEqualTo(end - 1));
        expect(
          inset(tester.getRect(find.text('Row 0'))).start,
          moreOrLessEquals(start + 60),
        );
      },
    );
  }

  testWidgets('a plain row goes under a section index and keeps what it holds '
      'beside it', (tester) async {
    _sideways(tester);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: _screen, padding: _safe),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GlassTestScope(
            child: GlassSectionIndex(
              titles: const ['A'],
              child: CustomScrollView(
                slivers: [
                  GlassSliverListSection(
                    layout: GlassListLayout.plain,
                    header: const Text('A'),
                    itemCount: 1,
                    itemBuilder: (context, i) =>
                        const GlassListRow(title: Text('Ann')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final row = tester.getRect(find.byType(GlassListRow));
    expect((row.left, row.right), (0, _screen.width));
  });
}
