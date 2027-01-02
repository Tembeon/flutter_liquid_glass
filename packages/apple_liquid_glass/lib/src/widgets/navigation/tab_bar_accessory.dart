part of 'tab_bar.dart';

// What stands on an accessory, at the text sizes a bar's items take. A node
// where it stands, over the tabs: a plain text would else name the page around
// the bar.
class const _AccessoryContent({required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: GlassTextScale.of(
      context,
      max: glassBarTextSizes.max,
    ).apply(child),
  );
}

// The look of the bar whose accessory stands in [child].
class const _BarLook({
  required final GlassTabBarStyle style,
  required super.child,
}) extends InheritedWidget {
  static GlassTabBarStyle? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_BarLook>()?.style ??
      GlassTheme.styleOf<GlassTabBarStyle>(context);

  @override
  bool updateShouldNotify(_BarLook oldWidget) => style != oldWidget.style;
}

// The accessory's own glass, on the background of the bar's [style] where that
// has one.
Glass _accessoryGlass(BuildContext context, GlassTabBarStyle? style) {
  final background = style?.backgroundColor?.resolve(const {});
  return Glass.regular(
    tint: background == null
        ? null
        : GlassDynamicColor.resolve(background, context),
  );
}

/// The bottom accessory of a tab bar of [style] whose tabs stand in a sidebar:
/// a glass capsule as wide as its content and [padding] a side.
@internal
class const GlassTabSidebarAccessory({
  /// The style of the bar the accessory is of.
  required final GlassTabBarStyle style,

  /// The room before and after [child].
  required final double padding,

  /// The accessory.
  required final Widget child,
  super.key,
}) extends StatelessWidget {
  /// Shows [child] on its capsule.
  this;

  @override
  Widget build(BuildContext context) => _BarTraits(
    style: style,
    builder: (context) => GlassSurface(
      role: GlassRole.bar,
      glass: _accessoryGlass(context, style),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: padding),
        child: Center(
          widthFactor: 1,
          child: _AccessoryContent(child: child),
        ),
      ),
    ),
  );
}

/// Lays the accessory's content out in [rect], laid out again when it
/// changes, without a rebuild.
class _AccessoryLayout(final ValueListenable<Rect> rect)
    extends SingleChildLayoutDelegate {
  this : super(relayout: rect.inFrame);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tight(rect.value.size);

  @override
  Offset getPositionForChild(Size size, Size childSize) => rect.value.topLeft;

  @override
  bool shouldRelayout(_AccessoryLayout oldDelegate) =>
      !identical(oldDelegate.rect, rect);
}

/// The bottom accessory as a [GlassTabBar] draws it: a glass capsule that goes
/// between its places above the bar and beside the minimized circle, and the
/// content on it, which stands in the place the glass heads for and is clipped
/// to the glass on its way.
///
/// A [GlassTabBar.accessoryBuilder] keeps it where it wants the stock one, and
/// puts something around it, or gives it a glass or a room of its own:
///
/// ```dart
/// GlassTabBar(
///   destinations: tabs,
///   selectedIndex: tab,
///   onDestinationSelected: open,
///   bottomAccessory: const MiniPlayer(),
///   accessoryBuilder: (context, details) => GlassTabBarAccessory(
///     details: details,
///     glass: const Glass.clear(),
///     padding: EdgeInsets.zero,
///   ),
/// )
/// ```
///
/// UIKit: the platter of a `UITabAccessory`. SwiftUI: what
/// `tabViewBottomAccessory` stands its content on.
///
/// See also:
///
///  * [GlassTabBarAccessoryDetails], what an accessory is built from.
///  * [GlassTabBarItem], a tab of the bar as it draws it.
class const GlassTabBarAccessory({
  /// What the bar's [GlassTabBar.accessoryBuilder] was given.
  required final GlassTabBarAccessoryDetails details,

  /// The capsule's glass, or null for the bar's own, on its
  /// [GlassTabBarStyle.backgroundColor].
  final Glass? glass,

  /// The room around the content, or null for the bar's
  /// [GlassTabBarMetrics.accessoryPadding].
  final EdgeInsetsGeometry? padding,
  super.key,
}) extends StatelessWidget {
  /// Draws the accessory of [details].
  this;

  @override
  Widget build(BuildContext context) {
    final GlassTabBarAccessoryDetails(:frame, :place, :metrics, :child) =
        details;
    final clock = MotionClockScope.of(context);
    return Stack(
      children: [
        Positioned.fill(
          child: GlassSurface.live(
            role: GlassRole.bar,
            glass: glass ?? _accessoryGlass(context, _BarLook.of(context)),
            frame: frame,
            child: const SizedBox.expand(),
          ),
        ),
        Positioned.fill(
          child: GlassClip.live(
            frame: frame,
            child: CustomSingleChildLayout(
              delegate: _AccessoryLayout(place),
              child: MotionTransition(
                offset: MotionSelection(
                  clock: clock,
                  () => frame.value.rect!.center - place.value.center,
                ),
                opacity: MotionSelection(
                  clock: clock,
                  () => frame.value.opacity,
                ),
                child: Padding(
                  padding: padding ?? metrics.accessoryPadding,
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Glass>('glass', glass, defaultValue: null))
      ..add(
        DiagnosticsProperty<EdgeInsetsGeometry>(
          'padding',
          padding,
          defaultValue: null,
        ),
      );
  }
}
