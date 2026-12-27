import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// The rows of each section: the middle one is far longer than the window.
const _counts = [2, 30, 2];

final _order = [
  for (final (section, count) in _counts.indexed) ...[
    'All $section',
    for (var row = 0; row < count; row++) 'Row $section.$row',
  ],
];

Widget _header(int section) => Row(
  children: [
    Expanded(child: Text('Section $section')),
    GlassButton.plain(onPressed: () {}, child: Text('All $section')),
  ],
);

Widget _row(int section, int row, {bool pressed = true}) => GlassListRow(
  title: Text('Row $section.$row'),
  onPressed: pressed ? () {} : null,
);

Widget _listSection(int section, {bool Function(int row)? pressed}) =>
    GlassSliverListSection(
      layout: GlassListLayout.plain,
      header: _header(section),
      itemCount: _counts[section],
      itemBuilder: (_, row) =>
          _row(section, row, pressed: pressed?.call(row) ?? true),
    );

Widget _pinnedSection(int section, {required bool built}) => GlassPinnedSection(
  header: SizedBox(height: 44, child: _header(section)),
  slivers: [
    if (built)
      SliverList.builder(
        itemCount: _counts[section],
        itemBuilder: (_, row) => _row(section, row),
      )
    else
      SliverToBoxAdapter(
        child: Column(
          children: [
            for (var row = 0; row < _counts[section]; row++) _row(section, row),
          ],
        ),
      ),
  ],
);

Widget _page(ScrollController scroll, List<Widget> slivers, {bool bar = true}) {
  final view = Builder(
    builder: (context) => CustomScrollView(
      controller: scroll,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        ),
        ...slivers,
      ],
    ),
  );
  return GlassTestApp(
    home: bar
        ? GlassPageScaffold(
            navigationBar: const GlassNavigationBar(
              largeTitle: Text('Library'),
            ),
            child: view,
          )
        : view,
  );
}

String? _focused() {
  String? text;
  void look(Element element) {
    if (element.widget case Text(:final data?)
        when text == null && !data.startsWith('Section')) {
      text = data;
    }
    element.visitChildren(look);
  }

  look(FocusManager.instance.primaryFocus!.context! as Element);
  return text;
}

Future<void> _press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool shift = false,
}) async {
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.settleMotion();
}

Future<void> _focus(WidgetTester tester, String text) async {
  Focus.of(tester.element(find.text(text))).requestFocus();
  await tester.settleMotion();
}

const _keys = [
  ('Tab', LogicalKeyboardKey.tab, false, true),
  ('the down arrow', LogicalKeyboardKey.arrowDown, false, true),
  ('Shift+Tab', LogicalKeyboardKey.tab, true, false),
  ('the up arrow', LogicalKeyboardKey.arrowUp, false, false),
];

void main() {
  for (final (kind, section) in [
    ('plain list sections', _listSection),
    (
      'pinned sections of a lazy list',
      (int section) => _pinnedSection(section, built: true),
    ),
    (
      'pinned sections of one box',
      (int section) => _pinnedSection(section, built: false),
    ),
  ]) {
    for (final bar in [false, true]) {
      for (final (name, key, shift, forward) in _keys) {
        testWidgets('$name goes through $kind in their order '
            '${bar ? 'under a bar' : 'in a bare scroll view'}, clear of the '
            'header that pins', (tester) async {
          GlassTestWindows.iPhone.apply(tester);
          final scroll = ScrollController();
          addTearDown(scroll.dispose);
          await tester.pumpWidget(
            _page(scroll, [for (var i = 0; i < 3; i++) section(i)], bar: bar),
          );
          await tester.settleMotion();
          final order = forward ? _order : _order.reversed.toList();
          if (!forward) {
            scroll.jumpTo(scroll.position.maxScrollExtent);
            await tester.settleMotion();
          }
          await _focus(tester, order.first);
          final path = [_focused()];
          for (var i = 1; i < order.length; i++) {
            await _press(tester, key, shift: shift);
            final focus = _focused()!;
            path.add(focus);
            if (focus.startsWith('All')) continue;
            final header = find.text('All ${focus.split(' ').last[0]}');
            expect(
              tester.getRect(find.text(focus)).top,
              greaterThanOrEqualTo(tester.getRect(header).bottom),
              reason: '$focus lies under its header',
            );
          }
          expect(path, order);
        });
      }
    }
  }

  for (final (name, shift, row) in [
    ('Tab', false, 'Row 1.9'),
    ('Shift+Tab', true, 'Row 1.8'),
  ]) {
    testWidgets('$name goes on to the row beside a header that has the focus '
        'where it pins', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        _page(scroll, [for (var i = 0; i < 3; i++) _listSection(i)]),
      );
      scroll.jumpTo(700);
      await tester.settleMotion();
      await _focus(tester, 'All 1');
      expect(scroll.offset, 700);
      final header = FocusManager.instance.primaryFocus!.rect;
      expect(
        tester.getCenter(find.text('Row 1.8')).dy,
        inInclusiveRange(header.top, header.bottom),
      );

      await _press(tester, LogicalKeyboardKey.tab, shift: shift);

      expect(_focused(), row);
    });
  }

  testWidgets('a header that pins comes next where no row under it takes the '
      'focus', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    for (final (key, shift) in [
      (LogicalKeyboardKey.arrowUp, false),
      (LogicalKeyboardKey.tab, true),
    ]) {
      await tester.pumpWidget(
        _page(scroll, [
          _listSection(0),
          _listSection(1, pressed: (row) => row == 25),
          _listSection(2),
        ]),
      );
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.settleMotion();
      await _focus(tester, 'Row 1.25');

      await _press(tester, key, shift: shift);

      expect(_focused(), 'All 1');
    }
  });
}
