import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/raw/menu_layout_delegate.dart'
    show MenuRowText;
import 'package:apple_liquid_glass/src/widgets/controls/activity_indicator.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_route.dart'
    show GlassZoomSource;
import 'package:apple_liquid_glass/src/widgets/presentations/menu_parts.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_style.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_submenu_header.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// What a glass menu hands its core: the parts of [style], its builders' or the
/// default ones, and its layout.
///
/// A menu keeps one while its look stays the same, so that its rows hear of no
/// new builders and build only when something of theirs changed.
@internal
final class MenuDrawing._({
  /// The look, resolved.
  required final GlassMenuStyle style,
  required final TextStyle _subtitleStyle,
}) {
  /// The drawing of [style] at [context]: [last] where that is the same.
  factory MenuDrawing.of(
    BuildContext context,
    GlassMenuStyle? style, [
    MenuDrawing? last,
  ]) {
    final look = GlassMenuStyleInternal.resolve(context, style);
    final subtitle = GlassTheme.textStyleOf(context, MenuRowText.subtitleRole);
    return last != null && last.style == look && last._subtitleStyle == subtitle
        ? last
        : MenuDrawing._(style: look, subtitleStyle: subtitle);
  }

  /// Where the rows stand, measured in the look's own text.
  late final GlassMenuLayoutDelegate layout = GlassMenuRowsLayout(
    metrics: style.metrics!,
    titleStyle: style.textStyle,
    subtitleStyle: _subtitleStyle,
  );

  /// Builds a row or a cell.
  Widget row(BuildContext context, RawGlassMenuRowDetails details) {
    final own = GlassMenuRowDetails(
      entry: details.entry,
      element: details.element,
      enabled: details.enabled,
      highlighted: details.highlighted,
      metrics: details.metrics,
      textDirection: details.textDirection,
      style: style,
    );
    return style.rowBuilder?.call(context, own) ?? GlassMenuRow(details: own);
  }

  /// Builds a section's header.
  Widget header(BuildContext context, RawGlassMenuHeaderDetails details) {
    final own = GlassMenuHeaderDetails(
      title: details.title,
      element: details.element,
      metrics: details.metrics,
      textDirection: details.textDirection,
      style: style,
    );
    return style.headerBuilder?.call(context, own) ??
        GlassMenuSectionHeader(details: own);
  }

  /// Builds the header of a submenu's card.
  Widget submenuHeader(
    BuildContext context,
    RawGlassMenuSubmenuHeaderDetails details,
  ) {
    final own = GlassMenuSubmenuHeaderDetails(
      entry: details.entry,
      element: details.element,
      row: details.row,
      frame: details.frame,
      metrics: details.metrics,
      textDirection: details.textDirection,
      style: style,
    );
    return style.submenuHeaderBuilder?.call(context, own) ??
        GlassMenuSubmenuHeader(details: own);
  }

  /// Builds the line between two groups of rows.
  Widget separator(BuildContext context, RawGlassMenuElementDetails details) =>
      ColoredBox(color: style.separatorColor!);

  /// Builds the row of a group that still loads.
  Widget loading(BuildContext context, RawGlassMenuElementDetails details) {
    final element = details.element;
    final image = element.imageCenter ?? details.metrics.imageCenter;
    return Stack(
      children: [
        PositionedDirectional(
          start: image - MenuLook.imageSlot / 2,
          width: MenuLook.imageSlot,
          top: 0,
          bottom: 0,
          child: Center(
            child: GlassActivityIndicator(
              style: GlassActivityIndicatorStyle(color: style.disabledColor),
            ),
          ),
        ),
        PositionedDirectional(
          start: element.titleStart,
          end: element.rect.width - element.titleEnd,
          top: 0,
          bottom: 0,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: menuText(
              context,
              element.title ?? '',
              MenuRowText.titleRole,
              style.textStyle!,
              style.disabledColor!,
            ),
          ),
        ),
      ],
    );
  }

  /// Builds a card's highlight.
  Widget highlight(BuildContext context, RawGlassMenuHighlightDetails details) {
    final own = GlassMenuHighlightDetails(rrect: details.rrect, style: style);
    return style.highlightBuilder?.call(context, own) ??
        GlassMenuHighlight(details: own);
  }

  /// Builds what the menu or a submenu's card lies on.
  Widget background(
    BuildContext context,
    RawGlassMenuBackgroundDetails details,
  ) {
    final own = GlassMenuBackgroundDetails(
      frame: details.frame,
      isSubmenu: details.isSubmenu,
      style: style,
    );
    return style.backgroundBuilder?.call(context, own) ??
        GlassMenuBackground(details: own);
  }

  /// Builds a card's scroll indicator.
  Widget scrollbar(
    BuildContext context,
    RawGlassMenuScrollbarDetails details,
  ) => RawScrollbar(
    controller: details.controller,
    thumbColor: details.scrolls
        ? style.secondaryColor
        : const Color(0x00000000),
    thickness: MenuLook.scrollThickness,
    radius: const Radius.circular(MenuLook.scrollThickness / 2),
    mainAxisMargin: details.cornerRadius / 2,
    crossAxisMargin: MenuLook.scrollInset,
    child: details.child,
  );

  /// Builds the glass of a glass control the menu grows out of.
  static Widget sourceGlass(
    BuildContext context,
    ValueListenable<GlassFrame> frame,
  ) => GlassSurface.live(
    role: GlassRole.panel,
    frame: frame,
    child: const SizedBox.expand(),
  );

  /// Gives what shows on the overlay a surrounding of its own.
  static Widget layer(BuildContext context, Widget layer) =>
      GlassPresentationBoundary(level: null, child: layer);

  /// Builds the held view of a context menu, which shows the keyboard focus
  /// and the pointer over it.
  static Widget held(
    BuildContext context,
    RawGlassContextMenuHeldDetails details,
  ) => GlassHighlightPaint(
    statesListenable: details.states,
    shape: LiquidShape.roundedSuperellipse(
      radius: details.borderRadius.topLeft.x,
    ),
    wash: true,
    child: details.child,
  );

  /// Builds what a page grows out of, the preview or the held view.
  static Widget previewSource(
    BuildContext context,
    RawGlassContextMenuSourceDetails details,
  ) => GlassZoomSource(
    source: details.source,
    borderRadius: details.borderRadius,
    isPreview: details.isPreview,
    child: details.child,
  );
}
