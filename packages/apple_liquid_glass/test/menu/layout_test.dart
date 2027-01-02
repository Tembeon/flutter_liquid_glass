import 'dart:convert';

import 'package:apple_liquid_glass/src/motion_laws/menu_layout.dart';
import 'package:apple_liquid_glass/src/raw/menu_content.dart';
import 'package:apple_liquid_glass/src/raw/menu_entries.dart';
import 'package:apple_liquid_glass/src/raw/menu_layout_delegate.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';
import 'menu_stage.dart';

final _layout =
    (jsonDecode(Fixtures.read('$menuApiFixtures/layout.json'))
            as Map<String, Object?>)['layout']!
        as Map<String, Object?>;

const _sort = GlassMenuSection(
  title: 'Sort by',
  singleSelection: true,
  children: [
    GlassMenuItem(
      title: 'Name',
      icon: Icon(IconData(1)),
      state: GlassMenuItemState.on,
    ),
    GlassMenuItem(title: 'Date', icon: Icon(IconData(2))),
    GlassMenuItem(title: 'Size', icon: Icon(IconData(3))),
  ],
);

const _rich1 = <GlassMenuEntry>[
  _sort,
  GlassMenuSection(
    children: [
      GlassMenuItem(
        title: 'Show hidden',
        icon: Icon(IconData(4)),
        state: GlassMenuItemState.on,
      ),
      GlassMenuItem(
        title: 'Mixed state',
        icon: Icon(IconData(5)),
        state: GlassMenuItemState.mixed,
      ),
    ],
  ),
  GlassMenuSection(
    children: [
      GlassMenuItem(
        title: 'With subtitle',
        subtitle: 'A second line of detail',
        icon: Icon(IconData(6)),
      ),
      GlassMenuItem(
        title: 'Disabled row',
        icon: Icon(IconData(7)),
        enabled: false,
      ),
      GlassMenuItem(
        title: 'Delete',
        icon: Icon(IconData(8)),
        destructive: true,
      ),
    ],
  ),
];

const _rich2 = <GlassMenuEntry>[
  GlassMenuSection(
    title: 'Color',
    palette: true,
    children: [
      GlassMenuItem(title: 'Red', icon: Icon(IconData(1))),
      GlassMenuItem(title: 'Orange', icon: Icon(IconData(1))),
      GlassMenuItem(title: 'Green', icon: Icon(IconData(1))),
      GlassMenuItem(title: 'Blue', icon: Icon(IconData(1)), state: .on),
      GlassMenuItem(title: 'Purple', icon: Icon(IconData(1))),
    ],
  ),
  GlassMenuSection(
    elementSize: .small,
    children: [
      GlassMenuItem(title: 'Cut', icon: Icon(IconData(2))),
      GlassMenuItem(title: 'Copy', icon: Icon(IconData(2))),
      GlassMenuItem(title: 'Paste', icon: Icon(IconData(2))),
      GlassMenuItem(title: 'Share', icon: Icon(IconData(2))),
    ],
  ),
  GlassMenuSection(
    elementSize: .medium,
    children: [
      GlassMenuItem(title: 'Bold', icon: Icon(IconData(3))),
      GlassMenuItem(title: 'Italic', icon: Icon(IconData(3))),
      GlassMenuItem(title: 'Underline', icon: Icon(IconData(3))),
    ],
  ),
  GlassMenuSection(
    title: 'Inline submenu',
    children: [
      GlassMenuItem(title: 'Inline one'),
      GlassMenuItem(title: 'Inline two'),
    ],
  ),
  GlassMenuItem(title: 'Plain row', icon: Icon(IconData(4))),
];

final _sub = submenuEntries();

void main() {
  group('layout (device view tree)', () {
    test('the measured metrics match layout.json', () {
      final layout = _layout;
      const m = GlassMenuMetrics.ios;
      expect(m.width, layout['menu_width']);
      expect(m.rowHeight, layout['row_height']);
      expect(m.subtitleRowHeight, layout['row_height_with_subtitle']);
      expect(m.topInset, layout['top_inset']);
      expect(
        m.maxHeight,
        (layout['max_height']! as Map<String, Object?>)['value'],
      );
      final header = layout['section_header']! as Map<String, Object?>;
      expect(m.headerHeight, header['height']);
    });

    test('titles of the default size keep the measured metrics', () {
      const m = GlassMenuMetrics.ios;
      expect(m.scaled(titleSize: 17, availableWidth: 402), same(m));
      expect(m.scaled(titleSize: 14, availableWidth: 402), same(m));
    });

    test('at the third accessibility text size the menu is 370 wide on a '
        'phone, its rows 96.67 tall and a plain title 314 wide', () {
      final m = GlassMenuMetrics.ios.scaled(
        titleSize: 40,
        availableWidth: 402,
      );
      expect(m.width, 370);
      expect(m.rowHeight, closeTo(96.67, 1e-9));
      expect(m.plainTitleStart, 28);
      expect(m.titleEnd - m.plainTitleStart, 314);
      expect(m.width - m.chevronCenter, closeTo(45, 0.1));

      final layout = MenuLayout.build(
        menuSpecs(_rich1, loadingLabel: 'Loading...'),
        metrics: m,
      );
      expect(layout.width, 370);
      for (final target in layout.targets) {
        expect(target.rect.right, lessThanOrEqualTo(370));
      }
    });

    test('the chevron and the checkmark grow with the title, the chevron goes '
        'in from the edge, and a title ends 4 points before it', () {
      for (final (titleSize, fromEdge, width) in [
        (17.0, 31.0, 9.33),
        (23.0, 35.0, 12.7),
        (28.0, 37.5, 15.0),
        (40.0, 45.0, 22.0),
        (53.0, 53.0, 30.0),
      ]) {
        final m = GlassMenuMetrics.ios.scaled(
          titleSize: titleSize,
          availableWidth: 402,
        );
        final reason = '$titleSize';
        expect(m.width - m.chevronCenter, closeTo(fromEdge, 0.35));
        expect(m.chevronSize.width, closeTo(width, 0.75), reason: reason);
        final layout = MenuLayout.build(
          menuSpecs(const [
            GlassSubmenu(title: 'More', children: []),
          ], loadingLabel: 'Loading...'),
          metrics: m,
          header: menuRowSpec(const GlassSubmenu(title: 'Up', children: [])),
        );
        for (final element in layout.elements) {
          expect(
            m.chevronCenter - m.chevronSize.width / 2 - element.titleEnd,
            closeTo(4, 1e-9),
            reason: reason,
          );
        }
      }
      final m = GlassMenuMetrics.ios.scaled(
        titleSize: 33,
        availableWidth: 402,
      );
      expect(m.chevronSize.height, closeTo(25.33, 0.05));
      expect(m.checkSize.width, closeTo(27, 0.4));
      expect(m.checkSize.height, closeTo(24.33, 0.4));
    });

    test('a title beside a checkmark keeps its distance from it as both '
        'grow', () {
      double gap(GlassMenuMetrics m, double titleStart) =>
          titleStart - m.selectionCheckCenter - m.checkSize.width / 2;
      const m = GlassMenuMetrics.ios;
      for (final titleSize in [19.0, 23.0, 33.0, 53.0]) {
        final grown = m.scaled(titleSize: titleSize, availableWidth: 402);
        expect(
          gap(grown, grown.selectionOnlyTitleStart),
          closeTo(gap(m, m.selectionOnlyTitleStart), 1e-9),
        );
        expect(
          grown.selectionCheckCenter - grown.checkSize.width / 2,
          greaterThan(m.selectionCheckCenter - m.checkSize.width / 2),
        );
        if (titleSize <= 23) {
          expect(
            grown.selectionImageCenter - 10,
            greaterThan(grown.selectionCheckCenter + grown.checkSize.width / 2),
            reason: 'clear of the glyph',
          );
        }
      }
    });

    test('a title beside a glyph starts at 64, and at 78 where titles are 23 '
        'tall, linearly between', () {
      const m = GlassMenuMetrics.ios;
      double start(double titleSize) =>
          m.scaled(titleSize: titleSize, availableWidth: 402).titleStart;
      expect(start(17), 64);
      expect(start(20), closeTo(71, 1e-9));
      expect(start(23), closeTo(78, 1e-9));
    });

    test('the menu keeps 250 below the accessibility sizes and takes the '
        'space less 16 a side at them, and narrows to that space where it is '
        'wider', () {
      const m = GlassMenuMetrics.ios;
      expect(m.scaled(titleSize: 19, availableWidth: 402).width, 250);
      expect(m.scaled(titleSize: 23, availableWidth: 402).width, 250);
      expect(m.scaled(titleSize: 28, availableWidth: 402).width, 370);
      expect(m.scaled(titleSize: 53, availableWidth: 402).width, 370);
      expect(m.scaled(titleSize: 53, availableWidth: 1200).width, 1168);
      for (final titleSize in [14.0, 17.0, 23.0, 53.0]) {
        double width(double room) =>
            m.scaled(titleSize: titleSize, availableWidth: room).width;
        expect(width(200), 168, reason: '$titleSize');
        expect(width(100), 160, reason: '$titleSize');
      }
      expect(m.scaled(titleSize: 17, availableWidth: 282), same(m));
    });

    test('a narrow menu keeps every element inside it', () {
      for (final titleSize in [17.0, 23.0, 40.0, 53.0, 80.0]) {
        for (final room in [160.0, 200.0, 260.0]) {
          final metrics = GlassMenuMetrics.ios.scaled(
            titleSize: titleSize,
            availableWidth: room,
          );
          for (final kind in GlassMenuElementSize.values) {
            for (final palette in [false, true]) {
              final layout = MenuLayout.build(
                menuSpecs([
                  GlassMenuSection(
                    elementSize: kind,
                    palette: palette,
                    children: const [
                      GlassMenuItem(title: 'A', state: GlassMenuItemState.on),
                      GlassMenuItem(title: 'B', icon: SizedBox()),
                      GlassMenuItem(title: 'C'),
                      GlassMenuItem(title: 'D'),
                      GlassMenuItem(title: 'E'),
                    ],
                  ),
                  const GlassMenuDivider(),
                  const GlassMenuItem(title: 'F'),
                ], loadingLabel: 'Loading...'),
                metrics: metrics,
              );
              for (final element in layout.elements) {
                final reason = '$titleSize $room $kind $palette $element';
                expect(
                  element.rect.left,
                  greaterThanOrEqualTo(0),
                  reason: reason,
                );
                expect(
                  element.rect.right,
                  lessThanOrEqualTo(layout.width + 1e-6),
                  reason: reason,
                );
                expect(
                  element.titleEnd - element.titleStart,
                  greaterThanOrEqualTo(0),
                  reason: reason,
                );
              }
            }
          }
        }
      }
    });

    testWidgets('while a group loads its titles stand beside the icons it may '
        'bring, and at the accessibility sizes, which show none, at the '
        'start', (tester) async {
      Future<double> start(double titleSize) async {
        late GlassMenuLayoutDelegate layout;
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(textScaler: .linear(titleSize / 17)),
            child: Builder(
              builder: (context) {
                layout = const GlassMenuRowsLayout().resolve(context, 402);
                return const SizedBox();
              },
            ),
          ),
        );
        final card = GlassMenuCard(
          specs: menuSpecs([
            const GlassMenuItem(title: 'Plain', icon: SizedBox()),
            GlassMenuDeferred(() async => const <GlassMenuEntry>[]),
          ], loadingLabel: 'Loading...'),
          heightOf: (_) => null,
        );
        return layout.layOut(card).elements.first.titleStart;
      }

      expect(await start(17), 64);
      expect(await start(40), 28);
    });

    test('a header, a selection column, its gaps and a subtitle row lay out as '
        'on the device', () {
      final layout = MenuLayout.build(
        menuSpecs(_rich1, loadingLabel: 'Loading...'),
      );
      expect(elementRect(layout, 'Sort by').top, 0);
      final tops = {
        'Name': 38.33,
        'Date': 80.33,
        'Size': 122.33,
        'Show hidden': 185.33,
        'Mixed state': 227.33,
        'With subtitle': 290.33,
        'Disabled row': 350.33,
        'Delete': 392.33,
      };
      for (final MapEntry(key: title, value: top) in tops.entries) {
        expect(
          elementRect(layout, title).top,
          moreOrLessEquals(top, epsilon: 0.02),
          reason: title,
        );
      }
      expect(elementRect(layout, 'With subtitle').height, 60);
      expect(layout.height, moreOrLessEquals(444.33, epsilon: 0.02));
      final name = layout.elements.firstWhere(
        (MenuPlaced e) =>
            e.entry is GlassMenuItem &&
            (e.entry! as GlassMenuItem).title == 'Name',
      );
      expect(name.checkCenter, moreOrLessEquals(27.7, epsilon: 0.05));
      expect(name.imageCenter, 55);
      expect(name.titleStart, 79);
      expect(name.titleEnd - name.titleStart, 143);
      final header = layout.elements.firstWhere(
        (MenuPlaced e) => e.kind == MenuPlacedKind.header,
      );
      expect(header.titleStart, 43);
      final separators = layout.elements.where(
        (MenuPlaced e) => e.kind == MenuPlacedKind.separator,
      );
      expect(separators.length, 2);
      expect(
        separators.first.rect.center.dy,
        moreOrLessEquals(164.33 + 10.5, epsilon: 0.02),
      );
      expect(separators.first.rect.left, 24);
      expect(separators.first.rect.right, 226);
      final disabled = layout.targets.where(
        (MenuTarget t) => (t.entry! as GlassMenuItem).title == 'Disabled row',
      );
      expect(disabled, isEmpty, reason: 'a disabled row takes no touch');
    });

    test('a palette, small and medium cells and an inline header lay out as on '
        'the device', () {
      final layout = MenuLayout.build(
        menuSpecs(_rich2, loadingLabel: 'Loading...'),
      );
      final palette = layout.elements
          .where((MenuPlaced e) => e.kind == MenuPlacedKind.palette)
          .toList();
      expect(palette.length, 5);
      const xs = <double>[18.33, 61, 103.67, 146.33, 189];
      for (var i = 0; i < 5; i++) {
        expect(palette[i].rect.left, moreOrLessEquals(xs[i], epsilon: 0.03));
        expect(palette[i].rect.top, moreOrLessEquals(28.33, epsilon: 0.02));
        expect(palette[i].rect.width, moreOrLessEquals(42.67, epsilon: 0.01));
        expect(palette[i].rect.height, 54);
      }
      final small = layout.elements
          .where((MenuPlaced e) => e.kind == MenuPlacedKind.small)
          .toList();
      expect(small.first.rect.left, 8);
      expect(small.first.rect.top, moreOrLessEquals(82.33, epsilon: 0.02));
      expect(small.first.rect.width, moreOrLessEquals(58.33, epsilon: 0.2));
      expect(small.first.rect.height, moreOrLessEquals(51.67, epsilon: 0.01));
      final medium = layout.elements
          .where((MenuPlaced e) => e.kind == MenuPlacedKind.medium)
          .toList();
      expect([for (final e in medium) e.rect.left], [8, 86, 164]);
      expect(medium.first.rect.top, moreOrLessEquals(135, epsilon: 0.02));
      expect(
        elementRect(layout, 'Inline submenu').top,
        moreOrLessEquals(213, epsilon: 0.02),
      );
      expect(
        elementRect(layout, 'Inline one').top,
        moreOrLessEquals(251.33, epsilon: 0.02),
      );
      expect(
        elementRect(layout, 'Plain row').top,
        moreOrLessEquals(356.33, epsilon: 0.02),
      );
      expect(layout.height, moreOrLessEquals(408.33, epsilon: 0.02));
      final inline = layout.elements.firstWhere(
        (MenuPlaced e) =>
            e.entry is GlassMenuItem &&
            (e.entry! as GlassMenuItem).title == 'Inline one',
      );
      final plain = layout.elements.firstWhere(
        (MenuPlaced e) =>
            e.entry is GlassMenuItem &&
            (e.entry! as GlassMenuItem).title == 'Plain row',
      );
      expect(inline.titleStart, 28);
      expect(plain.titleStart, 64);
      expect(plain.imageCenter, 40);
    });

    test('cells start at the list top: a menu of small cells is one cell '
        'tall, and a fourth medium element is a row under the cells', () {
      final small = MenuLayout.build(
        menuSpecs(const [
          GlassMenuSection(
            elementSize: .small,
            children: [
              GlassMenuItem(title: 'Cut', icon: Icon(IconData(2))),
              GlassMenuItem(title: 'Copy', icon: Icon(IconData(2))),
              GlassMenuItem(title: 'Paste', icon: Icon(IconData(2))),
              GlassMenuItem(title: 'Share', icon: Icon(IconData(2))),
            ],
          ),
        ], loadingLabel: 'Loading...'),
      );
      expect(small.height, moreOrLessEquals(51.67, epsilon: 0.01));
      expect(
        small.elements
            .firstWhere((e) => e.kind == MenuPlacedKind.small)
            .rect
            .top,
        0,
      );
      final medium = MenuLayout.build(
        menuSpecs(const [
          GlassMenuSection(
            elementSize: .medium,
            children: [
              GlassMenuItem(title: 'Bold', icon: Icon(IconData(3))),
              GlassMenuItem(title: 'Italic', icon: Icon(IconData(3))),
              GlassMenuItem(title: 'Underline', icon: Icon(IconData(3))),
              GlassMenuItem(title: 'Strike', icon: Icon(IconData(3))),
            ],
          ),
          GlassMenuItem(title: 'Plain row'),
        ], loadingLabel: 'Loading...'),
      );
      final cells = medium.elements
          .where((e) => e.kind == MenuPlacedKind.medium)
          .toList();
      expect(cells, hasLength(3));
      expect(cells.first.rect.top, 0);
      final strike = elementRect(medium, 'Strike');
      expect(strike.top, 77);
      expect(strike.height, 42);
      expect(
        elementRect(medium, 'Plain row').top,
        moreOrLessEquals(77 + 42 + 21, epsilon: 0.02),
      );
    });

    test('only the first row of a cell group is cells, the rest ordinary '
        'rows; fewer cells share the row to a third of a point', () {
      List<Rect> cellsOf(MenuLayout layout, MenuPlacedKind kind) => [
        for (final e in layout.elements)
          if (e.kind == kind) e.rect,
      ];
      MenuLayout group(GlassMenuElementSize size, int count) =>
          MenuLayout.build(
            menuSpecs([
              GlassMenuSection(
                elementSize: size,
                children: [
                  for (var i = 0; i < count; i++)
                    GlassMenuItem(title: 'E$i', icon: const Icon(IconData(3))),
                ],
              ),
            ], loadingLabel: 'Loading...'),
          );
      final five = group(.medium, 5);
      expect(cellsOf(five, MenuPlacedKind.medium), hasLength(3));
      expect(elementRect(five, 'E3').height, 42);
      expect(elementRect(five, 'E4').top, elementRect(five, 'E3').bottom);
      final smallFive = group(.small, 5);
      expect(cellsOf(smallFive, MenuPlacedKind.small), hasLength(4));
      expect(elementRect(smallFive, 'E4').height, 42);
      expect(
        [
          for (final r in cellsOf(group(.small, 4), MenuPlacedKind.small))
            r.width,
        ],
        [
          moreOrLessEquals(58.33, epsilon: 0.01),
          moreOrLessEquals(58.33, epsilon: 0.01),
          moreOrLessEquals(58.33, epsilon: 0.01),
          moreOrLessEquals(59, epsilon: 0.01),
        ],
      );
      expect(
        [
          for (final r in cellsOf(group(.medium, 2), MenuPlacedKind.medium))
            r.width,
        ],
        [117, 117],
      );
      expect(
        [
          for (final r in cellsOf(group(.medium, 1), MenuPlacedKind.medium))
            r.width,
        ],
        [234],
      );
    });

    test('groups stand their insets apart around one hairline: cells to '
        'rows 11, rows to cells 11, rows to a titled section 11 to its '
        'header', () {
      MenuLayout build(List<GlassMenuEntry> entries) =>
          MenuLayout.build(menuSpecs(entries, loadingLabel: 'Loading...'));
      const cells = GlassMenuSection(
        elementSize: .small,
        children: [
          GlassMenuItem(title: 'S0', icon: Icon(IconData(2))),
          GlassMenuItem(title: 'S1', icon: Icon(IconData(2))),
        ],
      );
      const rows = GlassMenuSection(
        children: [
          GlassMenuItem(title: 'R0'),
          GlassMenuItem(title: 'R1'),
        ],
      );
      final cellsThenRows = build(const [cells, rows]);
      expect(
        elementRect(cellsThenRows, 'R0').top -
            elementRect(cellsThenRows, 'S0').bottom,
        moreOrLessEquals(11, epsilon: 0.01),
      );
      final rowsThenCells = build(const [rows, cells]);
      expect(
        elementRect(rowsThenCells, 'S0').top -
            elementRect(rowsThenCells, 'R1').bottom,
        moreOrLessEquals(11, epsilon: 0.01),
      );
      final rowsThenTitled = build(const [
        rows,
        GlassMenuSection(
          title: 'Sort',
          children: [GlassMenuItem(title: 'T0')],
        ),
      ]);
      final header = rowsThenTitled.elements.firstWhere(
        (e) => e.kind == MenuPlacedKind.header,
      );
      expect(
        header.rect.top - elementRect(rowsThenTitled, 'R1').bottom,
        moreOrLessEquals(11, epsilon: 0.01),
      );
    });

    test('a submenu card: header 62, rows after the inset', () {
      final layout = MenuLayout.build(
        menuSpecs(
          (_sub[2] as GlassSubmenu).children,
          loadingLabel: 'Loading...',
        ),
        header: menuRowSpec(_sub[2]),
      );
      expect(elementRect(layout, 'More').height, 62);
      expect(elementRect(layout, 'Sub one').top, 72);
      expect(layout.height, moreOrLessEquals(208, epsilon: 0.5));
      expect(layout.targets.first.kind, MenuTargetKind.back);
      expect(
        layout.targets.last.kind,
        MenuTargetKind.submenu,
        reason: 'Deeper opens the next card',
      );
    });

    test('the title of a submenu wraps in its row and in the header of its '
        'card, to the lines the row may take, and ends before the chevron', () {
      const submenu = GlassSubmenu(title: 'More', children: []);
      final widths = <double>[];
      ({int lines, double height}) text(
        String _,
        MenuTextPart part,
        double width,
        int maxLines,
      ) {
        widths.add(width);
        return (lines: 3, height: part == .header ? 60 : 0);
      }

      for (final (most, lines) in [(null, 3), (2, 2), (1, 1)]) {
        final list = MenuLayout.build(
          menuSpecs([
            GlassMenuSection(maxTitleLines: most, children: const [submenu]),
          ], loadingLabel: 'Loading...'),
          measure: text,
        );
        final row = list.elements.single;
        final target = list.targets.single;
        expect(row.rect.height, 42 + (lines - 1) * 20);
        expect(row.maxLines, most ?? 3);
        expect(target.maxLines, most ?? 3);
        expect(row.titleEnd, 219 - 9.33 / 2 - 4);

        final card = MenuLayout.build(
          menuSpecs(const [
            GlassMenuItem(title: 'One'),
          ], loadingLabel: 'Loading...'),
          header: menuRowSpec(submenu),
          headerLines: target.maxLines,
          measure: text,
        );
        final header = card.elements.first;
        expect(header.rect.height, 62 + (lines - 1) * 20);
        expect(header.maxLines, most ?? 3);
        expect(header.titleEnd, row.titleEnd);
        expect(widths, contains(header.titleEnd - header.titleStart));
        expect(card.targets.first.rect, header.rect);
        expect(card.elements.last.rect.top, header.rect.bottom + 10);
      }
    });

    test('a selection column without glyphs starts every title at 43', () {
      final layout = MenuLayout.build(
        menuSpecs(
          const [
            GlassMenuItem(title: 'On', state: GlassMenuItemState.on),
            GlassMenuItem(title: 'Off'),
          ],
          loadingLabel: 'Loading...',
        ),
      );
      for (final row in layout.elements) {
        expect(row.titleStart, 43);
        expect(row.titleEnd - row.titleStart, 179);
      }
    });

    group('a loading or free-form row in a section of cells', () {
      const share = GlassMenuItem(title: 'Share', icon: Icon(IconData(1)));
      final more = GlassMenuDeferred(() async => const [share]);
      final slider = GlassMenuWidget(
        height: 50,
        builder: (_) => const SizedBox(),
      );
      MenuLayout section(
        List<GlassMenuEntry> children, {
        GlassMenuElementSize size = .large,
        bool palette = false,
        List<GlassMenuEntry>? answer,
      }) => MenuLayout.build(
        menuSpecs(
          [
            GlassMenuSection(
              elementSize: size,
              palette: palette,
              children: children,
            ),
            const GlassMenuItem(title: 'Delete'),
          ],
          loadingLabel: 'Loading...',
          resolve: (_) => answer,
        ),
      );
      double near(double value) => (value * 100).roundToDouble() / 100;
      List<(MenuPlacedKind, double, double)> rows(MenuLayout layout) => [
        for (final element in layout.elements)
          (element.kind, near(element.rect.top), near(element.rect.height)),
      ];

      for (final (size, palette, kind, top, cell) in [
        (GlassMenuElementSize.small, false, MenuPlacedKind.small, 0.0, 51.67),
        (GlassMenuElementSize.medium, false, MenuPlacedKind.medium, 0.0, 77.0),
        (GlassMenuElementSize.large, true, MenuPlacedKind.palette, 10.0, 54.0),
      ]) {
        test('stands under the ${kind.name} cells', () {
          final layout = section(
            [more, share, slider],
            size: size,
            palette: palette,
          );
          final under = top + cell;
          expect(rows(layout), [
            (kind, top, cell),
            (MenuPlacedKind.loading, near(under), 42.0),
            (MenuPlacedKind.widget, near(under + 42), 50.0),
            (MenuPlacedKind.separator, near(under + 102), 1.0),
            (MenuPlacedKind.row, near(under + 113), 42.0),
          ]);
          expect(near(layout.height), near(under + 165));
        });

        test('stands alone as in a list until ${kind.name} cells come', () {
          expect(
            rows(section([more], size: size, palette: palette)),
            rows(section([more])),
          );
          expect(
            rows(
              section([more], size: size, palette: palette, answer: [share]),
            ),
            rows(section([share], size: size, palette: palette)),
          );
        });
      }
    });

    test('a loading deferred group is one 42 pt row', () {
      final layout = MenuLayout.build(
        menuSpecs(
          [
            const GlassMenuItem(title: 'Copy', icon: Icon(IconData(1))),
            GlassMenuDeferred(() async => const []),
          ],
          loadingLabel: 'Loading...',
          resolve: (GlassMenuDeferred deferred) => null,
        ),
      );
      expect(layout.loading, isTrue);
      expect(layout.height, 104);
      final loading = layout.elements.last;
      expect(loading.kind, MenuPlacedKind.loading);
      expect(loading.imageCenter, 40);
      expect(loading.titleStart, 64);
    });

    test('a title wraps to three lines by default, a subtitle wraps too', () {
      final layout = MenuLayout.build(
        menuSpecs(
          const [
            GlassMenuItem(title: 'A 1'),
            GlassMenuItem(title: 'B 2'),
            GlassMenuItem(title: 'C 3'),
            GlassMenuItem(title: 'D 5'),
            GlassMenuItem(title: 'E 1', subtitle: 'e 1'),
            GlassMenuItem(title: 'F 2', subtitle: 'f 2'),
            GlassMenuItem(title: 'G 3', subtitle: 'g 3'),
            GlassMenuSection(
              maxTitleLines: 1,
              children: [GlassMenuItem(title: 'H 2')],
            ),
          ],
          loadingLabel: 'Loading...',
        ),
        measure: (text, _, _, _) =>
            (lines: int.parse(text.split(' ').last), height: 0),
      );
      expect(elementRect(layout, 'A 1').height, 42);
      expect(elementRect(layout, 'B 2').height, 62);
      expect(elementRect(layout, 'C 3').height, 82);
      expect(elementRect(layout, 'D 5').height, 82);
      expect(elementRect(layout, 'E 1').height, 60);
      expect(elementRect(layout, 'F 2').height, 98);
      expect(elementRect(layout, 'G 3').height, 136);
      expect(elementRect(layout, 'H 2').height, 42);
    });

    test('at the accessibility sizes a title wraps to as many lines as it '
        'takes; below them to three', () {
      List<int> limits(double titleSize) {
        final asked = <int>[];
        MenuLayout.build(
          menuSpecs(const [
            GlassMenuItem(title: 'A 5'),
          ], loadingLabel: 'Loading...'),
          metrics: GlassMenuMetrics.ios.scaled(
            titleSize: titleSize,
            availableWidth: 402,
          ),
          measure: (_, _, _, maxLines) {
            asked.add(maxLines);
            return (lines: 5, height: 0);
          },
        );
        return asked;
      }

      expect(limits(23), everyElement(3));
      expect(limits(28), everyElement(greaterThan(5)));
    });

    test('an upward menu reverses groups and rows, a fixed order does not', () {
      final up = MenuLayout.build(
        menuSpecs(_rich1, loadingLabel: 'Loading...'),
        reversed: true,
      );
      expect(
        elementRect(up, 'Delete').top,
        lessThan(elementRect(up, 'Name').top),
      );
      expect(
        elementRect(up, 'Sort by').top,
        lessThan(elementRect(up, 'Size').top),
      );
      final content = MenuContent(onChanged: ({required bool animate}) {});
      content.entries = _rich1;
      content.order = GlassMenuOrder.fixed;
      final fixed = content.root(reversed: true);
      expect(
        elementRect(fixed, 'Name').top,
        lessThan(elementRect(fixed, 'Delete').top),
      );
    });

    test('right to left mirrors the cells', () {
      final layout = MenuLayout.build(
        menuSpecs(_rich2, loadingLabel: 'Loading...'),
        textDirection: TextDirection.rtl,
      );
      final palette = layout.elements
          .where((MenuPlaced e) => e.kind == MenuPlacedKind.palette)
          .toList();
      expect(
        palette.first.rect.right,
        moreOrLessEquals(250 - 18.33, epsilon: 0.03),
      );
    });
  });
}
