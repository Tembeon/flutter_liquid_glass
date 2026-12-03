import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// The measured layout of the inside of an iOS 27 menu.
///
/// Lengths are points from the menu's leading edge or top.
///
/// Fidelity: the list, its cells, its header, its separators and its
/// submenu titles are native metrics. A value from another source says so
/// on itself.
///
/// Measured on `UIButton` menus on an iPhone 16 Pro, light and dark
/// (menu-api passport, "Measured").
///
/// See also:
///
///  * `MenuLayout`, the layout these metrics give a menu's content.
///  * `MenuTuning`, the springs and delays of the same menu.
@immutable
class MenuMetrics {
  /// Creates metrics from explicit values.
  const MenuMetrics({
    this.width = 250,
    this.topInset = 10,
    this.bottomInset = 10,
    this.rowHeight = 42,
    this.subtitleRowHeight = 60,
    this.extraLineHeight = 20,
    this.extraSubtitleLineHeight = 18,
    this.imageCenter = 40,
    this.titleStart = 64,
    this.selectionCheckCenter = 27.7,
    this.selectionImageCenter = 55,
    this.selectionTitleStart = 79,
    this.selectionOnlyTitleStart = 43,
    this.plainTitleStart = 28,
    this.titleLines = 3,
    this.titleEnd = 222,
    this.chevronCenter = 219,
    this.headerHeight = 40.33,
    this.headerLabelTop = 12,
    this.headerStart = 28,
    this.selectionHeaderStart = 43,
    this.rowsAfterHeader = 38.33,
    this.cellsAfterHeader = 28.33,
    this.sectionInset = 10,
    this.separatorHeight = 1,
    this.separatorInset = 24,
    this.paletteCellWidth = 42.67,
    this.paletteMaxCellWidth = 62.67,
    this.paletteCellHeight = 54,
    this.paletteImageSize = 22,
    this.palettePlatter = 38,
    this.palettePlatterRadius = 10,
    this.cellInset = 8,
    this.smallCellHeight = 51.67,
    this.smallPerRow = 4,
    this.mediumCellHeight = 77,
    this.mediumPerRow = 3,
    this.mediumLabelTop = 44.67,
    this.cardHeaderHeight = 62,
    this.widgetInset = 16,
    this.maxHeight = 520,
  });

  /// The width of the menu.
  final double width;

  /// The space above the first row.
  final double topInset;

  /// The space below the last row.
  final double bottomInset;

  /// The height of a row.
  final double rowHeight;

  /// The height of a row with a subtitle (title 17 pt, subtitle 13 pt 23 pt
  /// below the title's top).
  final double subtitleRowHeight;

  /// The height a row gains per extra title line: 42, 62 and 82 for one
  /// to three lines.
  ///
  /// Measured on the iOS 27.2 simulator (menu-api passport, "Element size,
  /// title lines, image visibility, order, highlight handler").
  final double extraLineHeight;

  /// The height a row gains per extra subtitle line: with a subtitle 60,
  /// 98 and 136 for one to three lines of each.
  ///
  /// Measured on the iOS 27.2 simulator (menu-api passport, "Element size,
  /// title lines, image visibility, order, highlight handler").
  final double extraSubtitleLineHeight;

  /// The center of a row's glyph.
  final double imageCenter;

  /// The start of a row's title.
  final double titleStart;

  /// The center of the checkmark in a menu with a selection column.
  final double selectionCheckCenter;

  /// The center of a row's glyph in a menu with a selection column.
  final double selectionImageCenter;

  /// The start of a row's title in a menu with a selection column.
  final double selectionTitleStart;

  /// The start of a row's title in a menu with a selection column and no
  /// glyphs, checked or not.
  ///
  /// Measured on the iOS 27.2 simulator (menu-api passport, "Recheck").
  final double selectionOnlyTitleStart;

  /// The start of a row's title in a menu without glyphs.
  final double plainTitleStart;

  /// The most lines a row's title, and separately its subtitle, wraps to
  /// where its section sets none: three, and as many as it takes at the
  /// accessibility text sizes.
  ///
  /// Measured on the iOS 27.2 simulator (context-menu passport, "Reduce
  /// Motion and large Dynamic Type, button menu").
  final int titleLines;

  /// The end of a row's title, before the trailing chevron.
  final double titleEnd;

  /// The center of a submenu row's chevron and of a card header's.
  final double chevronCenter;

  /// The height of a section header.
  final double headerHeight;

  /// The top of a section header's 13 pt label.
  final double headerLabelTop;

  /// The start of a section header's label.
  final double headerStart;

  /// The start of a section header's label in a menu with a selection
  /// column.
  final double selectionHeaderStart;

  /// The distance from a section header's top to its first row: the rows
  /// overlap the header's lower part.
  final double rowsAfterHeader;

  /// The distance from a section header's top to a row of cells.
  final double cellsAfterHeader;

  /// The space a group keeps above and below its rows, but where cells
  /// start or end it, and above a section header, which stands at the
  /// group's top: two groups of rows stand 21 apart, cells after rows 11,
  /// two groups of cells 1.
  final double sectionInset;

  /// The hairline between two groups, below the upper one's
  /// [sectionInset]; a palette is followed by no gap and no line.
  final double separatorHeight;

  /// The inset of the group hairline from both sides of the menu.
  final double separatorInset;

  /// The width of each of five palette cells; the row keeps five cells'
  /// width, so fewer cells widen and more narrow.
  final double paletteCellWidth;

  /// The widest palette cell (three cells, SwiftUI's palette picker).
  final double paletteMaxCellWidth;

  /// The height of a palette cell.
  final double paletteCellHeight;

  /// The size of a palette cell's glyph.
  final double paletteImageSize;

  /// The side of the platter under the selected palette cell, read from a
  /// screenshot.
  final double palettePlatter;

  /// The corner radius of the palette platter; not measured.
  ///
  /// Source not recorded.
  final double palettePlatterRadius;

  /// The inset of small and medium cells from the menu's sides.
  final double cellInset;

  /// The height of a small cell.
  final double smallCellHeight;

  /// Small cells per line.
  final int smallPerRow;

  /// The height of a medium cell.
  final double mediumCellHeight;

  /// Medium cells per line.
  final int mediumPerRow;

  /// The top of a medium cell's 12 pt label.
  final double mediumLabelTop;

  /// The height of a submenu card's header.
  final double cardHeaderHeight;

  /// The inset of a free-form row from the menu's sides; this package's
  /// own (no native element).
  final double widgetInset;

  /// The tallest a menu gets; taller content scrolls inside it.
  final double maxHeight;

  /// The measured iOS 27 menu.
  static const standard = MenuMetrics();

  /// These metrics for a menu whose row titles are drawn [titleSize] tall,
  /// in a space [availableWidth] wide.
  ///
  /// A row grows along the line through the default metrics and the reading
  /// at the third accessibility text size, where a title of 17 is drawn at
  /// 40, the menu is 370 wide, 16 from the screen's sides, and a plain row
  /// is 96.67 tall with its title still at 28 from both edges. What ends at
  /// the trailing edge follows the width and what starts at the leading
  /// edge stays.
  ///
  /// Fitted to that reading and the default one (context-menu passport,
  /// "Reduce Motion and large Dynamic Type, button menu").
  ///
  /// The width does not grow with the text below the accessibility sizes:
  /// UIKit keeps 250 there, and at every accessibility size takes the
  /// space less 16 on each side. Not measured, and grown by the row's own
  /// factor: rows with a subtitle, further title lines, section headers, a
  /// submenu card's header and the label part of a medium cell. Glyphs,
  /// checkmarks, palette and small cells, the gaps between groups and
  /// [maxHeight] stay as they are. Titles of 17 or smaller keep these
  /// metrics.
  MenuMetrics scaled({
    required double titleSize,
    required double availableWidth,
  }) {
    final grown =
        (titleSize - _standardTitleSize) /
        (_largeTitleSize - _standardTitleSize);
    if (grown <= 0) return this;
    final growth = 1 + grown * (_largeRowGrowth - 1);
    final grownWidth = titleSize > _largestTitleSize
        ? math.max(width, availableWidth - 2 * _largeTextMargin)
        : width;
    return MenuMetrics(
      width: grownWidth,
      topInset: topInset,
      bottomInset: bottomInset,
      rowHeight: rowHeight * growth,
      subtitleRowHeight: subtitleRowHeight * growth,
      extraLineHeight: extraLineHeight * growth,
      extraSubtitleLineHeight: extraSubtitleLineHeight * growth,
      imageCenter: imageCenter,
      titleStart: titleStart,
      selectionCheckCenter: selectionCheckCenter,
      selectionImageCenter: selectionImageCenter,
      selectionTitleStart: selectionTitleStart,
      selectionOnlyTitleStart: selectionOnlyTitleStart,
      plainTitleStart: plainTitleStart,
      titleLines: titleSize > _largestTitleSize ? _unlimitedLines : titleLines,
      titleEnd: grownWidth - (width - titleEnd),
      chevronCenter: grownWidth - (width - chevronCenter),
      headerHeight: headerHeight * growth,
      headerLabelTop: headerLabelTop * growth,
      headerStart: headerStart,
      selectionHeaderStart: selectionHeaderStart,
      rowsAfterHeader: rowsAfterHeader * growth,
      cellsAfterHeader: cellsAfterHeader * growth,
      sectionInset: sectionInset,
      separatorHeight: separatorHeight,
      separatorInset: separatorInset,
      paletteCellWidth: paletteCellWidth,
      paletteMaxCellWidth: paletteMaxCellWidth,
      paletteCellHeight: paletteCellHeight,
      paletteImageSize: paletteImageSize,
      palettePlatter: palettePlatter,
      palettePlatterRadius: palettePlatterRadius,
      cellInset: cellInset,
      smallCellHeight: smallCellHeight,
      smallPerRow: smallPerRow,
      mediumCellHeight:
          mediumLabelTop + (mediumCellHeight - mediumLabelTop) * growth,
      mediumPerRow: mediumPerRow,
      mediumLabelTop: mediumLabelTop,
      cardHeaderHeight: cardHeaderHeight * growth,
      widgetInset: widgetInset,
      maxHeight: maxHeight,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MenuMetrics && listEquals(other._values, _values);

  @override
  int get hashCode => Object.hashAll(_values);

  List<num> get _values => [
    width,
    topInset,
    bottomInset,
    rowHeight,
    subtitleRowHeight,
    extraLineHeight,
    extraSubtitleLineHeight,
    imageCenter,
    titleStart,
    selectionCheckCenter,
    selectionImageCenter,
    selectionTitleStart,
    selectionOnlyTitleStart,
    plainTitleStart,
    titleLines,
    titleEnd,
    chevronCenter,
    headerHeight,
    headerLabelTop,
    headerStart,
    selectionHeaderStart,
    rowsAfterHeader,
    cellsAfterHeader,
    sectionInset,
    separatorHeight,
    separatorInset,
    paletteCellWidth,
    paletteMaxCellWidth,
    paletteCellHeight,
    paletteImageSize,
    palettePlatter,
    palettePlatterRadius,
    cellInset,
    smallCellHeight,
    smallPerRow,
    mediumCellHeight,
    mediumPerRow,
    mediumLabelTop,
    cardHeaderHeight,
    widgetInset,
    maxHeight,
  ];

  // A title's size at the default text size and at the third accessibility
  // one, how many times taller a plain row is there, and how far the menu
  // stays from the screen's sides.
  static const double _standardTitleSize = 17;
  static const double _largeTitleSize = 40;
  // The title's size at the largest text size short of the accessibility
  // ones (Extra Extra Extra Large).
  static const double _largestTitleSize = 23;
  static const double _largeRowGrowth = 96.67 / 42;
  static const double _largeTextMargin = 16;

  // [titleLines] with no limit a title reaches.
  static const int _unlimitedLines = 1 << 16;
}
