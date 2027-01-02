import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/foundation.dart' show GlassMenuMetrics;
export 'package:apple_liquid_glass/motion_laws.dart'
    show
        MenuDividerSpec,
        MenuLayout,
        MenuLoadingSpec,
        MenuPlaced,
        MenuPlacedKind,
        MenuRowSpec,
        MenuSectionSpec,
        MenuSpec,
        MenuSpecSize,
        MenuTarget,
        MenuTargetKind,
        MenuWidgetSpec;

/// One card of a menu for a [GlassMenuLayoutDelegate] to lay out: the menu
/// itself, or the card of a submenu.
@immutable
final class const GlassMenuCard({
  /// What the card lists, top to bottom: the entries that show, those of a
  /// deferred group in its place once they have loaded.
  required final List<MenuSpec> specs,

  /// The height a free-form row took when it was laid out last, by its
  /// [MenuWidgetSpec.key] or its place among them, or null before the first
  /// time.
  required final double? Function(Object key) heightOf,

  /// The direction to lay out in: the columns of a [MenuPlaced] run from its
  /// leading edge, and every frame is the one on the screen.
  final TextDirection textDirection = TextDirection.ltr,

  /// Whether the card's first entry stands nearest to what the menu grows out
  /// of, in a menu that opens upward: at the bottom.
  final bool isReversed = false,

  /// The submenu whose card it is, for the header over its rows, or null for
  /// the menu itself.
  final MenuRowSpec? header,

  /// The most lines the title of [header] wrapped to in its row, or null.
  final int? headerLines,

  /// The height a submenu's card may show at, which scrolls its rows under the
  /// header where they take more, or null for the menu itself, which may take
  /// [GlassMenuMetrics.maxHeight].
  final double? tallest,
}) {
  /// Describes a card that lists [specs].
  this;
}

/// Where the elements of a menu stand, and how large the menu is:
/// `RawGlassMenuAnchor.layout`.
///
/// [GlassMenuRowsLayout] is iOS's: rows, sections and cells under each other. A
/// layout of an app's own extends this class and answers [layOut] with a frame
/// for each element it draws and for each place it takes a touch at:
///
/// ```dart
/// class const SwatchGridLayout({final int perRow = 5})
///     extends GlassMenuLayoutDelegate {
///   static const double side = 48;
///
///   @override
///   GlassMenuMetrics get metrics =>
///       GlassMenuMetrics(width: side * perRow, cornerRadius: 20);
///
///   @override
///   MenuLayout layOut(GlassMenuCard card) {
///     final swatches = card.specs.whereType<MenuRowSpec>().toList();
///     Rect at(int i) =>
///         Offset(side * (i % perRow), side * (i ~/ perRow)) &
///         const Size.square(side);
///     return MenuLayout(
///       width: metrics.width,
///       height: side * (swatches.length / perRow).ceil(),
///       elements: [
///         for (final (i, swatch) in swatches.indexed)
///           MenuPlaced(
///             kind: MenuPlacedKind.palette,
///             rect: at(i),
///             entry: swatch.entry,
///             target: i,
///           ),
///       ],
///       targets: [
///         for (final (i, swatch) in swatches.indexed)
///           MenuTarget(rect: at(i), entry: swatch.entry, element: i),
///       ],
///     );
///   }
///
///   @override
///   bool shouldRelayout(SwatchGridLayout oldLayout) =>
///       perRow != oldLayout.perRow;
/// }
/// ```
///
/// The menu keeps the rest: its motion, the scrolling of a card with no room
/// for all of it, the highlight, the keys, which go from target to target by
/// where they are, and what a screen reader reads.
///
/// See also:
///
///  * [GlassMenuRowsLayout], iOS's rows.
///  * [MenuLayout.build], the same law over [MenuSpec]s by themselves.
abstract class const GlassMenuLayoutDelegate() {
  /// Creates a layout.
  this;

  /// The sizes the menu itself is held to: [GlassMenuMetrics.width],
  /// [GlassMenuMetrics.maxHeight], [GlassMenuMetrics.cornerRadius], and the
  /// [GlassMenuMetrics.rowHeight] and [GlassMenuMetrics.topInset] of the lowest
  /// menu there is. The builders of the menu's parts are given them too.
  GlassMenuMetrics get metrics;

  /// This layout at [context], where the menu's control stands, in a space
  /// [availableWidth] wide: for its text size and its theme. Null, the default,
  /// for a layout that is the same everywhere.
  ///
  /// The menu asks as it is about to open and again when what its rows are
  /// measured in changes under the open menu, and lays every card out by the
  /// answer until then.
  GlassMenuLayoutDelegate? resolve(
    BuildContext context,
    double availableWidth,
  ) => null;

  /// Lays [card] out, as wide as [metrics] says.
  MenuLayout layOut(GlassMenuCard card);

  /// Where the highlight stands on [target], which draws [element], with its
  /// corners, in the coordinates of the card's content.
  ///
  /// By default as iOS has it: a pill 10 points in from the sides of a row, and
  /// the whole of a cell, with corners of 12 points.
  RRect highlightOf(MenuTarget target, MenuPlaced? element) {
    final rect = target.rect;
    return switch (element?.kind) {
      MenuPlacedKind.palette ||
      MenuPlacedKind.small ||
      MenuPlacedKind.medium => RRect.fromRectAndRadius(
        rect,
        const Radius.circular(_cellHighlightRadius),
      ),
      _ => RRect.fromRectAndRadius(
        Rect.fromLTRB(
          rect.left + _highlightInset,
          rect.top,
          rect.right - _highlightInset,
          rect.bottom,
        ),
        Radius.circular(math.min(rect.height, metrics.rowHeight) / 2),
      ),
    };
  }

  /// Whether an open menu is to be laid out again as a build gives this layout
  /// in place of [oldLayout], one of the same class.
  bool shouldRelayout(covariant GlassMenuLayoutDelegate oldLayout);

  // Measured on the iOS simulator (menu button passport, "How UIKit renders
  // it").
  static const double _highlightInset = 10;

  // A rendering default, not measured.
  static const double _cellHighlightRadius = 12;
}

/// iOS's layout of a menu: full-width rows with the columns of their marks,
/// glyphs and titles, sections with their headers and separators, and the cells
/// of a palette or of a section of small or medium elements.
///
/// It grows with the text size as iOS's menu does ([GlassMenuMetrics.scaled]).
/// For rows of an app's own of one height, [metrics] says the height:
///
/// ```dart
/// const GlassMenuRowsLayout(
///   metrics: GlassMenuMetrics(width: 280, rowHeight: 64),
/// )
/// ```
///
/// A layout that changes one thing of it, such as where the highlight stands,
/// holds one and asks it for the rest: [layOut] what [resolve] answered.
///
/// See also:
///
///  * [GlassMenuMetrics], the sizes it lays out with.
///  * [MenuLayout.build], the law it runs.
@immutable
final class const GlassMenuRowsLayout({
  /// The menu's width, the height of its rows, its columns and its corners, at
  /// the default text size.
  @override final GlassMenuMetrics metrics = GlassMenuMetrics.ios,

  /// What the titles of the rows are drawn in, for titles that wrap to further
  /// lines: the layout measures them in it and makes the row taller. Null for
  /// rows whose titles take one line whatever they say.
  final TextStyle? titleStyle,

  /// What the subtitles are drawn in, as [titleStyle]; null for the footnote
  /// of the theme ([GlassTextRole.footnote]). Read with a [titleStyle] alone.
  final TextStyle? subtitleStyle,
}) extends GlassMenuLayoutDelegate {
  /// Lays a menu out in rows.
  this;

  @override
  GlassMenuLayoutDelegate resolve(
    BuildContext context,
    double availableWidth,
  ) {
    final titleScale = GlassTextScale.of(context, role: MenuRowText.titleRole);
    final titleStyle = this.titleStyle;
    final titleSize = titleStyle?.fontSize ?? MenuRowText.titleRole.size;
    if (titleStyle == null) {
      return _RowsIn(
        metrics.scaled(
          titleSize: titleScale.scaler.scale(titleSize),
          availableWidth: availableWidth,
        ),
        showsIcons: !titleScale.isAccessibilitySize,
      );
    }
    final title = (style: titleStyle, scale: titleScale);
    final subtitle = (
      style:
          subtitleStyle ??
          GlassTheme.textStyleOf(context, MenuRowText.subtitleRole),
      scale: GlassTextScale.of(context, role: MenuRowText.subtitleRole),
    );
    return _RowsIn(
      metrics.scaled(
        titleSize: titleScale.scaler.scale(titleSize),
        availableWidth: availableWidth,
        titleLine: titleScale.readerLineHeight(titleStyle),
        subtitleLine: subtitle.scale.readerLineHeight(subtitle.style),
      ),
      showsIcons: !titleScale.isAccessibilitySize,
      texts: (
        title: title,
        subtitle: subtitle,
        header: (
          style: MenuRowText.headerStyle(titleStyle),
          scale: GlassTextScale.of(context, role: MenuRowText.headerRole),
        ),
      ),
    );
  }

  @override
  MenuLayout layOut(GlassMenuCard card) => _RowsIn(metrics).layOut(card);

  @override
  bool shouldRelayout(GlassMenuRowsLayout oldLayout) {
    bool same(TextStyle? a, TextStyle? b) => a == null || b == null
        ? a == b
        : a.compareTo(b) != RenderComparison.layout;
    return metrics != oldLayout.metrics ||
        !same(titleStyle, oldLayout.titleStyle) ||
        !same(subtitleStyle, oldLayout.subtitleStyle);
  }

  @override
  bool operator ==(Object other) =>
      other is GlassMenuRowsLayout &&
      other.metrics == metrics &&
      other.titleStyle == titleStyle &&
      other.subtitleStyle == subtitleStyle;

  @override
  int get hashCode => Object.hash(metrics, titleStyle, subtitleStyle);

  @override
  String toString() =>
      'GlassMenuRowsLayout(metrics: $metrics, titleStyle: $titleStyle, '
      'subtitleStyle: $subtitleStyle)';
}

// The style a menu's text is drawn in and the scale it is drawn at.
typedef _Text = ({TextStyle style, GlassTextScale scale});

// iOS's rows at one text size, in one space. Without [texts] every text takes
// one line.
final class const _RowsIn(
  @override final GlassMenuMetrics metrics, {
  final bool showsIcons = true,
  final ({_Text title, _Text subtitle, _Text header})? texts,
}) extends GlassMenuLayoutDelegate {
  @override
  MenuLayout layOut(GlassMenuCard card) {
    final texts = this.texts;
    return MenuLayout.build(
      _shown(card.specs),
      metrics: metrics,
      reversed: card.isReversed,
      textDirection: card.textDirection,
      header: switch (card.header) {
        final header? => _shownRow(header),
        null => null,
      },
      headerLines: card.headerLines,
      tallest: card.tallest,
      widgetHeight: card.heightOf,
      measure: texts == null
          ? null
          : (text, part, width, maxLines) {
              final measured = _measured(
                text,
                switch (part) {
                  .title => texts.title,
                  .subtitle => texts.subtitle,
                  .header => texts.header,
                },
                card.textDirection,
                maxLines: maxLines,
                maxWidth: width,
              );
              return (lines: measured.lines, height: measured.size.height);
            },
      trailingWidth: texts == null
          ? null
          : (text) =>
                MenuRowText.trailingGap +
                _measured(text, texts.title, card.textDirection).size.width,
    );
  }

  static GlassTextMeasure _measured(
    String text,
    _Text drawn,
    TextDirection direction, {
    int maxLines = 1,
    double maxWidth = double.infinity,
  }) => drawn.scale.measure(
    text,
    drawn.style,
    textDirection: direction,
    maxLines: maxLines,
    maxWidth: maxWidth,
  );

  // At the accessibility text sizes the title takes the room of the icons, and
  // of the keys: it starts where one without an icon does (iOS 27.2
  // simulator). NEAR: iOS may move the icon rather than leave it out; which is
  // not known.
  List<MenuSpec> _shown(List<MenuSpec> specs) => showsIcons
      ? specs
      : [
          for (final spec in specs)
            switch (spec) {
              MenuRowSpec() => _shownRow(spec),
              MenuSectionSpec() => MenuSectionSpec(
                children: _shown(spec.children),
                title: spec.title,
                singleSelection: spec.singleSelection,
                size: spec.size,
                maxTitleLines: spec.maxTitleLines,
                entry: spec.entry,
              ),
              MenuWidgetSpec() ||
              MenuDividerSpec() ||
              MenuLoadingSpec() => spec,
            },
        ];

  MenuRowSpec _shownRow(MenuRowSpec row) => showsIcons
      ? row
      : MenuRowSpec(
          title: row.title,
          subtitle: row.subtitle,
          enabled: row.enabled,
          keepsOpen: row.keepsOpen,
          marked: row.marked,
          submenu: row.submenu,
          entry: row.entry,
        );

  @override
  bool shouldRelayout(_RowsIn oldLayout) => true;
}

/// What the texts of a menu's rows are laid out in.
@internal
abstract final class MenuRowText() {
  /// The text role of a row's title: body, 17 points at the default text
  /// size.
  static const titleRole = GlassTextRole.body;

  /// The text role of a row's subtitle and of a section header: footnote,
  /// 13 points at the default text size.
  static const subtitleRole = GlassTextRole.footnote;

  /// The text role of the title in the header of a submenu's card: headline,
  /// 17 points at the default text size.
  static const headerRole = GlassTextRole.headline;

  /// The style of that title where rows draw theirs in [row].
  static TextStyle headerStyle(TextStyle row) =>
      row.copyWith(fontWeight: headerRole.weight);

  /// The room between a row's title and what stands at its trailing end. Not
  /// measured.
  static const double trailingGap = 16;
}
