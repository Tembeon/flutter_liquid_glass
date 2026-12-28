import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/src/foundation/menu_metrics.dart';
import 'package:apple_liquid_glass/src/foundation/mirror.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_placed.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_specs.dart';
import 'package:flutter/foundation.dart';

export 'package:apple_liquid_glass/foundation.dart' show GlassMenuMetrics;

/// A text of a menu whose size [MenuLayout.build] asks for.
enum MenuTextPart() {
  /// The title of a row.
  title,

  /// The subtitle of a row.
  subtitle,

  /// The title in the header of a submenu card.
  header,
}

/// The laid out content of one menu card: its height, what it draws and
/// where it reacts to touches.
///
/// See also:
///
///  * [GlassMenuMetrics], the sizes it is laid out with.
///  * [MenuSpec], what [MenuLayout.build] lays out.
///  * [MenuTarget] and [MenuPlaced], its touch places and elements.
@immutable
final class const MenuLayout({
  /// The height of the content.
  required final double height,

  /// The width of the content.
  required final double width,

  /// The places that react to touches.
  final List<MenuTarget> targets = const [],

  /// What the content draws.
  final List<MenuPlaced> elements = const [],

  /// Whether a deferred group is still loading.
  final bool loading = false,
}) {
  /// Creates a layout.
  this;

  /// [rows] rows of [rowHeight] between [inset]s, reversed when
  /// [reversed]: target `i` is row `i`.
  ///
  /// [width], [rowHeight] and [inset] default to [GlassMenuMetrics.width],
  /// [GlassMenuMetrics.rowHeight] and [GlassMenuMetrics.topInset] of
  /// [GlassMenuMetrics.ios].
  factory MenuLayout.uniform(
    int rows, {
    double? width,
    double? rowHeight,
    double? inset,
    bool reversed = false,
  }) {
    const m = GlassMenuMetrics.ios;
    final w = width ?? m.width;
    final row = rowHeight ?? m.rowHeight;
    final pad = inset ?? m.topInset;
    return MenuLayout(
      height: 2 * pad + row * rows,
      width: w,
      targets: [
        for (var i = 0; i < rows; i++)
          MenuTarget(
            rect: Rect.fromLTWH(
              0,
              pad + row * (reversed ? rows - 1 - i : i),
              w,
              row,
            ),
          ),
      ],
    );
  }

  /// Lays out [specs] as the iOS 27 menu does.
  ///
  /// [measure] answers how many lines a text takes in the width and the most
  /// lines given, and how tall they are; without it each takes one. A row whose
  /// text is taller than the measured row, as a script with tall lines is,
  /// grows to it.
  ///
  /// [header] makes it a submenu card under that submenu's header, whose title
  /// wraps to [headerLines] lines, the metrics' where it is null. The header
  /// stays over the rows that scroll under it, so of a card that may be
  /// [tallest], [GlassMenuMetrics.maxHeight] where it is null, it leaves room
  /// for one.
  ///
  /// The entries outside sections are full-width rows; a section carries its
  /// own size and selection. [widgetHeight] answers the height of a free-form
  /// row (keyed by its key or its place). [trailingWidth] answers how wide
  /// [MenuRowSpec.trailing] is, which the titles leave free, up to two thirds
  /// of their room. [reversed] reverses the groups and the rows inside them,
  /// for a menu opening upward; a right-to-left [textDirection] mirrors the
  /// frames.
  factory MenuLayout.build(
    List<MenuSpec> specs, {
    GlassMenuMetrics metrics = GlassMenuMetrics.ios,
    bool reversed = false,
    TextDirection textDirection = TextDirection.ltr,
    MenuRowSpec? header,
    int? headerLines,
    double? tallest,
    ({int lines, double height}) Function(
      String text,
      MenuTextPart part,
      double width,
      int maxLines,
    )?
    measure,
    double? Function(Object key)? widgetHeight,
    double Function(String text)? trailingWidth,
  }) {
    final groups = <_Group>[];
    var loading = false;
    _Group? open;
    var widgetIndex = 0;
    void flush() {
      final group = open;
      if (group != null && group.items.isNotEmpty) groups.add(group);
      open = null;
    }

    void add(
      List<MenuSpec> list,
      MenuSpecSize kind,
      int maxLines, {
      required bool section,
    }) {
      for (final spec in list) {
        switch (spec) {
          case MenuRowSpec():
            (open ??= _Group(kind, maxLines)).items.add(spec);
          case MenuWidgetSpec():
            (open ??= _Group(
              kind,
              maxLines,
            )).items.add(_WidgetSlot(spec, spec.key ?? widgetIndex));
            widgetIndex++;
          case MenuDividerSpec():
            if (!section) flush();
          case MenuLoadingSpec():
            loading = true;
            (open ??= _Group(kind, maxLines)).items.add(spec);
          case MenuSectionSpec():
            flush();
            open = _Group(
              spec.size,
              spec.maxTitleLines ?? metrics.titleLines,
              header: spec.title,
              singleSelection: spec.singleSelection,
            );
            add(
              spec.children,
              spec.size,
              spec.maxTitleLines ?? metrics.titleLines,
              section: true,
            );
            flush();
        }
      }
    }

    add(specs, MenuSpecSize.rows, metrics.titleLines, section: false);
    flush();
    // A group of cells with none yet, such as one still loading, is a list.
    for (final group in groups) {
      if (!group.items.any((item) => item is MenuRowSpec)) {
        group.kind = MenuSpecSize.rows;
      }
    }
    if (reversed) {
      groups.setAll(0, groups.reversed.toList());
      for (final group in groups) {
        if (group.kind == MenuSpecSize.rows) {
          group.items.setAll(0, group.items.reversed.toList());
        }
      }
    }

    var selection = false;
    for (final group in groups) {
      if (group.singleSelection) selection = true;
      if (group.kind != MenuSpecSize.rows) continue;
      for (final item in group.items) {
        if (item is MenuRowSpec && item.marked) selection = true;
      }
    }
    bool imagesOf(_Group group) => group.items.any(
      (Object item) => switch (item) {
        MenuRowSpec(:final hasIcon) => hasIcon,
        MenuLoadingSpec() => metrics.loadingHoldsImages,
        _ => false,
      },
    );
    final m = metrics;
    final width = m.width;
    final check = selection ? m.selectionCheckCenter : null;
    final headerStart = selection ? m.selectionHeaderStart : m.headerStart;

    final elements = <MenuPlaced>[];
    final targets = <MenuTarget>[];
    Rect mirror(Rect r) =>
        textDirection == TextDirection.rtl ? mirroredIn(r, width) : r;
    void place(
      MenuPlaced Function(int target) element, {
      required Rect rect,
      MenuTargetKind? kind,
      bool keepsOpen = false,
      Object? entry,
      int? maxLines,
    }) {
      final index = elements.length;
      var target = -1;
      if (kind != null) {
        target = targets.length;
        targets.add(
          MenuTarget(
            rect: mirror(rect),
            kind: kind,
            keepsOpen: keepsOpen,
            entry: entry,
            element: index,
            maxLines: maxLines,
          ),
        );
      }
      elements.add(element(target));
    }

    void placeCell(MenuRowSpec spec, Rect rect, MenuPlacedKind kind) => place(
      (int target) => MenuPlaced(
        kind: kind,
        rect: mirror(rect),
        entry: spec.entry,
        target: target,
      ),
      kind: _targetKind(spec),
      keepsOpen: spec.keepsOpen,
      entry: spec.entry,
      rect: rect,
    );

    ({int lines, double height}) sizeOf(
      String text,
      MenuTextPart part,
      double width,
      int maxLines,
    ) => switch (measure?.call(text, part, width, maxLines)) {
      (:final lines, :final height) => (
        lines: math.max(1, math.min(lines, maxLines)),
        height: height,
      ),
      null => (lines: 1, height: 0),
    };

    var y = 0.0;
    final besideChevron = math.min(
      m.titleEnd,
      m.chevronCenter - m.chevronSize.width / 2 - _chevronGap,
    );

    // A list row at y, its height returned.
    double placeRow(
      MenuRowSpec item, {
      required double? image,
      required double titleStart,
      required int maxLines,
    }) {
      final room = m.titleEnd - titleStart;
      final titleEnd = switch (item.trailing) {
        final trailing? when trailingWidth != null =>
          m.titleEnd - math.min(trailingWidth(trailing), room * 2 / 3),
        _ when item.submenu => besideChevron,
        _ => m.titleEnd,
      };
      ({int lines, double height}) measured(String text, MenuTextPart part) =>
          sizeOf(text, part, titleEnd - titleStart, maxLines);
      final title = measured(item.title, .title);
      final subtitle = switch (item.subtitle) {
        final text? => measured(text, .subtitle),
        null => null,
      };
      final moreTitle = (title.lines - 1) * m.extraLineHeight;
      final height = subtitle == null
          ? math.max(m.rowHeight + moreTitle, title.height)
          : math.max(
              m.subtitleRowHeight +
                  moreTitle +
                  (subtitle.lines - 1) * m.extraSubtitleLineHeight,
              title.height + m.subtitleGap + subtitle.height,
            );
      final rect = Rect.fromLTWH(0, y, width, height);
      place(
        (int target) => MenuPlaced(
          kind: MenuPlacedKind.row,
          rect: mirror(rect),
          entry: item.entry,
          checkCenter: check,
          imageCenter: image,
          titleStart: titleStart,
          titleEnd: titleEnd,
          maxLines: maxLines,
          target: target,
        ),
        kind: _targetKind(item),
        keepsOpen: item.keepsOpen,
        entry: item.entry,
        maxLines: item.submenu ? maxLines : null,
        rect: rect,
      );
      return height;
    }

    // A free-form row at y, its height returned.
    double placeWidget(_WidgetSlot slot) {
      final _WidgetSlot(:spec, :key) = slot;
      final height = spec.height ?? widgetHeight?.call(key) ?? m.rowHeight;
      elements.add(
        MenuPlaced(
          kind: MenuPlacedKind.widget,
          rect: mirror(Rect.fromLTWH(0, y, width, height)),
          entry: spec.entry,
          titleStart: m.widgetInset,
          titleEnd: width - m.widgetInset,
          key: key,
        ),
      );
      return height;
    }

    // A loading row at y, its height returned.
    double placeLoading(
      MenuLoadingSpec spec, {
      double? check,
      double? image,
      double? titleStart,
    }) {
      elements.add(
        MenuPlaced(
          kind: MenuPlacedKind.loading,
          rect: mirror(Rect.fromLTWH(0, y, width, m.rowHeight)),
          title: spec.title,
          checkCenter: check,
          imageCenter: image ?? m.imageCenter,
          titleStart: titleStart ?? m.titleStart,
          titleEnd: m.titleEnd,
        ),
      );
      return m.rowHeight;
    }

    // The items of a group past its first [cells] rows, which are its cells, as
    // rows under them: more rows, the loading and the free-form ones. Answers
    // whether there are any.
    bool placeUnderCells(List<Object> items, int cells) {
      var left = cells;
      final rows = [
        for (final item in items)
          if (item is! MenuRowSpec || left-- <= 0) item,
      ];
      for (final item in rows) {
        y += switch (item) {
          MenuRowSpec() => placeRow(
            item,
            image: item.hasIcon ? m.imageCenter : null,
            titleStart: item.hasIcon ? m.titleStart : m.plainTitleStart,
            maxLines: 1,
          ),
          MenuLoadingSpec() => placeLoading(item),
          _ => placeWidget(item as _WidgetSlot),
        };
      }
      return rows.isNotEmpty;
    }

    if (header != null) {
      final titleStart = header.hasIcon ? m.titleStart : m.plainTitleStart;
      final maxLines = _headerLinesIn(
        tallest ?? m.maxHeight,
        m,
        wanted: headerLines ?? m.titleLines,
      );
      final text = sizeOf(
        header.title,
        .header,
        besideChevron - titleStart,
        maxLines,
      );
      final height = math.max(
        m.cardHeaderHeight + (text.lines - 1) * m.extraLineHeight,
        text.height,
      );
      final rect = Rect.fromLTWH(0, 0, width, height);
      place(
        (int target) => MenuPlaced(
          kind: MenuPlacedKind.cardHeader,
          rect: mirror(rect),
          entry: header.entry,
          title: header.title,
          imageCenter: header.hasIcon ? m.imageCenter : null,
          titleStart: titleStart,
          titleEnd: besideChevron,
          maxLines: maxLines,
          target: target,
        ),
        kind: MenuTargetKind.back,
        entry: header.entry,
        rect: rect,
      );
      y = height;
    }
    MenuSpecSize? previous;
    var endsWithCells = false;
    for (final group in groups) {
      final cellGroup =
          group.kind == MenuSpecSize.small || group.kind == MenuSpecSize.medium;
      endsWithCells = cellGroup;
      if (previous == null) {
        // Cells start at the list's top (menu passport).
        if (group.header == null && !cellGroup) y += m.topInset;
      } else {
        // The upper group's bottom inset, the hairline, the lower group's
        // top inset; cells and a section header take none.
        final below = previous == MenuSpecSize.rows ? m.sectionInset : 0.0;
        final above =
            cellGroup ||
                group.header != null ||
                group.kind == MenuSpecSize.palette
            ? 0.0
            : m.sectionInset;
        final gap = switch (previous) {
          MenuSpecSize.palette => 0.0,
          _ when group.kind == MenuSpecSize.palette =>
            2 * below + m.separatorHeight,
          _ => below + m.separatorHeight + above,
        };
        if (previous != MenuSpecSize.palette) {
          final line = y + below + m.separatorHeight / 2;
          elements.add(
            MenuPlaced(
              kind: MenuPlacedKind.separator,
              rect: Rect.fromLTRB(
                m.separatorInset,
                line - 0.5,
                width - m.separatorInset,
                line + 0.5,
              ),
            ),
          );
        }
        y += gap;
      }
      final title = group.header;
      if (title != null) {
        elements.add(
          MenuPlaced(
            kind: MenuPlacedKind.header,
            rect: mirror(Rect.fromLTWH(0, y, width, m.headerHeight)),
            title: title,
            titleStart: headerStart,
            titleEnd: m.titleEnd,
          ),
        );
        y += group.kind == MenuSpecSize.rows
            ? m.rowsAfterHeader
            : m.cellsAfterHeader;
      }
      var rowsUnder = false;
      switch (group.kind) {
        case MenuSpecSize.rows:
          final images = imagesOf(group);
          final image = images
              ? (selection ? m.selectionImageCenter : m.imageCenter)
              : null;
          final titleStart = switch ((selection, images)) {
            (true, true) => m.selectionTitleStart,
            (false, true) => m.titleStart,
            (true, false) => m.selectionOnlyTitleStart,
            (false, false) => m.plainTitleStart,
          };
          for (final item in group.items) {
            switch (item) {
              case MenuRowSpec():
                y += placeRow(
                  item,
                  image: image,
                  titleStart: titleStart,
                  maxLines: group.maxLines,
                );
              case final _WidgetSlot slot:
                y += placeWidget(slot);
              case MenuLoadingSpec():
                y += placeLoading(
                  item,
                  check: check,
                  image: image,
                  titleStart: images ? titleStart : null,
                );
            }
          }
        case MenuSpecSize.palette:
          final cells = group.items.whereType<MenuRowSpec>().toList();
          final n = math.max(1, cells.length);
          final cell = math.min(
            m.paletteMaxCellWidth,
            m.paletteCellWidth * 5 / n,
          );
          var x = (width - cell * n) / 2;
          for (final entry in cells) {
            final rect = Rect.fromLTWH(x, y, cell, m.paletteCellHeight);
            placeCell(entry, rect, MenuPlacedKind.palette);
            x += cell;
          }
          y += m.paletteCellHeight;
          rowsUnder = placeUnderCells(group.items, cells.length);
        case MenuSpecSize.small || MenuSpecSize.medium:
          final small = group.kind == MenuSpecSize.small;
          final perRow = small ? m.smallPerRow : m.mediumPerRow;
          final height = small ? m.smallCellHeight : m.mediumCellHeight;
          // Only the group's first row is cells; every element past it is
          // an ordinary row under them, as UIKit lays them out (4 medium
          // elements: 3 cells and a row; 5 small: 4 cells and a row).
          final cells = group.items
              .whereType<MenuRowSpec>()
              .take(perRow)
              .toList();
          // Fewer cells than a row share it, each the floor of its share to
          // a third of a point, the middle cell of an odd count or the last
          // of an even one taking what is left: 4 small cells of 234 are
          // 58.33, 58.33, 58.33 and 59.
          final room = width - 2 * m.cellInset;
          final share = (room / cells.length * 3).floorToDouble() / 3;
          final wide = cells.length.isOdd
              ? cells.length ~/ 2
              : cells.length - 1;
          var x = m.cellInset;
          for (var i = 0; i < cells.length; i++) {
            final w = i == wide ? room - share * (cells.length - 1) : share;
            placeCell(
              cells[i],
              Rect.fromLTWH(x, y, w, height),
              small ? MenuPlacedKind.small : MenuPlacedKind.medium,
            );
            x += w;
          }
          y += height;
          rowsUnder = placeUnderCells(group.items, cells.length);
          if (rowsUnder) endsWithCells = false;
      }
      previous = rowsUnder ? MenuSpecSize.rows : group.kind;
    }
    y += groups.isEmpty && header == null
        ? m.topInset
        : endsWithCells
        ? 0
        : m.bottomInset;
    return MenuLayout(
      height: y,
      width: width,
      targets: targets,
      elements: elements,
      loading: loading,
    );
  }

  /// The index of the target at [position] in content coordinates, or
  /// null.
  int? targetAt(Offset position) {
    for (var i = 0; i < targets.length; i++) {
      if (targets[i].rect.contains(position)) return i;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is MenuLayout &&
      other.height == height &&
      other.width == width &&
      listEquals(other.targets, targets) &&
      listEquals(other.elements, elements) &&
      other.loading == loading;

  @override
  int get hashCode => Object.hash(
    height,
    width,
    Object.hashAll(targets),
    Object.hashAll(elements),
    loading,
  );

  @override
  String toString() =>
      'MenuLayout(height: $height, width: $width, targets: $targets, '
      'elements: $elements, loading: $loading)';
}

// The room between the title of a submenu and its chevron, at every text size
// (measured on the iOS 27.3 simulator).
const _chevronGap = 4.0;

// The most of [wanted] lines the header of a card takes that may be [tallest]:
// one row shows under it.
//
// Ours, on purpose: iOS 27.3 has no such limit, and a long title pushes every
// row of its card out of the menu.
int _headerLinesIn(
  double tallest,
  GlassMenuMetrics m, {
  required int wanted,
}) {
  final more =
      (tallest -
          m.cardHeaderHeight -
          m.topInset -
          m.rowHeight -
          m.bottomInset) /
      m.extraLineHeight;
  return more.isFinite
      ? math.min(wanted, 1 + math.max(0, more.floor()))
      : wanted;
}

MenuTargetKind? _targetKind(MenuRowSpec spec) => !spec.enabled
    ? null
    : spec.submenu
    ? MenuTargetKind.submenu
    : MenuTargetKind.action;

class _Group(
  var MenuSpecSize kind,
  final int maxLines, {
  final String? header,
  final bool singleSelection = false,
}) {
  final List<Object> items = [];
}

class const _WidgetSlot(final MenuWidgetSpec spec, final Object key) {}
