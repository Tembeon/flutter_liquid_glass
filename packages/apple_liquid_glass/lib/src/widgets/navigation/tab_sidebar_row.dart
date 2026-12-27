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
final class const GlassTabSidebarRowDetails({
  /// The tab the row shows; on the action's row, the action's icon with its
  /// semantic label for a title.
  required final GlassTabDestination destination,

  /// The tab's position in [GlassTabSidebar.destinations], or null on the
  /// action's row.
  required final int? index,

  /// Whether the row's tab is the selected one.
  required final bool isSelected,

  /// Whether the selection is quiet ([GlassTabSidebar.quietSelection]).
  required final bool quietSelection,

  /// The row's states as they change: pressed, hovered, focused, disabled.
  ///
  /// The sidebar does not build the row again as they change, so what follows
  /// them listens to them.
  required final ValueListenable<Set<WidgetState>> statesListenable,

  /// How far the sidebar stands open: 0 on the rail, where the row is a
  /// circle's width, 1 from [GlassTabSidebar.minWidth] up, and between
  /// them while a fold springs the sidebar's width.
  required final double open,

  /// The row's width at the narrowest sidebar with titles: content laid out
  /// at it and clipped by the row folds into the rail without reflowing, as
  /// the default row's title does.
  required final double openWidth,

  /// The sidebar's style, its own over the theme's and the defaults, which
  /// a [GlassTabSidebarRow] draws the row in.
  final GlassTabSidebarStyle style = const GlassTabSidebarStyle(),

  /// The action the row runs ([GlassTabSidebar.action]), or null on a tab's
  /// row.
  final GlassTabBarAction? action,
}) {
  /// Describes a row.
  this;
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
/// The defaults are UIKit's: rows 44 tall at the default text size, their
/// glyphs 24 in the accent, titles 17 points, medium where selected, the
/// selected row a pill of the accent, or a gray one while quiet. The
/// sidebar lays its rows out by the [rowHeight] and [padding] of its own
/// style: the rail centers its rows as circles [rowHeight] wide.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the defaults (tab sidebar
/// passport, "A split view in each tab").
///
/// See also:
///
///  * [GlassTabSidebar], which wears it.
///  * [GlassTabBarStyle], the style of the tab bar.
@immutable
final class const GlassTabSidebarStyle({
  /// What the sidebar's panel is filled with: the opaque fill of a
  /// [GlassTabSidebarPanel.flush] panel, the scaffold's background by
  /// default, and a tint over a glass one, which the button's glass
  /// crosses into as it morphs into the sidebar, none by default.
  final Color? backgroundColor,

  /// The hairline a [GlassTabSidebarPanel.flush] panel draws on the
  /// content's side; [GlassColors.separator] by default.
  final Color? separatorColor,

  /// The pill of the selected row; the accent by default.
  ///
  /// On an opaque pill the row's content takes the color that reads on it
  /// ([GlassThemeData.primaryContrastingColor] on the accent); on a
  /// translucent one, a wash, it keeps its own colors, as on the quiet
  /// pill.
  final Color? indicatorColor,

  /// The pill of the selected row while the selection is quiet
  /// ([GlassTabSidebar.quietSelection]); [GlassColors.quaternarySystemFill],
  /// UIKit's gray, by default.
  final Color? quietIndicatorColor,

  /// The color of a row's title: the label of [GlassTheme.colorsOf] by
  /// default, and on an opaque pill of the selected row the color that reads
  /// on it.
  final WidgetStateProperty<Color?>? foregroundColor,

  /// The color of a row's glyph: the accent by default, and on an opaque
  /// pill of the selected row the color that reads on it.
  final WidgetStateProperty<Color?>? iconColor,

  /// The wash over a row under a finger, a pointer or the focus, resolved
  /// with [WidgetState.pressed], [WidgetState.hovered] or
  /// [WidgetState.focused], as `ButtonStyle.overlayColor` is: the gray of
  /// [quietIndicatorColor] by default, which reads on the page's ground, and on
  /// the pill of a prominent action ([GlassTabBarAction.prominent]) a quarter
  /// of the color that reads there. A row drawn on a fill of an app's own gives
  /// one that reads on it.
  final WidgetStateProperty<Color?>? overlayColor,

  /// The text style of a row's title: the theme's body style, 17 points,
  /// medium on the selected row, by default.
  final WidgetStateProperty<TextStyle?>? textStyle,

  /// The size of a row's glyph: 24 by default.
  final double? iconSize,

  /// The height of a row at the default text size, which a
  /// [GlassTabSidebarRow] grows past with its text, and the width of its
  /// circle on the rail: 44 by default.
  final double? rowHeight,

  /// The room around the rows inside the sidebar: from its leading and
  /// trailing sides, from the top of its safe area, which leaves the
  /// sidebar's button its row, and from the bottom of it. 20, 63, 16 and 20
  /// by default; the rail centers its rows instead of [padding]'s sides.
  final EdgeInsetsGeometry? padding,
}) extends GlassStyle<GlassTabSidebarStyle> with _$GlassTabSidebarStyle {
  /// Creates a style.
  this;
}

GlassTabSidebarStyle _sidebarLook(
  BuildContext context,
  GlassTabSidebarStyle? style,
) => GlassTheme.resolveStyle(context, style, _sidebarDefaults);

// What a sidebar draws with nothing set, but for what a row reads where it
// stands: the accent of the selected pill and of the glyphs, and the body
// text its title is set in. The panel's tint stays null, none by default,
// and so do the colors of a row's content, which follow its pill: the color
// that reads on an opaque one, their own elsewhere.
final _sidebarDefaults = GlassTabSidebarStyle(
  separatorColor: GlassColors.separator,
  quietIndicatorColor: _Regular.quietPill,
  overlayColor: const WidgetStateMapper<Color?>({
    WidgetState.pressed: _Regular.quietPill,
  }),
  textStyle: const WidgetStateMapper<TextStyle?>({
    WidgetState.selected: _Regular.selectedRow,
  }),
  iconSize: _Regular.rowIconSize,
  rowHeight: _Regular.rowHeight,
  padding: _Regular.rowsPadding,
);

// A tab sidebar's style with every field the rows are laid out by: the
// metrics the sidebar and its rows share.
extension on GlassTabSidebarStyle {
  double get height => rowHeight ?? _Regular.rowHeight;

  // The open row's height at [scale]: [height], grown point for point with
  // the body line past its height at the default text size, as a list row's
  // least height grows (GlassListRow), here past the largest standard size
  // too, since the row's one line has no padding of its own to grow into.
  // The accessibility sizes are inferred from list cells: the sidebar's
  // rows there are not measured.
  double openHeightAt(GlassTextScale scale) {
    const body = GlassTextRole.body;
    final line =
        scale.readerLineHeight(TextStyle(fontSize: body.size)) ??
        body.lineHeightFor(scale.scaler);
    return height + math.max<double>(0, line - body.lineHeight);
  }

  double get glyph => iconSize ?? _Regular.rowIconSize;

  // The room around the rows, from the sides [direction] starts and ends at.
  EdgeInsetsDirectional roomIn(TextDirection direction) {
    final padding = this.padding ?? _Regular.rowsPadding;
    if (padding is EdgeInsetsDirectional) return padding;
    final EdgeInsets(:left, :top, :right, :bottom) = padding.resolve(direction);
    return switch (direction) {
      TextDirection.ltr => .fromSTEB(left, top, right, bottom),
      TextDirection.rtl => .fromSTEB(right, top, left, bottom),
    };
  }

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
/// press, hover and focus ring of [GlassTabSidebarRowDetails.statesListenable].
/// Accessibility reads the row from the sidebar, so the row excludes what
/// it draws from semantics.
///
/// The row of a prominent action ([GlassTabBarAction.prominent]) stands on a
/// pill of the action's tint as a selected row stands on the accent's, its
/// content in the color that reads on it whatever the sidebar's style gives
/// the other rows; the colors of [style] still win.
///
/// The title follows the text size setting as a list row's does, with no
/// cap, and the row grows past [GlassTabSidebarStyle.rowHeight] point for
/// point with the body text's line, its pill a capsule of the height it
/// takes; a script whose line is taller than the row grows it too. On the
/// rail it keeps its circle around the glyph.
///
/// A [GlassTabSidebar.rowBuilder] can stack its own parts over it, or
/// give one row a look of its own with [style]; the sidebar's rail stays
/// laid out by the sidebar's row height.
///
/// Fidelity. NEAR: at the larger text sizes, the accessibility sizes among
/// them, the row grows as a UIKit list cell does, inferred and not measured
/// on the sidebar (tab sidebar passport). UIKit's sidebar has no row for an
/// action, so a prominent one's look is the package's own.
///
/// See also:
///
///  * [GlassTabSidebar], which lays its rows out.
///  * [GlassTabSidebarRowDetails], what a row is built from.
///  * [GlassTabSidebarStyle], the rows' look.
class const GlassTabSidebarRow({
  /// The row it draws.
  required final GlassTabSidebarRowDetails details,

  /// The row's own look over the sidebar's, or null for the sidebar's.
  final GlassTabSidebarStyle? style,
  super.key,
}) extends StatelessWidget {
  /// Creates the default row for [details].
  this;

  // The height of the title's line, which a script with tall lines draws past
  // the text size's own; 0 for a label that is not plain text.
  double _lineOf(
    BuildContext context,
    GlassTextScale scale,
    TextStyle style,
  ) => switch (details.destination.label) {
    Text(data: final data?, style: final own) =>
      scale
          .measure(
            data,
            style.merge(own),
            textDirection: Directionality.of(context),
            maxLines: 1,
          )
          .size
          .height,
    _ => 0,
  };

  @override
  Widget build(BuildContext context) {
    final look = (style?.merge(details.style) ?? details.style).merge(
      _sidebarDefaults,
    );
    final destination = details.destination;
    final selected = details.isSelected;
    final quiet = details.quietSelection;
    final open = details.open;
    final tint = GlassTheme.tintOf(context);
    final states = {
      if (selected) WidgetState.selected,
      if (!destination.enabled) WidgetState.disabled,
    };
    final pill = quiet ? look.quietIndicatorColor : look.indicatorColor ?? tint;
    final fill = !selected || pill == null
        ? null
        : GlassDynamicColor.resolve(pill, context);
    final action = details.action;
    final actionFill = action?.fillIn(context);
    final onFill =
        action?.contentIn(context) ??
        (fill != null && !quiet && fill.a == 1
            ? GlassTheme.contentColorOf(context)(fill)
            : null);
    // The sidebar's colors are for rows on its own ground.
    final colors = actionFill == null ? look : style;
    final overlay = actionFill == null
        ? look.overlayColor
        : style?.overlayColor ?? _overlayOn(onFill!);
    const role = GlassTextRole.body;
    final scale = GlassTextScale.of(context, role: role);
    final text = GlassTheme.textStyleOf(context, role).merge(
      look.textStyle?.resolve({
        ...states,
        if (actionFill != null) WidgetState.selected,
      }),
    );
    final titleStyle = scale
        .resolve(text)
        .copyWith(
          color: GlassDynamicColor.resolve(
            colors?.foregroundColor?.resolve(states) ??
                onFill ??
                text.color ??
                GlassTheme.colorsOf(context).label,
            context,
          ),
        );
    final glyphColor = GlassDynamicColor.resolve(
      colors?.iconColor?.resolve(states) ?? onFill ?? tint,
      context,
    );
    final icon = destination.glyphOf(selected: selected);
    final badge = destination.badge;
    final height = _lerp(
      look.height,
      math.max(look.openHeightAt(scale), _lineOf(context, scale, titleStyle)),
      open,
    );
    final radius = height / 2;
    return ExcludeSemantics(
      child: destination.dropped(
        borderRadius: BorderRadius.circular(radius),
        SizedBox(
          height: height,
          child: _onPill(
            actionFill,
            radius: radius,
            child: GlassHighlightPaint(
              statesListenable: details.statesListenable,
              pressColor: overlay?.resolve({
                ...states,
                WidgetState.pressed,
              }),
              hoverColor: overlay?.resolve({
                ...states,
                WidgetState.hovered,
              }),
              focusColor: overlay?.resolve({
                ...states,
                WidgetState.focused,
              }),
              tint: actionFill,
              shape: LiquidRoundedSuperellipse(radius: radius),
              child: DecoratedBox(
                decoration: _pill(fill, radius),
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
                                  child: GlassTheme(
                                    data: _railBadges,
                                    child: badge,
                                  ),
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
                                      child: switch (destination.label) {
                                        final Text text => Align(
                                          alignment:
                                              AlignmentDirectional.centerStart,
                                          heightFactor: 1,
                                          child: LargeTextFit(
                                            scale: scale,
                                            child: text,
                                          ),
                                        ),
                                        final label => label,
                                      },
                                    ),
                                  ),
                                ),
                                if (badge != null) ...[
                                  const SizedBox(width: _Regular.badgeGap),
                                  badge,
                                ],
                                const SizedBox(width: _Regular.rowEnd),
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
        ),
      ),
    );
  }

  static Decoration _pill(Color? color, double radius) => ShapeDecoration(
    color: color,
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius),
    ),
  );

  static Widget _onPill(
    Color? color, {
    required double radius,
    required Widget child,
  }) => color == null
      ? child
      : DecoratedBox(decoration: _pill(color, radius), child: child);

  // A press takes a quarter off a filled button (button passport); on a pill
  // over the sidebar's glass it lays that much of [content] over the pill.
  static WidgetStateProperty<Color?> _overlayOn(Color content) =>
      WidgetStateMapper<Color?>({
        WidgetState.pressed: content.withValues(alpha: content.a / 4),
      });
}

enum _RowPart() {
  glyph,
  title,
}

const _railBadges = GlassThemeData(
  styles: [GlassBadgeStyle(indicatorSize: 10, indicatorOnly: true)],
);

// A badge on the rail: a dot centered on the row circle's rim, up and
// toward the end at 45 degrees from the glyph's center, clear of the glyph.
class _RailBadgeLayout({
  required final double reach,
  required final TextDirection direction,
}) extends SingleChildLayoutDelegate {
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
class _RowLayout({
  required final double open,
  required final double openWidth,
  required final TextDirection direction,
  required final GlassTabSidebarStyle look,
}) extends MultiChildLayoutDelegate {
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
