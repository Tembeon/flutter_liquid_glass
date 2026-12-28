part of 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold.dart';

// The chrome of iPhone Duo's column of bars: the tabs at its foot, over the
// content, which fills the window and has the column in its safe area, the
// bottom accessory over the content's bottom, beside the column, and the search
// tab's field under it. The groups above the tabs are the pages' own.
//
// A page that hides the tab bar has the tabs and the accessory go and come as
// [ColumnTabsHidingMotion] says. NEAR: that the accessory does, which stays in
// its place, and an open search with it.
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
  // How far the accessory stands in from the ends of the pages' rows, and how
  // much farther beside the column.
  //
  // Measured on the iOS 27.3 simulator, on both displays.
  static const double _accessoryInset = 30;
  static const double _accessoryColumnGap = 12;

  late final MotionClock _clock = MotionClockScope.of(context);
  late final _hiding = GlassTabBarHiding(
    clock: _clock,
    floats: false,
    inColumn: true,
    navigator: Navigator.maybeOf(context),
  );
  late final _shiftX = MotionSelection(
    () => _stands ? 0.0 : ColumnTabsHidingMotion.away.dx * _outward,
    clock: _clock,
  );
  late final _shiftY = MotionSelection(
    () => _stands ? 0.0 : ColumnTabsHidingMotion.away.dy,
    clock: _clock,
  );

  bool get _stands => _hiding.takesTouches.value;

  // How far the search tab's search has the accessory up.
  final _lift = ValueNotifier<double>(0);

  @override
  void dispose() {
    _lift.dispose();
    super.dispose();
  }

  // The way to the edge the column runs along.
  double get _outward => switch (widget.column.side) {
    GlassBarColumnSide.left => -1,
    GlassBarColumnSide.right => 1,
  };

  Widget _hides(Widget child, {bool shifts = false}) => MotionTransition(
    opacity: _hiding.shown,
    translateX: shifts ? _shiftX : null,
    translateY: shifts ? _shiftY : null,
    child: MotionVisibility(
      visible: _hiding.takesTouches,
      maintainPaint: true,
      child: TabContentShown(shown: _hiding.takesTouches, child: child),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bar = widget.bar;
    final (:side, :width, :height, :room, :foot) = widget.column;
    final tabs = GlassTabColumn.heightOf(bar);
    // Under the one button the column always has room for
    // ([BarRoom.columnOf]), as in a sheet that became a capsule (iOS 27.3
    // simulator), which cuts them.
    final tabsTop = math.max(room.bottom - tabs, room.top + glassColumnWidth);
    final cut = tabsTop + TabColumnSelectorLayout.button.height > height;
    final accessory = bar.bottomAccessory != null;
    final (searches, searching) = switch (bar.trailing) {
      GlassTabBarSearch(:final controller) => (true, controller.isOpen),
      _ => (false, false),
    };
    // NEAR: that the content clears a search's field in the bottom row.
    final bottom = math.max(
      media.padding.bottom,
      switch ((accessory, searching)) {
        (true, false) => foot + TabBarLayout.accessoryHeight,
        (true, true) =>
          foot + TabBarLayout.accessoryHeight + GlassTabColumnSearch.room,
        (false, true) => foot + glassColumnWidth,
        (false, false) => 0.0,
      },
    );
    final sides = BarRoom.sidesOf(
      context,
      inset: BarRoom.navigationInsetOf(context),
    );
    double accessoryInsetAt(GlassBarColumnSide at) =>
        _accessoryInset + (at == side ? _accessoryColumnGap : 0);
    return ChromeHost(
      edges: ChromeEdges(
        top: null,
        topExtent: media.padding.top,
        bottom: accessory || searching ? GlassBarScrollEdge.floating : null,
        bottomExtent: bottom,
        background: widget.background,
      ),
      tabBar: _hiding,
      tabBarClearance: bottom - media.padding.bottom,
      columnTabs: tabs,
      child: _ChromeParts(
        children: [
          MediaQuery(
            data: media.copyWith(
              padding: media.padding.copyWith(bottom: bottom),
            ),
            child: _read(0, widget.child),
          ),
          if (accessory)
            Positioned(
              key: const ValueKey('accessory'),
              left: sides.left + accessoryInsetAt(GlassBarColumnSide.left),
              right: sides.right + accessoryInsetAt(GlassBarColumnSide.right),
              bottom: foot,
              height: TabBarLayout.accessoryHeight,
              child: _read(
                1,
                ClearOfToasts(
                  edge: AxisDirection.down,
                  shown: _hiding.takesTouches,
                  child: _hides(
                    MotionTransition(
                      translateY: _lift,
                      child: GlassTabColumnAccessory(bar: bar),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            key: const ValueKey('tabs'),
            left: side == GlassBarColumnSide.left ? room.left : null,
            right: side == GlassBarColumnSide.right
                ? width - room.left - glassColumnWidth
                : null,
            bottom: height - tabsTop - tabs,
            child: _read(
              2,
              // A tab bar with none of its tabs in sight has nothing to say.
              ExcludeSemantics(
                excluding: cut,
                child: _hides(GlassTabColumn(bar: bar), shifts: true),
              ),
            ),
          ),
          if (searches)
            Positioned.fill(
              key: const ValueKey('search'),
              child: _read(
                3,
                _hides(
                  GlassTabColumnSearch(
                    bar: bar,
                    side: side,
                    inset: switch (side) {
                      GlassBarColumnSide.left => room.left,
                      GlassBarColumnSide.right =>
                        width - room.left - glassColumnWidth,
                    },
                    top: tabsTop + tabs - glassColumnWidth,
                    lift: _lift,
                  ),
                  shifts: !searching,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
