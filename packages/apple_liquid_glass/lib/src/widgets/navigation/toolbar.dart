import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/motions/search_motion.dart';
import 'package:apple_liquid_glass/src/widgets/controls/button.dart';
import 'package:apple_liquid_glass/src/widgets/controls/search_field.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_entry.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_navigators.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_page_scaffold.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/search_host.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/navigation/toolbar.style.g.dart';

/// The look of a [GlassToolbar].
///
/// See also:
///
///  * [GlassToolbar], which wears it.
///  * [GlassBarItemStyle], the look of the toolbar's items.
///  * `GlassNavigationBarStyle`, the style of the navigation bar.
@immutable
class const GlassToolbarStyle({
  /// The look of the toolbar's items and of its search's close button.
  final GlassBarItemStyle? itemStyle,

  /// The geometry of the toolbar's capsules and buttons; null for iOS's,
  /// [GlassBarMetrics.toolbar], or [GlassBarMetrics.compactToolbar] in a window
  /// compact in height ([GlassToolbar.metricsOf]).
  ///
  /// The toolbar is as tall as their [GlassBarMetrics.capsuleHeight], which
  /// the page lays its content out by.
  ///
  /// Fidelity. Only iOS's metrics are measured.
  final GlassBarMetrics? metrics,

  /// The glass of the toolbar's capsules; regular by default. Its tint fills
  /// every capsule, as SwiftUI's `toolbarBackground` does; a prominent
  /// item's capsule keeps its own tint on the same glass.
  final Glass? glass,
}) extends GlassStyle<GlassToolbarStyle> with _$GlassToolbarStyle {
  /// Creates a style.
  this;
}

/// An iOS 27 toolbar: glass capsules floating over the bottom of the
/// screen.
///
/// UIKit: `UIToolbar` with `toolbarItems`. SwiftUI: `toolbar` with
/// `ToolbarItem(placement: .bottomBar)`. Flutter: a bottom bar of
/// `CupertinoButton`s.
///
/// The [items] stand in capsules 48 points tall, adjacent items sharing one, a
/// [GlassBarSpacer.flexible] where UIKit puts its flexible space; capsules that
/// come within 12 points fuse on liquid glass. They sit 28 points from the
/// sides and the bottom of the screen; in a window compact in height, a phone
/// in landscape, the capsules are 44 tall and 24 points above the bottom, and
/// the largest text changes neither. A keyboard covers them: they stay at the
/// bottom under it, as UIKit's navigation controller toolbar does. Put it in a
/// [GlassPageScaffold]'s toolbar. The glass pages of a navigator share one
/// toolbar, as UIKit's navigation controller does: when a page's items change,
/// or another page comes, its capsules change as `setToolbarItems(_:animated:)`
/// changes them.
///
/// A [GlassBarItem.search] makes it iOS 27's bottom search bar
/// (`UISearchController` in the toolbar), drawn with its page: the field
/// fills the room between the items before and after it, 12 points from
/// each, every item 48 points tall. Its [GlassSearchController] opens and
/// closes the search, and hears when the field's focus or close button
/// does. Focusing the field starts the
/// search as the keyboard starts to rise: on one spring (0.25 s, bounce 0.1)
/// the field widens to 8 points from the sides and rises to 10 points above the
/// keyboard, the other items swell to 1.2 and fade where they stand, and a
/// close button travels in with the field from its resting place, growing from
/// 1.2 and sharpening from a blur. The close button ends the search 0.067 s
/// later: the text clears, the keyboard leaves, the field and the close button
/// return from where they were, without following the keyboard down, and the
/// items come back from the focused layout. Tapping elsewhere leaves the search
/// active, as in UIKit. As UIKit does, the field aims at the keyboard's final
/// top where the platform announces it ([GlassKeyboard.of], on iOS); elsewhere
/// it follows the keyboard's height in each frame ([GlassKeyboard.heightOf]),
/// as it does while a finger drags the keyboard. Without a keyboard the search
/// starts 0.3 s after the focus, a guard of this package: UIKit has no such
/// wait.
///
/// Fidelity. Measured: the capsules' sizes and places (bars passport, "Metrics"
/// and "Container spacing"; toolbar passport, "Which height when"). Fitted to
/// iPhone 16 Pro frames: the change of the items (bars passport, "Per-segment
/// transitions") and the delays of the bottom search (search passport, "Bottom
/// search toolbar"). From UIKit's code: the bottom search's spring (search
/// passport, "Bottom search toolbar").
///
/// See also:
///
///  * [GlassPageScaffold], the page that holds it.
///  * `GlassNavigationBar`, the bar at the top.
///  * [GlassToolbarStyle], its look.
///  * `GlassSafeAreaBar`, a bar of an app's own at an edge.
class const GlassToolbar({
  /// The capsules' items, leading to trailing.
  required final List<GlassBarEntry> items,

  /// The look of this toolbar, over the theme's [GlassToolbarStyle].
  final GlassToolbarStyle? style,

  /// Builds each button's content in place of the glyph or label the bar
  /// draws; the bar keeps the capsule, the input, the menu and what screen
  /// readers hear. Null draws the bar's own.
  ///
  /// Neither the back button nor a custom item goes through it.
  final GlassBarItemBuilder? itemBuilder,

  /// What accessibility reads for the search's close button; the localized
  /// "Close" when null.
  final String? closeSemanticLabel,
  super.key,
}) extends StatefulWidget implements GlassScaffoldBar {
  /// Creates a toolbar of [items].
  this;

  /// A style from plain values: the items' colors and text as
  /// [GlassBarItem.styleFrom] takes them, the capsules'
  /// [GlassToolbarStyle.glass] and the [GlassToolbarStyle.metrics].
  static GlassToolbarStyle styleFrom({
    Color? foregroundColor,
    Color? disabledForegroundColor,
    Color? prominentColor,
    Color? prominentForegroundColor,
    TextStyle? textStyle,
    Glass? glass,
    GlassBarMetrics? metrics,
  }) => GlassToolbarStyle(
    itemStyle: GlassBarItem.styleFrom(
      foregroundColor: foregroundColor,
      disabledForegroundColor: disabledForegroundColor,
      prominentColor: prominentColor,
      prominentForegroundColor: prominentForegroundColor,
      textStyle: textStyle,
    ),
    glass: glass,
    metrics: metrics,
  );

  /// The height of the toolbar's items in a window regular in height
  /// ([heightOf]).
  ///
  /// Measured (bars passport, "Metrics").
  static const double height = SearchTuning.fieldHeight;

  /// The space between the screen's sides and the outer items.
  ///
  /// Measured (bars passport, "Metrics").
  static const double sideInset = SearchTuning.restInset;

  /// The space between the screen's bottom and the items, past what the
  /// system takes ([BarRoom.bottomOf]), in a window regular in height
  /// ([bottomInsetOf]).
  ///
  /// Measured (bars passport, "Metrics").
  static const double bottomInset = SearchTuning.restInset;

  /// The space between the screen's bottom and the items in a window
  /// compact in height ([bottomInsetOf]).
  ///
  /// Measured (toolbar passport, "Which height when").
  static const double compactBottomInset = 24;

  /// The height of the items of a toolbar at [context]: its capsules'
  /// ([metricsOf]), [height] in a window regular in height and 44 in one
  /// compact in height.
  static double heightOf(BuildContext context) =>
      metricsOf(context).capsuleHeight;

  /// The space between the screen's bottom and the items of a toolbar at
  /// [context]: [bottomInset], or [compactBottomInset] in a window compact
  /// in height ([GlassEnvironment.verticalSizeClass]).
  static double bottomInsetOf(BuildContext context) =>
      GlassEnvironment.of(context).isRegularHeight
      ? bottomInset
      : compactBottomInset;

  /// How close glass items come before they fuse: the spacing of the glass
  /// container a bar's capsules share, constant through item changes.
  ///
  /// Measured on an iPhone 16 Pro and the iOS simulator (bars passport,
  /// "Container spacing").
  static const double fusion = 12;

  /// The geometry of the capsules and buttons of a toolbar at [context]:
  /// the theme's [GlassToolbarStyle.metrics], else iOS's,
  /// [GlassBarMetrics.toolbar] in a window regular in height and
  /// [GlassBarMetrics.compactToolbar] in one compact in height.
  static GlassBarMetrics metricsOf(BuildContext context) =>
      GlassTheme.styleOf<GlassToolbarStyle>(context)?.metrics ??
      _windowMetricsOf(context);

  static GlassBarMetrics _windowMetricsOf(BuildContext context) =>
      GlassEnvironment.of(context).isRegularHeight
      ? GlassBarMetrics.toolbar
      : GlassBarMetrics.compactToolbar;

  // This toolbar's style over the theme's, at iOS's metrics for the window.
  GlassToolbarStyle _lookAt(BuildContext context) => GlassTheme.resolveStyle(
    context,
    style,
    GlassToolbarStyle(metrics: _windowMetricsOf(context)),
  );

  /// The items' height and inset in a window regular in height; a
  /// [GlassPageScaffold] asks [extentOf], which reads the toolbar's style and
  /// the window's.
  @override
  Size get preferredSize => const Size.fromHeight(height + bottomInset);

  /// The height of the items at [context], their [style]'s metrics over the
  /// theme's ([heightOf] without a style), above their inset from the
  /// screen's bottom ([bottomInsetOf]), or above what the system takes there
  /// where that is more.
  @override
  double extentOf(BuildContext context) =>
      BarRoom.bottomOf(context, inset: bottomInsetOf(context)) +
      _lookAt(context).metrics!.capsuleHeight;

  @override
  GlassBarEdge get edge => GlassBarEdge.floating;

  /// 0: a toolbar scrolls nothing away.
  @override
  double scrolledUnderAfterOf(BuildContext context) => 0;

  @override
  State<GlassToolbar> createState() => _GlassToolbarState();
}

class _GlassToolbarState() extends State<GlassToolbar> {
  late final _bar = GlassBarClient(this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bar.resolve(context);
  }

  @override
  void dispose() {
    _bar.dispose();
    super.dispose();
  }

  static Widget _fieldOf(GlassBarSearchItem item) {
    final field = item.field;
    assert(
      field is! GlassSearchField ||
          identical(field.controller, item.controller),
      "A search item's GlassSearchField takes the item's controller.",
    );
    return field ?? GlassSearchField(controller: item.controller);
  }

  static Widget _button(GlassBarItem item) => switch (item) {
    GlassBarCustomItem(:final child) => child,
    GlassBarSearchItem() => const SizedBox.shrink(),
    GlassBarButton(
      :final onPressed,
      :final icon,
      :final label,
      :final semanticLabel,
      prominent: true,
    ) =>
      GlassButton.prominent(
        onPressed: onPressed,
        semanticLabel: semanticLabel,
        child: icon ?? label!,
      ),
    GlassBarButton(
      :final onPressed,
      :final icon,
      :final label,
      :final semanticLabel,
    ) =>
      GlassButton(
        onPressed: onPressed,
        semanticLabel: semanticLabel,
        child: icon ?? label!,
      ),
  };

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final link = _bar.target;
    final style = widget._lookAt(context);
    final metrics = style.metrics!;
    final look = glassBarLookAt(
      context,
      style.itemStyle,
      metrics,
      glass: style.glass,
      itemBuilder: widget.itemBuilder,
    );
    assert(
      items.whereType<GlassBarSearchItem>().length <= 1,
      'A toolbar holds one search item.',
    );
    assert(
      !items.any(
        (entry) =>
            entry is GlassBarCustomItem && entry.child is GlassSearchField,
      ),
      'A search field in a toolbar is a GlassBarItem.search, which gives it '
      "the search's motion.",
    );
    final search = items.indexWhere((entry) => entry is GlassBarSearchItem);
    final shown = GlassTabShown.of(context);
    if (!shown) _bar.withdraw();
    if (search >= 0) {
      if (shown) link.host.declareToolbar(link, null, look: look, by: this);
      return _SearchBar(
        itemStyle: style.itemStyle,
        leading: [
          for (final entry in items.take(search))
            if (entry is GlassBarItem) _button(entry),
        ],
        field: _fieldOf(items[search] as GlassBarSearchItem),
        controller: (items[search] as GlassBarSearchItem).controller,
        trailing: [
          for (final entry in items.skip(search + 1))
            if (entry is GlassBarItem) _button(entry),
        ],
        closeSemanticLabel:
            widget.closeSemanticLabel ??
            GlassLocalizations.of(context).closeButtonLabel,
      );
    }
    if (shown) link.host.declareToolbar(link, items, look: look, by: this);
    final standalone = _bar.standalone;
    final rest = BarRoom.bottomOf(
      context,
      inset: GlassToolbar.bottomInsetOf(context),
    );
    final height = metrics.capsuleHeight;
    if (standalone == null) return SizedBox(height: height + rest);
    return Padding(
      padding: EdgeInsets.only(bottom: rest),
      child: SizedBox(
        height: height,
        child: GlassBarView(
          host: standalone,
          only: GlassBarKind.toolbar,
          sides: BarRoom.sidesOf(context, inset: GlassToolbar.sideInset),
        ),
      ),
    );
  }
}

class const _SearchBar({
  required final GlassBarItemStyle? itemStyle,
  required final List<Widget> leading,
  required final Widget field,
  required final GlassSearchController controller,
  required final List<Widget> trailing,
  required final String closeSemanticLabel,
}) extends StatefulWidget {
  @override
  State<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState() extends State<_SearchBar> with SearchLaw {
  late final MotionClock _clock;
  late final _motion = SearchMotion(clock: _clock);
  late final _progress = _motion.select((m) => m.progress);
  late final _swell = _motion.select(
    (m) => 1 + (SearchMotion.appearScale - 1) * m.progress,
  );
  late final _fade = _motion.select((m) => 1 - m.progress);
  late final _arriveScale = _motion.select(
    (m) =>
        SearchMotion.appearScale + (1 - SearchMotion.appearScale) * m.progress,
  );
  late final _arriveBlur = _motion.select(
    (m) => SearchMotion.appearBlur * (1 - m.progress),
  );
  @override
  late final ValueListenable<bool> returned = _motion.select(
    (m) => m.progress == 0,
  );

  // How far the field has come into focus for the navigation bar, which
  // rises out of the way with the page as the field takes the focus and
  // stands back at once when it lets it go.
  late final _rise = MotionValue<double>(
    0,
    spring: SearchMotionInternal.toolbarBarSpring,
    converter: MotionConverter.opacity,
    clock: _clock,
  );
  ValueNotifier<double>? _searching;

  @override
  void initState() {
    super.initState();
    _clock = MotionClockScope.of(context);
    _rise.addListener(_rose);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final searching = PageLift.searchingOf(context);
    if (identical(searching, _searching)) return;
    _searching?.value = 0;
    _searching = searching;
    _rose();
  }

  void _rose() => _searching?.value = _rise.value;

  @override
  void dispose() {
    _rise.removeListener(_rose);
    _searching?.value = 0;
    super.dispose();
  }

  @override
  void begin(double t, {required double keyboard}) {
    _rise.retarget(t, 1);
    if (_motion.isFocused) return;
    if (keyboard > 0) {
      _motion.focus(t);
    } else {
      _motion.focusAfterKeyboard(t);
    }
  }

  @override
  void end(double t) {
    _rise.snap(t, 0);
    _motion.unfocus(t);
  }

  @override
  void keyboardRose(double t) =>
      _motion.keyboardRose(t, lag: SearchMotion.keyboardLag);

  @override
  Widget build(BuildContext context) {
    final rtl = context.isRightToLeft;
    final itemStyle = widget.itemStyle;
    final sides = BarRoom.sidesOf(context, inset: GlassToolbar.sideInset);
    Widget item(_Slot slot, Widget child) => LayoutId(
      id: slot,
      child: MotionTransition(scale: _swell, opacity: _fade, child: child),
    );
    return MotionScope(
      motion: _motion,
      child: SearchHost(
        law: this,
        field: widget.field,
        controller: widget.controller,
        closeLabel: widget.closeSemanticLabel,
        closeColor: itemStyle?.foregroundColor?.resolve(const {}),
        builder: (context, parts) => Padding(
          padding: EdgeInsets.only(
            left: sides.left - GlassToolbar.sideInset,
            right: sides.right - GlassToolbar.sideInset,
          ),
          child: CustomMultiChildLayout(
            delegate: _SearchLayout(
              progress: _progress,
              leading: widget.leading.length,
              trailing: widget.trailing.length,
              keyboard: parts.keyboard,
              returning: parts.held,
              rtl: rtl,
            ),
            children: [
              for (var i = 0; i < widget.leading.length; i++)
                item((_SlotKind.leading, i), widget.leading[i]),
              LayoutId(id: (_SlotKind.field, 0), child: parts.field),
              for (var i = 0; i < widget.trailing.length; i++)
                item((_SlotKind.trailing, i), widget.trailing[i]),
              LayoutId(
                id: (_SlotKind.close, 0),
                child: MotionTransition(
                  opacity: _progress,
                  scale: _arriveScale,
                  blur: _arriveBlur,
                  child: parts.close,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _SlotKind() {
  leading,
  trailing,
  field,
  close,
}

typedef _Slot = (_SlotKind, int);

/// Places a bottom search bar's items, field and close button where the
/// transition's progress has them: the field between its resting and its
/// focused capsule; the close button with it on the way in and where it
/// stood on the way back; the items where they rest on the way in and
/// coming back from the focused layout without a keyboard. It stands as
/// tall as the field above the keyboard needs, and lays out again as the
/// progress or the keyboard moves, without a build.
class _SearchLayout({
  required final ValueListenable<double> progress,
  required final int leading,
  required final int trailing,
  required final ValueListenable<double> keyboard,
  required final ValueListenable<bool> returning,
  required final bool rtl,
}) extends MultiChildLayoutDelegate {
  this : super(relayout: Listenable.merge([progress, keyboard, returning]));

  @override
  Size getSize(BoxConstraints constraints) => constraints.constrain(
    Size(
      constraints.maxWidth,
      math.max(
        RawGlassSearchField.height + SearchTuning.restInset,
        keyboard.value + SearchTuning.keyboardGap + RawGlassSearchField.height,
      ),
    ),
  );

  @override
  void performLayout(Size size) {
    const h = RawGlassSearchField.height;
    final item = BoxConstraints(
      minWidth: h,
      minHeight: h,
      maxHeight: h,
      maxWidth: size.width,
    );
    List<double> measure(int count, _SlotKind kind) => [
      for (var i = 0; i < count; i++) layoutChild((kind, i), item).width,
    ];
    final leadWidths = measure(leading, _SlotKind.leading);
    final trailWidths = measure(trailing, _SlotKind.trailing);
    final rest = searchBarLayout(
      width: size.width,
      bottom: size.height - SearchTuning.restInset,
      focused: false,
      leading: leadWidths,
      trailing: trailWidths,
      rtl: rtl,
    );
    SearchBarGeometry focusedAbove(double keyboard) => searchBarLayout(
      width: size.width,
      bottom: size.height - keyboard - SearchTuning.keyboardGap,
      focused: true,
      leading: leadWidths,
      trailing: trailWidths,
      rtl: rtl,
    );
    final focused = focusedAbove(keyboard.value);
    final bare = focusedAbove(0);
    final p = progress.value;
    final back = returning.value;
    Rect slotOf(Rect resting, Rect away) =>
        back ? lerpRect(resting, away, p) : resting;
    for (var i = 0; i < leading; i++) {
      positionChild(
        (_SlotKind.leading, i),
        slotOf(rest.leading[i], bare.leading[i]).topLeft,
      );
    }
    for (var i = 0; i < trailing; i++) {
      positionChild(
        (_SlotKind.trailing, i),
        slotOf(rest.trailing[i], bare.trailing[i]).topLeft,
      );
    }
    final field = lerpRect(rest.field, focused.field, p);
    layoutChild((_SlotKind.field, 0), BoxConstraints.tight(field.size));
    positionChild((_SlotKind.field, 0), field.topLeft);
    final close = back ? focused.close : lerpRect(rest.close, focused.close, p);
    layoutChild((_SlotKind.close, 0), BoxConstraints.tight(close.size));
    positionChild((_SlotKind.close, 0), close.topLeft);
  }

  @override
  bool shouldRelayout(_SearchLayout oldDelegate) =>
      leading != oldDelegate.leading ||
      trailing != oldDelegate.trailing ||
      rtl != oldDelegate.rtl ||
      !identical(progress, oldDelegate.progress) ||
      !identical(keyboard, oldDelegate.keyboard) ||
      !identical(returning, oldDelegate.returning);
}
