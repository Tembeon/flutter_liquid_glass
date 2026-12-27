part of 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold.dart';

// The chrome of iPhone Duo's column of bars: the tabs at its foot, over the
// content, which fills the window and has the column in its safe area, and the
// bottom accessory over the content's bottom, beside the column. The groups
// above the tabs are the pages' own.
//
// A page that hides the tab bar fades both, the tabs on their way to the
// window's edge; under Reduce Motion they fade in place.
class const _ColumnChrome({
  required final GlassTabBar bar,
  required final BarColumn column,
  required final Color background,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_ColumnChrome> createState() => _ColumnChromeState();
}

class _ColumnChromeState() extends State<_ColumnChrome> {
  // How far the tabs go toward the window's edge as they hide (fold passport,
  // "Hidden tab bar and minimize"). NEAR: that they fade on the way and go on
  // the spring of a tab bar at the bottom, where the reading is of the ends.
  static const double _hiddenShift = 24;

  late final MotionClock _clock = MotionClockScope.of(context);
  late final _hiding = GlassTabBarHiding(
    clock: _clock,
    floats: false,
    navigator: Navigator.maybeOf(context),
  );
  late final _takesTouches = MotionSelection(
    () => _hiding.shown.target == 1,
    clock: _clock,
  );
  late final _shift = MotionSelection(
    () => _hiddenShift * (1 - _hiding.shown.value) * _outward,
    clock: _clock,
  );

  // The way to the edge the column runs along.
  double get _outward => switch (widget.column.side) {
    GlassBarColumnSide.left => -1,
    GlassBarColumnSide.right => 1,
  };

  Widget _hides(Widget child, {ValueListenable<double>? shift}) =>
      MotionTransition(
        opacity: _hiding.shown,
        translateX: shift,
        child: MotionVisibility(
          visible: _takesTouches,
          maintainPaint: true,
          child: child,
        ),
      );

  @override
  Widget build(BuildContext context) {
    _hiding.inFront = followsMotion(context);
    final media = MediaQuery.of(context);
    final still = MotionTraitsOverride.of(context).reduceMotion;
    final bar = widget.bar;
    final (:side, :width, :height, :room, :foot) = widget.column;
    final accessory = bar.bottomAccessory != null;
    final bottom = accessory
        ? math.max(media.padding.bottom, foot + TabBarLayout.accessoryHeight)
        : media.padding.bottom;
    final sides = BarRoom.sidesOf(
      context,
      inset: BarRoom.navigationInsetOf(context),
      besideColumn: true,
    );
    return ChromeHost(
      edges: ChromeEdges(
        top: null,
        topExtent: media.padding.top,
        scrolledUnderAfter: 0,
        bottom: accessory ? GlassBarEdge.floating : null,
        bottomExtent: bottom,
        background: widget.background,
      ),
      tabBar: _hiding,
      tabBarClearance: bottom - media.padding.bottom,
      columnTabs: GlassTabColumn.heightOf(bar),
      child: _ChromeParts(
        children: [
          MediaQuery(
            data: media.copyWith(
              padding: media.padding.copyWith(bottom: bottom),
            ),
            child: _read(context, 0, widget.child),
          ),
          if (accessory)
            Positioned(
              key: const ValueKey('accessory'),
              left: sides.left,
              right: sides.right,
              bottom: foot,
              height: TabBarLayout.accessoryHeight,
              child: _read(
                context,
                1,
                _hides(GlassTabColumnAccessory(bar: bar)),
              ),
            ),
          Positioned(
            key: const ValueKey('tabs'),
            left: side == GlassBarColumnSide.left ? room.left : null,
            right: side == GlassBarColumnSide.right
                ? width - room.left - glassColumnWidth
                : null,
            bottom: height - room.bottom,
            child: _read(
              context,
              2,
              _hides(
                GlassTabColumn(
                  bar: bar,
                  titled: GlassEnvironment.of(context).isRegularWidth,
                ),
                shift: still ? null : _shift,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
