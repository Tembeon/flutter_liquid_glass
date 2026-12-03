part of 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold.dart';

/// Builds a row of a [GlassTabSidebar] from its [details].
typedef GlassTabSidebarRowBuilder = Widget Function(
  BuildContext context,
  GlassTabSidebarRowDetails details,
);

/// A row of a [GlassTabSidebar] as its [GlassTabSidebar.rowBuilder] draws
/// it.
///
/// See also:
///
///  * [GlassTabSidebar.rowBuilder], which gets them.
///  * [GlassTabSidebarRow], the row drawn from them by default.
@immutable
final class GlassTabSidebarRowDetails {
  /// Describes a row.
  const GlassTabSidebarRowDetails({
    required this.destination,
    required this.index,
    required this.selected,
    required this.quietSelection,
    required this.states,
    required this.open,
    required this.openWidth,
    this.style = const GlassTabSidebarStyle(),
  });

  /// The tab the row shows; on the action's row, the action's icon with its
  /// semantic label for a title.
  final GlassTabDestination destination;

  /// The tab's position in [GlassTabSidebar.destinations], or null on the
  /// action's row.
  final int? index;

  /// Whether the row's tab is the selected one.
  final bool selected;

  /// Whether the selection is quiet ([GlassTabSidebar.quietSelection]).
  final bool quietSelection;

  /// The row's states as they change: pressed, hovered, focused, disabled.
  ///
  /// The sidebar does not build the row again as they change, so what follows
  /// them listens to them.
  final ValueListenable<Set<WidgetState>> states;

  /// How far the sidebar stands open: 0 on the rail, where the row is a
  /// circle's width, 1 from [GlassTabSidebar.minimumWidth] up, and between
  /// them while a fold springs the sidebar's width.
  final double open;

  /// The row's width at the narrowest sidebar with titles: content laid out
  /// at it and clipped by the row folds into the rail without reflowing, as
  /// the default row's title does.
  final double openWidth;

  /// The sidebar's style, its own over the theme's and the defaults, which
  /// a [GlassTabSidebarRow] draws the row in.
  final GlassTabSidebarStyle style;
}

/// The look of a [GlassTabSidebar]'s panel and rows, like Flutter's
/// `ButtonStyle`.
///
/// UIKit: the sidebar's `UIListContentConfiguration`s. SwiftUI: none.
/// Flutter: `NavigationRailThemeData`, `NavigationDrawerThemeData`.
///
/// A sidebar looks a field up in its own style, then in the theme's, then
/// in its defaults; [foregroundColor], [iconColor] and [textStyle] are
/// resolved per row, with [WidgetState.selected] on the selected one and
/// [WidgetState.disabled] on a disabled one, and a property that gives null
/// for a state leaves that state to the next one.
///
/// The defaults are UIKit's: rows 44 tall, their glyphs 24 in the accent,
/// titles 17 points, medium where selected, the selected row a pill of the
/// accent, or a gray one while quiet. The sidebar lays its rows out by the
/// [rowHeight] and [padding] of its own style: the rail centers its rows as
/// circles [rowHeight] wide.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the defaults (tab sidebar
/// passport, "A split view in each tab").
///
/// See also:
///
///  * [GlassTabSidebar], which wears it.
///  * [GlassTabBarStyle], the style of the tab bar.
@immutable
class GlassTabSidebarStyle extends GlassStyle<GlassTabSidebarStyle>
    with _$GlassTabSidebarStyle {
  /// Creates a style.
  const GlassTabSidebarStyle({
    this.backgroundColor,
    this.separatorColor,
    this.indicatorColor,
    this.quietIndicatorColor,
    this.foregroundColor,
    this.iconColor,
    this.overlayColor,
    this.textStyle,
    this.iconSize,
    this.rowHeight,
    this.padding,
  });

  /// The theme's [GlassTabSidebarStyle] at [context], or null without one:
  /// the look between a sidebar's own style and its defaults.
  static GlassTabSidebarStyle? maybeOf(BuildContext context) =>
      GlassTheme.styleOf<GlassTabSidebarStyle>(context);

  /// What the sidebar's panel is filled with: the opaque fill of a
  /// [GlassTabSidebarPanel.flush] panel, the scaffold's background by
  /// default, and a tint over a glass one, which the button's glass
  /// crosses into as it morphs into the sidebar, none by default.
  final Color? backgroundColor;

  /// The hairline a [GlassTabSidebarPanel.flush] panel draws on the
  /// content's side; [GlassColors.separator] by default.
  final Color? separatorColor;

  /// The pill of the selected row; the accent by default.
  ///
  /// On an opaque pill the row's content takes the color that reads on it
  /// ([GlassThemeData.primaryContrastingColor] on the accent); on a
  /// translucent one, a wash, it keeps its own colors, as on the quiet
  /// pill.
  final Color? indicatorColor;

  /// The pill of the selected row while the selection is quiet
  /// ([GlassTabSidebar.quietSelection]); UIKit's gray by default.
  final Color? quietIndicatorColor;

  /// The color of a row's title: [GlassColors.label] by default, and on an
  /// opaque pill of the selected row the color that reads on it.
  final WidgetStateProperty<Color?>? foregroundColor;

  /// The color of a row's glyph: the accent by default, and on an opaque
  /// pill of the selected row the color that reads on it.
  final WidgetStateProperty<Color?>? iconColor;

  /// The wash over a row under a finger, a pointer or the focus, resolved
  /// with [WidgetState.pressed], [WidgetState.hovered] or
  /// [WidgetState.focused], as `ButtonStyle.overlayColor` is: UIKit's quiet
  /// gray by default, which reads on the page's ground; a row drawn on a
  /// fill of its own, such as an action on a capsule of the accent, gives
  /// one that reads there.
  final WidgetStateProperty<Color?>? overlayColor;

  /// The text style of a row's title: 17 points, medium on the selected
  /// row, by default.
  final WidgetStateProperty<TextStyle?>? textStyle;

  /// The size of a row's glyph: 24 by default.
  final double? iconSize;

  /// The height of a row, and the width of its circle on the rail: 44 by
  /// default.
  final double? rowHeight;

  /// The room around the rows inside the sidebar: from its leading and
  /// trailing sides, from the top of its safe area, which leaves the
  /// sidebar's button its row, and from the bottom of it. 20, 63, 16 and 20
  /// by default; the rail centers its rows instead of [padding]'s sides.
  final EdgeInsetsDirectional? padding;
}

GlassTabSidebarStyle _sidebarLook(
  BuildContext context,
  GlassTabSidebarStyle? style,
) => (style ?? const GlassTabSidebarStyle()).merge(
  GlassTabSidebarStyle.maybeOf(context),
);

// A tab sidebar's style with every field the rows are laid out by: the
// metrics the sidebar and its rows share.
extension on GlassTabSidebarStyle {
  double get height => rowHeight ?? _Regular.rowHeight;

  double get glyph => iconSize ?? _Regular.rowIconSize;

  EdgeInsetsDirectional get room => padding ?? _Regular.rowsPadding;

  // The glyph's center from the row's start on the open row: 30 on a row
  // 44 tall (tab sidebar passport), as far past the rail's center on any
  // other.
  double get openIconCenter =>
      height / 2 + _Regular.rowIconCenter - _Regular.rowHeight / 2;

  // The title's start from the glyph's center: 24 past a glyph 24 wide
  // (title at 54), as far past half the glyph on any other.
  double get titleFromIcon =>
      glyph / 2 +
      _Regular.rowTitleStart -
      _Regular.rowIconCenter -
      _Regular.rowIconSize / 2;
}

/// The row a [GlassTabSidebar] draws by default for [details].
///
/// It draws the glyph and the title in the sidebar's style
/// ([GlassTabSidebarRowDetails.style]), with [style] over it: by default 44
/// points tall, on a pill of the accent where the row's tab is selected,
/// its content in the color that reads on it
/// ([GlassThemeData.primaryContrastingColor]), or on a gray pill with its
/// content in its own colors where the selection is quiet. The badge
/// follows the title. Toward the rail the title fades and folds away on
/// [GlassTabSidebarRowDetails.openWidth], the pill becomes a circle around
/// the glyph, and the badge moves onto the circle's rim, up and toward the
/// end, a [GlassBadge] there a dot that leaves the glyph clear. It draws the
/// press, hover and focus ring of [GlassTabSidebarRowDetails.states].
/// Accessibility reads the row from the sidebar, so the row excludes what
/// it draws from semantics.
///
/// A [GlassTabSidebar.rowBuilder] can stack its own parts over it, or
/// give one row a look of its own with [style]; the sidebar's rail stays
/// laid out by the sidebar's row height.
///
/// See also:
///
///  * [GlassTabSidebar], which lays its rows out.
///  * [GlassTabSidebarRowDetails], what a row is built from.
///  * [GlassTabSidebarStyle], the rows' look.
class GlassTabSidebarRow extends StatelessWidget {
  /// Creates the default row for [details].
  const GlassTabSidebarRow({required this.details, this.style, super.key});

  /// The row it draws.
  final GlassTabSidebarRowDetails details;

  /// The row's own look over the sidebar's, or null for the sidebar's.
  final GlassTabSidebarStyle? style;

  @override
  Widget build(BuildContext context) {
    final look = style?.merge(details.style) ?? details.style;
    final destination = details.destination;
    final selected = details.selected;
    final quiet = details.quietSelection;
    final open = details.open;
    final tint = GlassTheme.tintOf(context);
    final states = {
      if (selected) WidgetState.selected,
      if (!destination.enabled) WidgetState.disabled,
    };
    final fill = !selected
        ? null
        : GlassDynamicColor.resolve(
            quiet
                ? look.quietIndicatorColor ?? _Regular.quietPill
                : look.indicatorColor ?? tint,
            context,
          );
    final onFill = fill != null && !quiet && fill.a == 1
        ? GlassTheme.contentColorOf(context)(fill)
        : null;
    final scale = GlassTextScale.of(context, max: _Regular.maxTextScale);
    final text =
        look.textStyle?.resolve(states) ??
        (selected ? _Regular.selectedRow : _Regular.row);
    final titleStyle = scale
        .resolve(text)
        .copyWith(
          color: GlassDynamicColor.resolve(
            look.foregroundColor?.resolve(states) ??
                onFill ??
                text.color ??
                GlassTheme.labelColorOf(context),
            context,
          ),
        );
    final glyphColor = GlassDynamicColor.resolve(
      look.iconColor?.resolve(states) ?? onFill ?? tint,
      context,
    );
    final icon = selected
        ? destination.selectedIcon ?? destination.icon
        : destination.icon;
    final badge = destination.badge;
    final height = look.height;
    final radius = height / 2;
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: GlassHighlightPaint.of(
          context,
          states: details.states,
          pressColor:
              look.overlayColor?.resolve({...states, WidgetState.pressed}) ??
              _Regular.quietPill,
          hoverColor: look.overlayColor?.resolve({
            ...states,
            WidgetState.hovered,
          }),
          focusColor: look.overlayColor?.resolve({
            ...states,
            WidgetState.focused,
          }),
          shape: LiquidRoundedSuperellipse(radius: radius),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: fill,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(radius),
              ),
            ),
            child: ClipRect(
              child: CustomMultiChildLayout(
                delegate: _RowLayout(
                  open: open,
                  openWidth: details.openWidth,
                  direction: Directionality.of(context),
                  look: look,
                ),
                children: [
                  LayoutId(
                    id: _RowPart.glyph,
                    child: Stack(
                      clipBehavior: Clip.none,
                      fit: StackFit.expand,
                      children: [
                        Center(
                          child: IconTheme.merge(
                            data: IconThemeData(
                              color: glyphColor,
                              size: look.glyph,
                            ),
                            child: icon,
                          ),
                        ),
                        if (badge != null && open < 1)
                          CustomSingleChildLayout(
                            delegate: _RailBadgeLayout(
                              reach: radius * math.sqrt1_2,
                              direction: Directionality.of(context),
                            ),
                            child: Opacity(
                              opacity: 1 - open,
                              child: GlassCompactBadges(child: badge),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (open > 0)
                    LayoutId(
                      id: _RowPart.title,
                      child: Opacity(
                        opacity: open,
                        child: Row(
                          children: [
                            Expanded(
                              child: scale.apply(
                                DefaultTextStyle(
                                  style: titleStyle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  child: destination.label,
                                ),
                              ),
                            ),
                            if (badge != null) ...[
                              badge,
                              const SizedBox(width: _Regular.rowEnd),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _RowPart { glyph, title }

// A badge on the rail: a dot centered on the row circle's rim, up and
// toward the end at 45 degrees from the glyph's center, clear of the glyph.
class _RailBadgeLayout extends SingleChildLayoutDelegate {
  _RailBadgeLayout({required this.reach, required this.direction});

  final double reach;
  final TextDirection direction;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final x = direction == TextDirection.rtl
        ? size.width / 2 - reach
        : size.width / 2 + reach;
    return Offset(
      x - childSize.width / 2,
      size.height / 2 - reach - childSize.height / 2,
    );
  }

  @override
  bool shouldRelayout(_RailBadgeLayout oldDelegate) =>
      reach != oldDelegate.reach || direction != oldDelegate.direction;
}

// A default row: its glyph centered where the fold has carried it, and its
// title after it, laid out on the open row's width at least so it folds
// under the row's clip instead of reflowing.
class _RowLayout extends MultiChildLayoutDelegate {
  _RowLayout({
    required this.open,
    required this.openWidth,
    required this.direction,
    required this.look,
  });

  final double open;
  final double openWidth;
  final TextDirection direction;
  final GlassTabSidebarStyle look;

  @override
  void performLayout(Size size) {
    double from(double start, double extent) =>
        direction == TextDirection.rtl ? size.width - start - extent : start;
    final center = _lerp(look.height / 2, look.openIconCenter, open);
    final box = look.glyph + _Regular.rowIconBox - _Regular.rowIconSize;
    layoutChild(_RowPart.glyph, BoxConstraints.tight(Size.square(box)));
    positionChild(
      _RowPart.glyph,
      Offset(from(center - box / 2, box), (size.height - box) / 2),
    );
    if (!hasChild(_RowPart.title)) return;
    final start = center + look.titleFromIcon;
    final width = math.max<double>(0, math.max(size.width, openWidth) - start);
    layoutChild(
      _RowPart.title,
      BoxConstraints.tight(Size(width, size.height)),
    );
    positionChild(_RowPart.title, Offset(from(start, width), 0));
  }

  @override
  bool shouldRelayout(_RowLayout oldDelegate) =>
      open != oldDelegate.open ||
      openWidth != oldDelegate.openWidth ||
      direction != oldDelegate.direction ||
      look.height != oldDelegate.look.height ||
      look.glyph != oldDelegate.look.glyph;
}
