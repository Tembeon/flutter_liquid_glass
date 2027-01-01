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
  /// semantic label for a title, and on a group's header the group's label with
  /// an empty icon.
  required final GlassTabDestination destination,

  /// The tab's position in [GlassTabSidebar.destinations], or null on the
  /// action's row and a group's header.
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

  /// The group whose header the row is, or null on a tab's and the action's
  /// row.
  final GlassTabGroup? group,

  /// Whether the group's rows are hidden, on its header.
  final bool isCollapsed = false,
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
/// selected row a pill of the accent, or a gray one while quiet, a group's
/// header 10 under the row above it. The sidebar lays its rows out by the
/// [rowHeight], [groupSpacing] and [padding] of its own style: the rail centers
/// its rows as circles [rowHeight] wide.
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
  /// default, and a tint over a glass one, none by default.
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
  /// [WidgetState.focused], as `ButtonStyle.overlayColor` is.
  ///
  /// Where it gives no color for a pressed row, as by default, what the row
  /// holds dims under a finger, as on iOS, and a pointer lays half of
  /// [GlassColors.quaternarySystemFill], which reads on the page's ground. On
  /// the pill of a prominent action ([GlassTabBarAction.prominent]) a press
  /// takes a quarter of the color that reads there by default. A row drawn on a
  /// fill of an app's own gives a color that reads on it.
  final WidgetStateProperty<Color?>? overlayColor,

  /// The text style of a row's title: the theme's body style, 17 points,
  /// medium on the selected row, by default.
  final WidgetStateProperty<TextStyle?>? textStyle,

  /// The size of a row's glyph: 24 by default.
  final double? iconSize,

  /// The text style of a group's title ([GlassTabGroup.label]), over the
  /// theme's body style: medium in the secondary label color by default, which
  /// its chevron takes too.
  final TextStyle? groupTextStyle,

  /// The height of a row at the default text size, which a
  /// [GlassTabSidebarRow] grows past with its text, and the width of its
  /// circle on the rail: 44 by default.
  final double? rowHeight,

  /// The space above a group's header under other rows: 10 by default.
  final double? groupSpacing,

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
  textStyle: const WidgetStateMapper<TextStyle?>({
    WidgetState.selected: _Regular.selectedRow,
  }),
  iconSize: _Regular.rowIconSize,
  groupTextStyle: _Regular.groupTitle,
  rowHeight: _Regular.rowHeight,
  groupSpacing: _Regular.groupSpacing,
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

  double get spacing => groupSpacing ?? _Regular.groupSpacing;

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
/// The header of a group ([GlassTabSidebarRowDetails.group]) is as tall, its
/// title at the row's start in [GlassTabSidebarStyle.groupTextStyle] and a
/// chevron at its end, forward while the group is collapsed and down while it
/// is not, turning on the spring the rows move on. Toward the rail the title
/// fades and the chevron comes to stand in the circles' column; a header
/// without a chevron ([GlassTabGroup.collapsible]) folds away.
///
/// A [GlassTabSidebar.rowBuilder] can stack its own parts over it, or
/// give one row a look of its own with [style]; the sidebar's rail stays
/// laid out by the sidebar's row height.
///
/// Fidelity. NEAR: at the larger text sizes, the accessibility sizes among
/// them, the row grows as a UIKit list cell does, inferred and not measured
/// on the sidebar (tab sidebar passport). UIKit's sidebar has no row for an
/// action, so a prominent one's look is the package's own. Measured on the iOS
/// 27.2 simulator: a group's header, its size, its text and its chevron (tab
/// sidebar passport); on the iOS 27.3 simulator, on a row of a sidebar list:
/// what it holds dims to 0.4 under a finger, with no fill. NEAR: how the header
/// answers a press and a pointer, as a row does, and the selected row a press.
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

  // The height of a title's line, which a script with tall lines draws past
  // the text size's own; 0 for a [label] that is not plain text.
  static double _lineOf(
    BuildContext context,
    GlassTextScale scale,
    TextStyle style,
    Widget label,
  ) => switch (label) {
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
    if (details.group case final group?) {
      return _GroupHeader(details: details, group: group, look: look);
    }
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
      math.max(
        look.openHeightAt(scale),
        _lineOf(context, scale, titleStyle, destination.label),
      ),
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
            child: _RowHighlight(
              details: details,
              overlay: overlay,
              states: states,
              tint: actionFill,
              radius: radius,
              child: DecoratedBox(
                decoration: _pill(fill, radius),
                child: PressDim(
                  statesListenable: details.statesListenable,
                  enabled: actionFill == null && _dims(overlay),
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
                                    child: _titled(
                                      destination.label,
                                      style: titleStyle,
                                      scale: scale,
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
      ),
    );
  }

  // [label] on one line, in [style] at [scale].
  static Widget _titled(
    Widget label, {
    required TextStyle style,
    required GlassTextScale scale,
  }) => scale.apply(
    DefaultTextStyle(
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      child: label is Text
          ? Align(
              alignment: AlignmentDirectional.centerStart,
              heightFactor: 1,
              child: LargeTextFit(scale: scale, child: label),
            )
          : label,
    ),
  );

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

// The header of [group]: its title, and the chevron that turns as the group
// collapses and opens.
class const _GroupHeader({
  required final GlassTabSidebarRowDetails details,
  required final GlassTabGroup group,
  required final GlassTabSidebarStyle look,
}) extends StatefulWidget {
  @override
  State<_GroupHeader> createState() => _GroupHeaderState();
}

class _GroupHeaderState() extends State<_GroupHeader> {
  late final _disclosure = OutlineDisclosureMotion(
    expanded: !widget.details.isCollapsed,
    clock: MotionClockScope.of(context),
  );
  late final MotionSelection<double> _turn = _disclosure.select((m) => m.turn);

  @override
  Widget build(BuildContext context) {
    final _GroupHeader(:details, :group, :look) = widget;
    final open = details.open;
    _disclosure.expand(_disclosure.clock.now, expanded: !details.isCollapsed);
    const role = GlassTextRole.body;
    final scale = GlassTextScale.of(context, role: role);
    final color = GlassDynamicColor.resolve(
      look.groupTextStyle?.color ?? GlassTheme.colorsOf(context).secondaryLabel,
      context,
    );
    final style = scale
        .resolve(
          GlassTheme.textStyleOf(context, role).merge(look.groupTextStyle),
        )
        .copyWith(color: color);
    final openHeight = math.max(
      look.openHeightAt(scale),
      GlassTabSidebarRow._lineOf(context, scale, style, group.label),
    );
    final collapses = group.collapsible;
    final height = _lerp(collapses ? look.height : 0, openHeight, open);
    const chevron = 44.0;
    final chevronEnd = _lerp(
      (look.height - chevron) / 2,
      _Regular.groupChevronEnd,
      open,
    );
    const titleStart = _Regular.groupTitleStart;
    final titleEnd = collapses ? chevronEnd + chevron : _Regular.rowEnd;
    final openTitleEnd = collapses
        ? _Regular.groupChevronEnd + chevron
        : _Regular.rowEnd;
    final title = GlassTabSidebarRow._titled(
      group.label,
      style: style,
      scale: scale,
    );
    final overlay = look.overlayColor;
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: _RowHighlight(
          details: details,
          overlay: overlay,
          radius: height / 2,
          child: PressDim(
            statesListenable: details.statesListenable,
            enabled: _dims(overlay),
            child: Stack(
              children: [
                if (open > 0)
                  PositionedDirectional(
                    start: titleStart,
                    end: titleEnd,
                    top: 0,
                    bottom: 0,
                    child: Opacity(
                      opacity: open,
                      child: open < 1
                          ? ClipRect(
                              child: OverflowBox(
                                alignment: AlignmentDirectional.centerStart,
                                minWidth: 0,
                                maxWidth: math.max(
                                  0,
                                  details.openWidth - titleStart - openTitleEnd,
                                ),
                                minHeight: openHeight,
                                maxHeight: openHeight,
                                child: title,
                              ),
                            )
                          : title,
                    ),
                  ),
                if (collapses)
                  PositionedDirectional(
                    end: chevronEnd,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: GlassListRowMark.outlineDisclosure(
                        turn: _turn,
                        color: color,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Whether what a row holds dims under a press, as [overlay] gives no color for
// one.
bool _dims(WidgetStateProperty<Color?>? overlay) =>
    overlay?.resolve(const {WidgetState.pressed}) == null;

// The press, the hover and the focus ring of a row in the colors of [overlay].
class const _RowHighlight({
  required final GlassTabSidebarRowDetails details,
  required final WidgetStateProperty<Color?>? overlay,
  required final double radius,
  required final Widget child,
  final Set<WidgetState> states = const {},
  final Color? tint,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    Color? colorIn(WidgetState state) => overlay?.resolve({...states, state});
    final press = colorIn(WidgetState.pressed);
    return GlassHighlightPaint(
      statesListenable: details.statesListenable,
      pressColor: press ?? const Color(0x00000000),
      hoverColor:
          colorIn(WidgetState.hovered) ??
          GlassHighlights.hoverFillOf(
            GlassDynamicColor.resolve(press ?? _Regular.quietPill, context),
          ),
      focusColor: colorIn(WidgetState.focused),
      tint: tint,
      shape: LiquidRoundedSuperellipse(radius: radius),
      child: child,
    );
  }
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
