part of 'tab_bar.dart';

/// A glass circle at the trailing end of a [GlassTabBar] that runs an
/// action, where a search tab's circle stands.
///
/// UIKit has no public counterpart; the nearest is `UISearchTab`'s circle.
///
/// See also:
///
///  * [GlassTabBar.action], which shows it.
///  * [GlassSearchController], a search tab's circle in the same place.
@immutable
final class GlassTabBarAction {
  /// Creates an action showing [icon] that calls [onPressed].
  const GlassTabBarAction({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.atSidebarStart = false,
  });

  /// The circle's glyph, a tab's size (24 points, 20 beside a wide bar) and
  /// in the label color by default.
  ///
  /// Measured on the iOS 27.2 simulator: the 20 of a wide bar (tab bar
  /// passport, "Landscape on the iPhone"). Source not recorded: the 24.
  final Widget icon;

  /// What accessibility reads for the circle.
  final String semanticLabel;

  /// Called when the circle is pressed; null disables it.
  final VoidCallback? onPressed;

  /// Whether a tab sidebar stands the action's row first, above the tabs, as a
  /// compose row stands; false stands it after the tabs.
  ///
  /// A tab bar keeps the action in its circle.
  final bool atSidebarStart;
}

/// A tab bar and its circle, an action's or a prominent tab's, on one
/// glass group, or the bar alone. A circle that comes or goes after the
/// first build slides and fades as [TabCircleMotion] says while the bar
/// takes or gives back its room, its tabs moving inside an animation as a
/// change of tabs does; the bar keeps its state throughout. When [minimized]
/// runs, the trailing circle shrinks to the minimized bar's circle size and
/// inset without relayouting the bar.
class _CircleTabBar extends StatefulWidget {
  const _CircleTabBar({
    required this.circle,
    required this.metrics,
    required this.bar,
    this.minimized,
  });

  final Widget? circle;
  final GlassTabBarMetrics metrics;
  final Widget bar;
  final ValueListenable<double>? minimized;

  @override
  State<_CircleTabBar> createState() => _CircleTabBarState();
}

class _CircleTabBarState extends State<_CircleTabBar> {
  final _bar = GlobalKey(debugLabel: 'GlassTabBar bar');
  late final _motion = TabCircleMotion(
    shown: widget.circle != null,
    clock: MotionClockScope.of(context),
  );
  late final _gone = _motion.select((motion) => motion.isGone);
  // The circle shown, or the one going.
  late Widget? _circle = widget.circle;

  @override
  void initState() {
    super.initState();
    _gone.addListener(_drop);
  }

  @override
  void didUpdateWidget(_CircleTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final circle = widget.circle;
    if (circle != null) _circle = circle;
    if ((circle == null) == (oldWidget.circle == null)) return;
    _motion.show(
      _motion.clock.now,
      shown: circle != null,
      away: widget.metrics.circleSize / 2 * (context.isRightToLeft ? -1 : 1),
    );
  }

  @override
  void dispose() {
    _gone.removeListener(_drop);
    super.dispose();
  }

  void _drop() {
    if (_gone.value && widget.circle == null && _circle != null) {
      setState(() => _circle = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bar = KeyedSubtree(key: _bar, child: widget.bar);
    final circle = _circle;
    if (circle == null) {
      return Align(widthFactor: 1, heightFactor: 1, child: bar);
    }
    final rtl = context.isRightToLeft;
    return GlassGroup(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CustomSingleChildLayout(
            delegate: _CircleBarSlotLayout(
              rtl: rtl,
              metrics: widget.metrics,
              hosts: widget.circle != null,
            ),
            child: bar,
          ),
          Positioned.fill(
            child: CustomSingleChildLayout(
              delegate: _CircleSlotLayout(
                rtl: rtl,
                metrics: widget.metrics,
                minimized: widget.minimized,
              ),
              child: IgnorePointer(
                ignoring: widget.circle == null,
                child: MotionTransition(
                  opacity: _motion.shown,
                  translateX: _motion.slide,
                  child: circle,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lays the tab bar at the leading side of its group, leaving room for a
/// trailing circle when [hosts] is true, and centered when its circle is
/// going. Never relayouts on minimize frames.
class _CircleBarSlotLayout extends SingleChildLayoutDelegate {
  _CircleBarSlotLayout({
    required this.rtl,
    required this.metrics,
    required this.hosts,
  });

  final bool rtl;
  final GlassTabBarMetrics metrics;
  final bool hosts;

  @override
  Size getSize(BoxConstraints constraints) => constraints.constrain(
    Size(
      constraints.hasBoundedWidth ? constraints.maxWidth : metrics.unboundWidth,
      metrics.height,
    ),
  );

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = getSize(constraints);
    final width = math.min(
      size.width,
      metrics.hostedMaximum ?? double.infinity,
    );
    final room = hosts
        ? math.max<double>(0, width - metrics.circleSize - TabBarLayout.circleGap)
        : size.width;
    return BoxConstraints.loose(Size(room, size.height));
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final width = math.min(
      size.width,
      metrics.hostedMaximum ?? double.infinity,
    );
    final start = (size.width - width) / 2;
    final barTop = (size.height - childSize.height) / 2;
    final barStart = !hosts
        ? (size.width - childSize.width) / 2
        : rtl
        ? start + width - childSize.width
        : start;
    return Offset(barStart, barTop);
  }

  @override
  bool shouldRelayout(_CircleBarSlotLayout oldDelegate) =>
      rtl != oldDelegate.rtl ||
      metrics != oldDelegate.metrics ||
      hosts != oldDelegate.hosts;
}

/// Lays the trailing circle at the trailing end of the bar group, shrinking
/// to the minimized bar's circle size and inset as [minimized] runs.
class _CircleSlotLayout extends SingleChildLayoutDelegate {
  _CircleSlotLayout({
    required this.rtl,
    required this.metrics,
    required this.minimized,
  }) : super(relayout: minimized);

  final bool rtl;
  final GlassTabBarMetrics metrics;
  final ValueListenable<double>? minimized;

  Rect _rectIn(Size size) {
    final circle = metrics.circleSize;
    final width = math.min(
      size.width,
      metrics.hostedMaximum ?? double.infinity,
    );
    final start = (size.width - width) / 2;
    final expanded = Rect.fromLTWH(
      rtl ? start : start + width - circle,
      (size.height - circle) / 2,
      circle,
      circle,
    );
    final t = minimized?.value ?? 0;
    if (t == 0) return expanded;
    final inset = metrics.minimizedInset;
    final minSize = metrics.minimizedSize;
    final shrunk = Rect.fromLTWH(
      rtl ? start + inset : start + width - inset - minSize,
      size.height - inset - minSize,
      minSize,
      minSize,
    );
    return Rect.lerp(expanded, shrunk, t)!;
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tight(_rectIn(constraints.biggest).size);

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      _rectIn(size).topLeft;

  @override
  bool shouldRelayout(_CircleSlotLayout oldDelegate) =>
      rtl != oldDelegate.rtl ||
      metrics != oldDelegate.metrics ||
      !identical(minimized, oldDelegate.minimized);
}

/// An action's glass circle: a glass button with the action's glyph.
class _ActionCircle extends StatelessWidget {
  const _ActionCircle({required this.action, required this.metrics});

  final GlassTabBarAction action;
  final GlassTabBarMetrics metrics;

  @override
  Widget build(BuildContext context) => RawGlassButton(
    onPressed: action.onPressed,
    semanticLabel: action.semanticLabel,
    builder: (context, details) => GlassSurface.live(
      frame: details.body,
      states: details.statesListenable,
      child: details.label,
    ),
    child: Builder(
      builder: (context) => IconTheme.merge(
        data: IconThemeData(
          size: metrics.glyphSize,
          color:
              StateColors(
                context,
                {if (action.onPressed == null) WidgetState.disabled},
              )(
                WidgetStateMapper<Color?>({
                  WidgetState.disabled: GlassColors.tertiaryLabel,
                  WidgetState.any: GlassTheme.labelColorOf(context),
                }),
              ),
        ),
        child: Center(child: action.icon),
      ),
    ),
  );
}

/// A prominent tab's glass circle: a glass button with the tab's glyph,
/// tinted while the tab is selected and in the label color otherwise, on
/// the search circle's glass, as UIKit 27.2 draws it.
class _ProminentCircle extends StatelessWidget {
  const _ProminentCircle({
    required this.destination,
    required this.selected,
    required this.metrics,
    required this.onPressed,
  });

  final GlassTabDestination destination;
  final bool selected;
  final GlassTabBarMetrics metrics;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: RawGlassButton(
      onPressed: destination.enabled ? onPressed : null,
      semanticLabel:
          destination.semanticLabel ?? glassLabelTextOf(destination.label),
      builder: (context, details) => GlassSurface.live(
        role: GlassRole.bar,
        frame: details.body,
        states: details.statesListenable,
        child: details.label,
      ),
      child: Builder(
        builder: (context) => IconTheme.merge(
          data: IconThemeData(
            size: metrics.glyphSize,
            color: !destination.enabled
                ? GlassDynamicColor.resolve(GlassColors.tertiaryLabel, context)
                : selected
                ? GlassTheme.tintOf(context)
                : GlassTheme.labelColorOf(context),
          ),
          child: Center(
            child: selected
                ? destination.selectedIcon ?? destination.icon
                : destination.icon,
          ),
        ),
      ),
    ),
  );
}
