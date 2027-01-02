import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/direction.dart';
import 'package:apple_liquid_glass/src/foundation/leaving.dart';
import 'package:apple_liquid_glass/src/raw/scroll_from_top.dart';
import 'package:apple_liquid_glass/src/raw/search_controller.dart';
import 'package:apple_liquid_glass/src/raw/selector.dart';
import 'package:apple_liquid_glass/src/raw/selector_values.dart';
import 'package:apple_liquid_glass/src/raw/tab_bar_values.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/widgets.dart' show MotionScroll;
export 'package:apple_liquid_glass/motion_laws.dart'
    show GlassTabBarMetrics, GlassTabBarMinimizeBehavior;

part 'package:apple_liquid_glass/src/raw/tab_bar_accessory.dart';
part 'package:apple_liquid_glass/src/raw/tab_bar_group.dart';
part 'package:apple_liquid_glass/src/raw/tab_bar_minimize.dart';

/// A tab bar with the behavior of iOS 27's and no look of its own: the tabs
/// under their lens, the circle it minimizes into, a circle beside it and an
/// accessory above it. The builders decide how each of them looks.
///
/// UIKit: `UITabBar` with `tabBarMinimizeBehavior` and `bottomAccessory`.
/// SwiftUI: `TabView`. Flutter: `NavigationBar`, `CupertinoTabBar`.
///
/// The tabs are a [RawGlassSelector] with a [TabBarSelectorLayout]: [builder]
/// and [itemBuilder] draw them, and a finger, a key and a screen reader find
/// them, as there. Around it the bar
///
///  * minimizes into a circle at its leading end as the content [scroll]
///    follows scrolls, as [minimizeBehavior] says. The bar's
///    [GlassSelectorDetails.body] turns into the circle, its
///    [GlassSelectorDetails.lens] fades, and each item follows by
///    [GlassSelectorItemDetails.minimized]. A tap on the circle, a tap on
///    the status bar ([statusBarTaps]) and a scroll back expand it;
///  * stands what [trailingBuilder] builds in a circle at its trailing end, as
///    large as the bar's own beside a minimized bar, and lets it slide and fade
///    in and out as it comes and goes, the tabs making room;
///  * carries an [accessory] above it, which goes beside the circle of a
///    minimized bar and back: [accessoryBuilder] draws what it stands on.
///
/// None of its motion builds a widget again: what the builders read comes as
/// frames to listen to.
///
/// It lays itself out in the width it is given and is [heightOf] tall; where it
/// stands over a page, its margins and the room the page keeps for it are the
/// page's, as `GlassFloatingTabBar.custom` and the `chromeBuilder` of a
/// `GlassTabScaffold` have them.
///
/// ```dart
/// RawGlassTabBar(
///   itemCount: 3,
///   selectedIndex: tab,
///   onChanged: (index) => setState(() => tab = index),
///   itemLabels: const ['Today', 'Garden', 'Journal'],
///   minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
///   scroll: GlassContentScroll.maybeFollowedOf(context),
///   itemBuilder: (context, item) => Icon(icons[item.index]),
///   builder: (context, details) => Stack(
///     children: [
///       Positioned.fill(child: GlassSelectorBody(details: details)),
///       details.items(lens: GlassSelectorLens(details: details)),
///     ],
///   ),
///   trailingBuilder: (context, details) => GlassButton(
///     onPressed: compose,
///     semanticLabel: 'Compose',
///     child: const Icon(CupertinoIcons.pencil),
///   ),
/// )
/// ```
///
/// See also:
///
///  * `GlassTabBar`, the iOS bar built on it, with tabs, badges and a search.
///  * [RawGlassSelector], the tabs alone, for a bar that does none of the rest.
///  * [TabBarMinimizeMotion], the motion it minimizes on.
class const RawGlassTabBar({
  /// The number of tabs.
  required final int itemCount,

  /// The selected tab, clamped to the tabs, or null for none
  /// ([RawGlassSelector.selectedIndex]).
  required final int? selectedIndex,

  /// Called with the tab the user selects; with [onReselected] null too, the
  /// tabs are disabled.
  ///
  /// A bar whose [selectedIndex] does not follow returns to it.
  required final ValueChanged<int>? onChanged,

  /// Builds each tab, as it stands in the bar and as the lens and the circle of
  /// a minimized bar show it ([GlassSelectorItemDetails.isCopy]).
  required final GlassSelectorItemBuilder itemBuilder,

  /// Builds the look of the bar: what the tabs stand on, and their lens.
  required final GlassSelectorBuilder builder,

  /// Called with the selected tab when the user selects it again
  /// ([RawGlassSelector.onReselected]); a tap on the circle of a minimized bar
  /// expands it instead.
  final ValueChanged<int>? onReselected,

  /// The tabs that cannot be selected.
  final Set<int> disabledItems = const {},

  /// What identifies each tab across changes of the tabs, or null to identify
  /// them by position ([RawGlassSelector.itemKeys]).
  final List<Object>? itemKeys,

  /// The numbers the bar lays itself out by; `GlassTabBar.metricsOf` has those
  /// of the window.
  ///
  /// Tell it in [GlassTabBarMetrics.glyphCenter] how far down the middle of
  /// your glyph stands: from there it goes to the middle of the circle as the
  /// bar minimizes. An item that is its glyph alone has it at half the height.
  final GlassTabBarMetrics metrics = GlassTabBarMetrics.compact,

  /// When the bar minimizes as the content under it scrolls.
  final GlassTabBarMinimizeBehavior minimizeBehavior =
      GlassTabBarMinimizeBehavior.never,

  /// The scroll view whose scrolling minimizes the bar, or null for none;
  /// `GlassContentScroll.maybeFollowedOf` finds the page's.
  final ValueListenable<MotionScroll?>? scroll,

  /// Notifies as the content is about to scroll to its top from afar, which
  /// expands the bar at once, or null for nothing that does;
  /// `GlassContentScroll.maybeStatusBarTapsOf` tells of the taps on the status
  /// bar.
  final Listenable? statusBarTaps,

  /// Builds what stands in a circle at the trailing end, or null for none.
  ///
  /// The bar stands at the leading side then, and the circle
  /// [GlassTabBarMetrics.circleSize] across; beside a minimized bar it shrinks
  /// to [GlassTabBarMetrics.minimizedSize]. What is built fills it.
  final GlassTabBarTrailingBuilder? trailingBuilder,

  /// What stands on an accessory above the bar, or null for none; it takes an
  /// [accessoryBuilder].
  ///
  /// It keeps its state as the accessory goes beside the circle and back, and
  /// as the bar around it changes.
  final Widget? accessory,

  /// Builds the [accessory], and what it stands on.
  final GlassTabBarAccessoryBuilder? accessoryBuilder,

  /// Builds something around the tabs and the trailing, such as a
  /// `GlassContainer`, in which the glass of both runs together as it comes
  /// close; null for nothing.
  final GlassTabBarGroupBuilder? groupBuilder,

  /// Where the tabs publish their states, or null for their own
  /// ([RawGlassSelector.statesController]).
  final WidgetStatesController? statesController,

  /// The focus node of the tabs, or null for their own.
  final FocusNode? focusNode,

  /// Whether the tabs take focus when the bar first appears.
  final bool autofocus = false,

  /// What accessibility reads for the tabs as a whole.
  final String? semanticLabel,

  /// What accessibility reads for each tab, or null for none; the tabs' own
  /// semantics are not read.
  final List<String?>? itemLabels,

  /// What accessibility reads after each tab's label, such as a badge's count,
  /// or null for none.
  final List<String?>? itemValues,

  /// Builds what shows in the middle of the window while a finger rests on a
  /// tab at an accessibility text size
  /// ([RawGlassSelector.largeContentBuilder]).
  final NullableIndexedWidgetBuilder? largeContentBuilder,
  super.key,
}) extends StatefulWidget {
  /// Creates a bar of [itemCount] tabs.
  this
    : assert(
        accessory == null || accessoryBuilder != null,
        'A RawGlassTabBar has no look: give its accessory an '
        'accessoryBuilder that draws it.',
      );

  /// The height of a bar laid out by [metrics]: the bar's own and, with
  /// [accessory], that of the accessory above it.
  static double heightOf(
    GlassTabBarMetrics metrics, {
    required bool accessory,
  }) =>
      metrics.height +
      (accessory
          ? TabBarLayout.accessoryGap + TabBarLayout.accessoryHeight
          : 0);

  Widget? _circle({
    required ValueListenable<double> minimized,
    bool Function()? expand,
  }) => switch (trailingBuilder) {
    final builder? => Builder(
      builder: (context) => builder(
        context,
        expand == null
            ? GlassTabBarTrailingDetails(minimized: minimized, metrics: metrics)
            : GlassTabBarTrailingDetails(
                minimized: minimized,
                metrics: metrics,
                expand: expand,
              ),
      ),
    ),
    null => null,
  };

  @override
  State<RawGlassTabBar> createState() => _RawGlassTabBarState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IntProperty('itemCount', itemCount))
      ..add(IntProperty('selectedIndex', selectedIndex, defaultValue: null))
      ..add(ObjectFlagProperty<ValueChanged<int>>.has('onChanged', onChanged))
      ..add(
        ObjectFlagProperty<ValueChanged<int>>.has('onReselected', onReselected),
      )
      ..add(
        IterableProperty<int>(
          'disabledItems',
          disabledItems,
          defaultValue: const <int>{},
        ),
      )
      ..add(IterableProperty<Object>('itemKeys', itemKeys, defaultValue: null))
      ..add(
        DiagnosticsProperty<GlassTabBarMetrics>(
          'metrics',
          metrics,
          defaultValue: GlassTabBarMetrics.compact,
        ),
      )
      ..add(
        EnumProperty<GlassTabBarMinimizeBehavior>(
          'minimizeBehavior',
          minimizeBehavior,
          defaultValue: GlassTabBarMinimizeBehavior.never,
        ),
      )
      ..add(
        DiagnosticsProperty<ValueListenable<MotionScroll?>>(
          'scroll',
          scroll,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<Listenable>(
          'statusBarTaps',
          statusBarTaps,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<GlassTabBarTrailingBuilder>.has(
          'trailingBuilder',
          trailingBuilder,
        ),
      )
      ..add(
        ObjectFlagProperty<GlassTabBarAccessoryBuilder>.has(
          'accessoryBuilder',
          accessoryBuilder,
        ),
      )
      ..add(
        ObjectFlagProperty<GlassTabBarGroupBuilder>.has(
          'groupBuilder',
          groupBuilder,
        ),
      )
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'statesController',
          statesController,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<FocusNode>(
          'focusNode',
          focusNode,
          defaultValue: null,
        ),
      )
      ..add(FlagProperty('autofocus', value: autofocus, ifTrue: 'autofocus'))
      ..add(StringProperty('semanticLabel', semanticLabel, defaultValue: null))
      ..add(
        IterableProperty<String?>('itemLabels', itemLabels, defaultValue: null),
      )
      ..add(
        IterableProperty<String?>('itemValues', itemValues, defaultValue: null),
      )
      ..add(
        ObjectFlagProperty<NullableIndexedWidgetBuilder>.has(
          'largeContentBuilder',
          largeContentBuilder,
        ),
      );
  }
}

// Moves the tabs, with their lens, focus and motion, and the accessory's
// content between the hosts that a change of the bar picks.
class _RawGlassTabBarState() extends State<RawGlassTabBar> {
  final _tabs = GlobalKey(debugLabel: 'RawGlassTabBar tabs');
  final _accessory = GlobalKey(debugLabel: 'RawGlassTabBar accessory');

  Widget _bar(GlassSelectorCollapse? collapse, {required TabBarHost host}) =>
      RawGlassSelector(
        key: _tabs,
        layout: TabBarSelectorLayout(
          spans: collapse != null,
          host: host,
          metrics: widget.metrics,
        ),
        collapse: collapse,
        itemCount: widget.itemCount,
        itemKeys: widget.itemKeys,
        selectedIndex: widget.selectedIndex,
        onChanged: widget.onChanged,
        onReselected: widget.onReselected,
        disabledItems: widget.disabledItems,
        statesController: widget.statesController,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        semanticLabel: widget.semanticLabel,
        itemLabels: widget.itemLabels,
        itemValues: widget.itemValues,
        largeContentBuilder: widget.largeContentBuilder,
        itemBuilder: widget.itemBuilder,
        builder: widget.builder,
      );

  @override
  Widget build(BuildContext context) {
    final stage = TabBarSearchStage.maybeOf(context);
    final accessory = switch (widget.accessory) {
      final child? => KeyedSubtree(key: _accessory, child: child),
      null => null,
    };
    return _StandingOrMinimizing(
      alone:
          stage == null &&
          !widget.minimizeBehavior.minimizes &&
          accessory == null,
      standing: () {
        final circle = widget._circle(
          minimized: const AlwaysStoppedAnimation(0),
        );
        return _BarGroup(
          circle: circle,
          metrics: widget.metrics,
          around: widget.groupBuilder,
          bar: _bar(
            null,
            host: circle == null ? TabBarHost.none : TabBarHost.circle,
          ),
        );
      },
      minimizing: (key) => _MinimizingBar(
        key: key,
        core: widget,
        accessory: accessory,
        stage: stage,
        bar: _bar,
      ),
    );
  }
}

/// What a search tab lays the parts of a [RawGlassTabBar] out with, over the
/// whole bottom of the screen and not in the bar's own box.
@internal
final class const TabBarSearchStageDetails({
  /// What minimizes the bar.
  required final TabBarCollapse collapse,

  /// Whether the bar has an accessory, one on its way out not counted.
  required final bool hasAccessory,

  /// Builds the accessory in its places beside a search, or null where there is
  /// none to show.
  required final Widget? Function(
    TabBarAccessoryPlaces places, [
    TabBarAccessorySearch? search,
  ])
  accessoryAt,

  /// Builds the tabs, a circle beside them, under what collapses them.
  required final Widget Function(GlassSelectorCollapse collapse) bar,
}) {
  /// Describes the parts.
  this;
}

/// Has the [RawGlassTabBar] under it stand beside a search tab, which lays it
/// out and holds it in its circle while the search is open.
@internal
class const TabBarSearchStage({
  /// The search.
  required final GlassSearchController controller,

  /// Lays out the bar's parts and the search.
  required final Widget Function(
    BuildContext context,
    TabBarSearchStageDetails details,
  )
  builder,
}) {
  /// Stands a bar beside the search of [controller].
  this;

  /// The stage around the bar at [context], or null for one that lays itself
  /// out.
  static TabBarSearchStage? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<TabBarSearchStageScope>()
      ?.stage;
}

/// Gives the [RawGlassTabBar] under it its [stage].
@internal
class const TabBarSearchStageScope({
  /// The stage, or null for a bar that lays itself out.
  required final TabBarSearchStage? stage,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Gives [child] its [stage].
  this;

  @override
  bool updateShouldNotify(TabBarSearchStageScope oldWidget) =>
      !identical(stage, oldWidget.stage);
}
