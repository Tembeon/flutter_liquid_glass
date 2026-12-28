import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/direction.dart';
import 'package:apple_liquid_glass/src/foundation/environment.dart';
import 'package:apple_liquid_glass/src/foundation/phone_window.dart';
import 'package:apple_liquid_glass/src/foundation/presentation_stack.dart'
    show isOfSamePresentation;
import 'package:apple_liquid_glass/src/motion_laws/bar_column.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// How far in from its sides something covers the box the bars under it
/// stand in, such as a tab sidebar over a column's leading side or a
/// hinge's band at the side where a split's columns meet: their rows start
/// past it, and a bar's title centers on the rest, as UIKit's bars beside a
/// tab sidebar (iOS 27.2) and in a split on the iPhone Duo half open (fold
/// passport) do.
@internal
class const GlassBarInset({
  required super.child,

  /// The covered part of the leading side.
  final double leading = 0,

  /// The covered part of the trailing side.
  final double trailing = 0,

  /// Whether what covers the leading side is iPhone Duo's column of bars, which
  /// has other bars' items: an outer item of the navigation row goes up to it,
  /// as beside the column of its own page, and a title keeps its distance.
  final bool leadingIsColumn = false,
  super.key,
}) extends InheritedWidget {
  /// Starts the bars of [child] [leading] points in from the leading side
  /// and ends them [trailing] points in from the trailing side.
  this;

  /// The covered parts of the left and right sides around [context], 0 for
  /// none.
  ///
  /// What covers the container a presentation was shown in covers the
  /// presentation only where its own safe area says so.
  static BarSides of(BuildContext context) {
    final inset = context.dependOnInheritedWidgetOfExactType<GlassBarInset>();
    if (inset == null) return (left: 0, right: 0);
    final (:left, :right) = context.isRightToLeft
        ? (left: inset.trailing, right: inset.leading)
        : (left: inset.leading, right: inset.trailing);
    if (left == 0 && right == 0 ||
        isOfSamePresentation<GlassBarInset>(context)) {
      return (left: left, right: right);
    }
    final safe = MediaQuery.paddingOf(context);
    return (
      left: math.min(left, safe.left),
      right: math.min(right, safe.right),
    );
  }

  // The sides of the box around [context] that the column covers.
  static ({bool left, bool right}) _columnAt(BuildContext context) {
    final leads =
        context
            .dependOnInheritedWidgetOfExactType<GlassBarInset>()
            ?.leadingIsColumn ??
        false;
    final rtl = context.isRightToLeft;
    return (left: leads && !rtl, right: leads && rtl);
  }

  @override
  bool updateShouldNotify(GlassBarInset oldWidget) =>
      leading != oldWidget.leading ||
      trailing != oldWidget.trailing ||
      leadingIsColumn != oldWidget.leadingIsColumn;
}

/// The height of an iPhone's and an iPad's navigation bar row under the status
/// bar.
///
/// Measured (bars passport, "Metrics").
@internal
const double navigationRowHeight = 54;

/// The navigation bar iOS 27 gives the pages of a window, the same for the
/// whole window: a split view's columns keep it whatever their own width.
@internal
enum NavigationBarSize() {
  /// An iPhone's, and a tablet or desktop window's while it is compact
  /// across: a [navigationRowHeight] row of [GlassBarMetrics.navigation]
  /// buttons, [BarRoom.navigationMarginOf] in from its box's sides.
  compact,

  /// A tablet or desktop window's regular across, as an iPad's: the buttons of
  /// [compact], 10 points in from its box's sides in every column, and past a
  /// tab sidebar beside them.
  ///
  /// Measured on the iOS 27.2 simulator, on an iPad Pro 11 inch (bars passport,
  /// "In an iPad window"; split view passport, "iPad 11 inch, full window").
  tablet,

  /// iPhone Duo's, on either display, with its bar column or without: a 58
  /// point row of [GlassBarMetrics.tallNavigation] buttons 20 points in from
  /// its box's sides, in every column.
  ///
  /// Measured on the iOS 27.2 simulator (fold passport, "Tabs of navigation
  /// controllers" and "Split view in a tab").
  tall,

  /// [tall] in a sheet of iPhone Duo, 16 points in from its box's sides.
  ///
  /// Measured on the iOS 27.3 simulator, on the inner display and half open.
  tallPresented;

  /// Whether the bar is iPhone Duo's.
  bool get isTall => this == tall || this == tallPresented;

  /// The height of the row.
  double get height => isTall ? 58 : navigationRowHeight;

  /// The bar's buttons.
  GlassBarMetrics get metrics =>
      isTall ? GlassBarMetrics.tallNavigation : GlassBarMetrics.navigation;
}

/// Gives the bars of [child] the navigation bar of the window around it,
/// whatever the environment below says: a split view's column reads the
/// size class of its own width, and iOS keeps the window's bar in it.
@internal
class const NavigationBarWindow({
  /// The window's navigation bar.
  required final NavigationBarSize size,
  required super.child,

  /// Whether titles stand at the leading end of the row
  /// ([BarRoom.titlesLeadIn]), or null where the box itself tells.
  final bool? titlesLead,

  /// The least top of the navigation row in the box, or null for the top
  /// padding: a sheet's bar stands [sheetRowTop] below the sheet's top, and a
  /// pane's as far down as the bar of the window around it.
  final double? rowTop,

  /// Whether the box is a sheet's, where a tab bar takes the sheet's
  /// insets once the sheet ends above the window's bottom
  /// ([GlassTabBarMetrics.sheetBottomInset]).
  final bool sheet = false,
  super.key,
}) extends InheritedWidget {
  /// Gives [child]'s bars [size].
  this;

  /// Whether the bars of [context] stand in a sheet's box.
  static bool sheetOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NavigationBarWindow>()
          ?.sheet ??
      false;

  /// How far a sheet's navigation row stands below the sheet's top, past the
  /// band its drag handle sits in: 16 of the sheet's unscaled points, so the
  /// content starts 70 points down under a 54 point bar, in a floating, a
  /// compact and a docked sheet alike.
  ///
  /// Measured on the iOS 27.2 simulator (sheets passport, "A sheet with its own
  /// bar, and the compact detent").
  static const double sheetRowTop = 16;

  /// How far iPhone Duo's row stands below the top of a page that does not
  /// start at the window's, such as the lower one of two.
  ///
  /// Measured on the iOS 27.2 simulator (fold passport, "Arrangement as the
  /// window root").
  static const double lowerRowTop = 10;

  @override
  bool updateShouldNotify(NavigationBarWindow oldWidget) =>
      size != oldWidget.size ||
      titlesLead != oldWidget.titlesLead ||
      rowTop != oldWidget.rowTop ||
      sheet != oldWidget.sheet;
}

/// How far a row of bar items stands from its box's left and right sides.
@internal
typedef BarSides = ({double left, double right});

/// iPhone Duo's column of bars in the box of a page: the side it runs along,
/// how wide the window reserved it, how high the box is, the room its
/// groups have, across the column alone, and how high above the box's bottom
/// what a toolbar keeps beside the column stands.
@internal
typedef BarColumn = ({
  GlassBarColumnSide side,
  double width,
  double height,
  GlassColumnRoom room,
  double foot,
});

/// The box iPhone Duo's column of bars runs down: the column, the box's size,
/// what the hardware covers of it, how much of the window lies below it, and
/// how much of the space the column keeps from the window's edges lies outside
/// the box, as beside a sheet.
@internal
typedef BarColumnBox = ({
  GlassBarColumn column,
  Size size,
  List<Rect> occlusions,
  double below,
  EdgeInsets outside,
});

/// What the boxes of iPhone Duo's column share.
@internal
extension BarColumnBoxes on BarColumnBox? {
  /// Whether this is the same box as [other].
  bool isSameAs(BarColumnBox? other) => switch ((this, other)) {
    (final box?, final other?) =>
      box.column == other.column &&
          box.size == other.size &&
          box.below == other.below &&
          box.outside == other.outside &&
          listEquals(box.occlusions, other.occlusions),
    (final box, final other) => box == null && other == null,
  };
}

/// What the window leaves a row of bars: the side padding, a sidebar over
/// the box ([GlassBarInset]), the window buttons
/// ([GlassEnvironment.windowControls]) and what the hardware covers
/// ([GlassEnvironment.occlusions]), as UIKit's bars make room for each.
@internal
abstract final class BarRoom() {
  /// How far a bar's items reach into a side's safe area: UIKit's stand 38
  /// points in from an iPhone's 62 point inset in landscape.
  ///
  /// Measured on the iOS 27.2 simulator (bars passport, "Landscape on the
  /// iPhone").
  static const double safeAreaReach = 24;

  /// The space between the window buttons and the first item past them,
  /// whatever the row's own inset: iOS stands the item's glass 16 past them in
  /// a compact iPad window, whose bar otherwise keeps 20, and in a regular
  /// one's tab sidebar, whose bar otherwise keeps 10.
  ///
  /// Measured on the iOS 27.2 simulator (iPad window passport, "Bars around the
  /// window controls" and "Tab sidebar in a window").
  static const double controlsGap = 16;

  static const double _tolerance = 0.5;

  /// The navigation bar of the window around [context], or the one a
  /// [NavigationBarWindow] gives.
  ///
  /// iPhone Duo's is the taller one ([PhoneWindow.isDuo]); a phone in
  /// landscape keeps the compact bar, as the 16 Pro's does.
  static NavigationBarSize navigationSizeOf(BuildContext context) {
    if (context.dependOnInheritedWidgetOfExactType<NavigationBarWindow>()
        case final window?) {
      return window.size;
    }
    final environment = GlassEnvironment.of(context);
    return switch (environment.formFactor) {
      GlassFormFactor.phone =>
        PhoneWindow.isDuo(context)
            ? NavigationBarSize.tall
            : NavigationBarSize.compact,
      GlassFormFactor.tablet || GlassFormFactor.desktop =>
        environment.isRegularWidth
            ? NavigationBarSize.tablet
            : NavigationBarSize.compact,
    };
  }

  /// Whether an inline title in the box of [context] stands at the leading end
  /// of the row wherever it fits, rather than in the middle: on iPhone Duo in a
  /// window compact across, as its cover. A column of a split view keeps the
  /// titles of the window around it.
  ///
  /// Measured on the iOS 27.2 and 27.3 simulators (fold passport, "Vertical bar
  /// knobs"), a sheet's title included.
  static bool titlesLeadIn(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NavigationBarWindow>()
          ?.titlesLead ??
      navigationSizeOf(context).isTall &&
          !GlassEnvironment.of(context).isRegularWidth;

  /// How much of the sides of the box of [context] a title in the middle of its
  /// row leaves out: what covers them, but of iPhone Duo's column
  /// ([GlassBarInset.leadingIsColumn]) little.
  ///
  /// Measured on the iOS 27.3 simulator in six widths of a split view's column
  /// under the column of bars. NEAR: that it is the same in every one of them,
  /// which nothing else in the bar explains.
  static BarSides titlesBesideOf(BuildContext context) {
    final covered = GlassBarInset.of(context);
    final column = GlassBarInset._columnAt(context);
    const underColumn = 18.0;
    return (
      left: column.left ? underColumn : covered.left,
      right: column.right ? underColumn : covered.right,
    );
  }

  /// The navigation bar of a sheet or popover presented over the box of
  /// [context]: iPhone Duo's taller one, which its sheets keep, else the
  /// compact one, its sides set by the presentation's own box.
  ///
  /// An iPad's sheets and popovers and the Duo's popovers are not measured
  /// (NEAR).
  ///
  /// Measured on the iOS 27.2 simulator (fold passport, "Presentations and the
  /// crease").
  static NavigationBarSize presentedSizeOf(BuildContext context) =>
      navigationSizeOf(context).isTall
      ? NavigationBarSize.tallPresented
      : NavigationBarSize.compact;

  /// The space between the sides of the box of [context] and a navigation
  /// bar's outer items: 10 in a tablet's window regular across, and else
  /// [navigationMarginOf].
  static double navigationInsetOf(BuildContext context) =>
      switch (navigationSizeOf(context)) {
        NavigationBarSize.tablet => 10,
        NavigationBarSize.compact ||
        NavigationBarSize.tall ||
        NavigationBarSize.tallPresented => navigationMarginOf(context),
      };

  /// The space between the sides of the box of [context] and a navigation bar's
  /// large title and stacked search field, and an iPhone's outer items.
  ///
  /// On a phone, 20 in a box from 414 points without a safe area at both
  /// its sides, as the 440 point iPhone Pro Max gives, and 16 otherwise: the
  /// 402 point iPhone 16 Pro, a sheet as narrow, and an iPhone in landscape,
  /// whose side safe areas take over. On iPhone Duo 20, a 320 point column's
  /// title included, and 16 in its sheets, as the rows of a list there (NEAR
  /// for the title). Elsewhere 16: an iPad's large title stands about 20 in
  /// alone and 16 past a tab sidebar beside it, which no reading settles
  /// (NEAR).
  ///
  /// Measured (bars passport, "Metrics"; fold passport, "Split view in a tab").
  static double navigationMarginOf(BuildContext context) {
    final size = navigationSizeOf(context);
    if (size.isTall) return size == NavigationBarSize.tall ? 20 : 16;
    final padding = MediaQuery.paddingOf(context);
    if (GlassEnvironment.of(context).formFactor != GlassFormFactor.phone) {
      return 16;
    }
    // A column of a split view gives a side's safe area up, or takes it, along
    // the way of the column beside it: the margin goes with the part of the
    // safe area that bars may cover.
    return lerpDouble(
      GlassEnvironment.phoneLayoutMargin(MediaQuery.sizeOf(context).width),
      16,
      math.min(1, math.min(padding.left, padding.right) / safeAreaReach),
    )!;
  }

  /// The top of the navigation row in the box of [context]: below the top
  /// padding, a little under the edge of a desktop's window without one
  /// ([GlassWindowControls.rowCenterOf]), or [PhoneWindow.statusRowTop] on a
  /// phone where nothing runs across the top: no padding there with a side
  /// inset (landscape, the Duo's column), or a top padding that only the
  /// status cluster's occlusion takes (the Duo without its column).
  static double rowTopOf(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final least = context
        .dependOnInheritedWidgetOfExactType<NavigationBarWindow>()
        ?.rowTop;
    if (least != null) return math.max(padding.top, least);
    final environment = GlassEnvironment.of(context);
    if (environment.formFactor != GlassFormFactor.phone) {
      return GlassWindowControlsInternal.rowTopOf(context);
    }
    if (padding.top <= 0 && (padding.left > 0 || padding.right > 0)) {
      return PhoneWindow.statusRowTop;
    }
    return PhoneWindow.clusterInRow(context)
        ? PhoneWindow.statusRowTop
        : padding.top;
  }

  /// The navigation row in the box of [context]: its [rowTopOf] top, the
  /// [sidesOf] its items stand at, [navigationInsetOf] in from the box's sides,
  /// and those a title with no item before it stands at: the same, but clear of
  /// a column that covers the row, up to which the items go
  /// ([GlassBarInset.leadingIsColumn]).
  ///
  /// Measured on the iOS 27.2 simulator (fold passport, "RTL").
  static ({double top, BarSides sides, BarSides titles}) navigationRowOf(
    BuildContext context,
  ) {
    final top = rowTopOf(context);
    final inset = navigationInsetOf(context);
    final titles = sidesOf(
      context,
      inset: inset,
      top: top,
      height: navigationSizeOf(context).height,
    );
    return (
      top: top,
      sides: _upToColumn(context, titles, inset),
      titles: titles,
    );
  }

  /// [sidesOf] of a toolbar's items [inset] in from the box's sides: up to a
  /// column that covers the row, as a navigation bar's
  /// ([GlassBarInset.leadingIsColumn]).
  ///
  /// Measured on the iOS 27.3 simulator.
  static BarSides itemSidesOf(
    BuildContext context, {
    required double inset,
  }) => _upToColumn(context, sidesOf(context, inset: inset), inset);

  static BarSides _upToColumn(
    BuildContext context,
    BarSides sides,
    double inset,
  ) {
    final column = GlassBarInset._columnAt(context);
    return (
      left: sides.left - (column.left ? inset : 0),
      right: sides.right - (column.right ? inset : 0),
    );
  }

  /// The box around [context] with the column of the window, or null where the
  /// window has none or reserved it no room.
  static BarColumnBox? columnBoxOf(BuildContext context) {
    final environment = GlassEnvironment.of(context);
    final column = environment.barColumn;
    if (column.side == null || !column.hasRoom) return null;
    return (
      column: column,
      size: MediaQuery.sizeOf(context),
      occlusions: environment.occlusions,
      below: 0,
      outside: EdgeInsets.zero,
    );
  }

  /// The part of [box] that has [frame], or null where it does not reach the
  /// side the column runs along: the column runs down that part alone, as it
  /// does down each of two pages one over the other.
  ///
  /// Measured on the iOS 27.2 simulator (fold passport, "Arrangement as the
  /// window root").
  static BarColumnBox? columnPartOf(BarColumnBox? box, Rect frame) {
    if (box == null) return null;
    final reaches = switch (box.column.side!) {
      GlassBarColumnSide.left => frame.left <= _tolerance,
      GlassBarColumnSide.right => frame.right >= box.size.width - _tolerance,
    };
    if (!reaches) return null;
    return (
      column: box.column,
      size: frame.size,
      occlusions: [
        for (final occlusion in box.occlusions)
          if (occlusion.overlaps(frame)) occlusion.shift(-frame.topLeft),
      ],
      below: box.below + box.size.height - frame.bottom,
      outside: box.outside.copyWith(
        top: frame.top > _tolerance ? 0 : null,
        bottom: frame.bottom < box.size.height - _tolerance ? 0 : null,
      ),
    );
  }

  /// The column in [box], or in the box of [context] with none given, over
  /// [tabs] points of tabs at the window's foot (0 for none); null where the
  /// window has none or reserved it no room.
  ///
  /// Its groups stand [glassColumnInset] from the box's edges, less what of it
  /// lies outside the box, the first of
  /// them under what the hardware covers at the column's top, such as the
  /// status cluster, and the last [GlassBarMetrics.groupGap] above the tabs, or
  /// above what the hardware covers at the column's foot. The row of a toolbar
  /// beside it stands as high as its groups end, or as far above what floats
  /// over the bottom of the box, where [floats] says that something does. There
  /// is room for one button however low the box is, as in a sheet that became a
  /// capsule, whose column is one circle at its top (iOS 27.3 simulator).
  ///
  /// Measured on the iOS 27.2 simulator (fold passport, "The vertical bar
  /// column" and "Rotation"). NEAR: a row over a floating accessory, which no
  /// reading has.
  static BarColumn? columnOf(
    BuildContext context, {
    required double tabs,
    bool floats = false,
    BarColumnBox? box,
  }) {
    final at = box ?? columnBoxOf(context);
    if (at == null) return null;
    final (:column, :size, :occlusions, :below, :outside) = at;
    final under = math.max(0, tabs - below);
    final width = column.reservedWidth;
    final side = column.side!;
    final (left, right) = switch (side) {
      GlassBarColumnSide.left => (0.0, width),
      GlassBarColumnSide.right => (size.width - width, size.width),
    };
    var top = glassColumnInset - outside.top;
    var bottom = size.height - (glassColumnInset - outside.bottom);
    for (final occlusion in occlusions) {
      if (occlusion.right <= left || occlusion.left >= right) continue;
      if (occlusion.center.dy < size.height / 2) {
        top = math.max(top, occlusion.bottom);
      } else {
        bottom = math.min(bottom, occlusion.top);
      }
    }
    return (
      side: side,
      width: width,
      height: size.height,
      room: GlassColumnRoom(
        left: switch (side) {
          GlassBarColumnSide.left => glassColumnInset - outside.left,
          GlassBarColumnSide.right =>
            width - (glassColumnInset - outside.right) - glassColumnWidth,
        },
        top: top,
        bottom: math.max(
          bottom - (under > 0 ? under + GlassBarMetrics.toolbar.groupGap : 0),
          top + glassColumnWidth,
        ),
      ),
      foot: floats && below <= 0
          ? MediaQuery.paddingOf(context).bottom +
                GlassBarMetrics.toolbar.groupGap
          : bottomOf(context, inset: glassColumnInset - outside.bottom),
    );
  }

  /// Whether the line of the window buttons in the box of [context] runs
  /// through a row from [top] down to [top] plus [height].
  static bool controlsCross(
    BuildContext context, {
    required double top,
    required double height,
  }) {
    final line = GlassEnvironment.of(context).windowControls.lineIn(context);
    return line >= top && line <= top + height;
  }

  /// The bottom padding of the box of [context] that clears a bar
  /// [height] tall floating [inset] over its bottom ([bottomOf]), or the
  /// box's own padding where that is more.
  static double clearOf(
    BuildContext context, {
    required double inset,
    required double height,
  }) => math.max(
    MediaQuery.paddingOf(context).bottom,
    bottomOf(context, inset: inset) + height,
  );

  /// How far a bar that floats over the bottom of the box of [context] stands
  /// above the box's bottom: [inset], in the home indicator's band as iOS
  /// stands its floating bars, or clear of the band where the system takes
  /// touches first, as Android's navigation buttons and swipe do.
  ///
  /// A box that ends above the window's bottom, whose bottom view padding is
  /// gone, keeps [inset].
  static double bottomOf(BuildContext context, {required double inset}) {
    return math.max(
      inset,
      math.min(
        MediaQuery.systemGestureInsetsOf(context).bottom,
        MediaQuery.viewPaddingOf(context).bottom,
      ),
    );
  }

  /// How far a row of items [inset] in from its box's sides at rest stands
  /// in the box of [context].
  ///
  /// The row keeps out of a side's safe area but [safeAreaReach] of it, and
  /// starts past what covers the box's sides ([GlassBarInset]). Given the row's
  /// [top] and [height], it also starts [controlsGap] past the window buttons
  /// whose line runs through it, unless [controls] is false. It goes up to the
  /// Duo's column, and to what the hardware covers beside it, with no space
  /// between: its last item ends at 382 on the cover and at 867 inside, and
  /// before the status cluster of a window without the column at 266, 807 and,
  /// inside in portrait, 525.
  ///
  /// Measured on the iOS 27.3 simulator.
  static BarSides sidesOf(
    BuildContext context, {
    required double inset,
    double? top,
    double height = 0,
    bool controls = true,
  }) {
    final padding = MediaQuery.paddingOf(context);
    final environment = GlassEnvironment.of(context);
    final column = environment.barColumn;
    bool runsAlong(GlassBarColumnSide side) =>
        column.side == side && column.hasRoom;
    double safe(double padding, GlassBarColumnSide side) =>
        runsAlong(side) ? column.reservedWidth : padding - safeAreaReach;
    var left = math.max(inset, safe(padding.left, GlassBarColumnSide.left));
    var right = math.max(inset, safe(padding.right, GlassBarColumnSide.right));
    final covered = GlassBarInset.of(context);
    if (covered.left > 0) left = math.max(left, covered.left + inset);
    if (covered.right > 0) right = math.max(right, covered.right + inset);
    if (top == null) return (left: left, right: right);
    final bottom = top + height;
    final buttons = environment.windowControls;
    if (controls && controlsCross(context, top: top, height: height)) {
      if (buttons.left case final reach?) {
        left = math.max(left, reach + controlsGap);
      }
      if (buttons.right case final reach?) {
        right = math.max(right, reach + controlsGap);
      }
    }
    final width = MediaQuery.sizeOf(context).width;
    for (final occlusion in environment.occlusions) {
      if (occlusion.top >= bottom || occlusion.bottom <= top) continue;
      final side = occlusion.center.dx >= width / 2
          ? GlassBarColumnSide.right
          : GlassBarColumnSide.left;
      final reach = switch (side) {
        GlassBarColumnSide.left => occlusion.right,
        GlassBarColumnSide.right => width - occlusion.left,
      };
      // What lies in the column is not beside the row, which ends before it.
      if (runsAlong(side) && reach <= column.reservedWidth) continue;
      switch (side) {
        case GlassBarColumnSide.left:
          left = math.max(left, reach);
        case GlassBarColumnSide.right:
          right = math.max(right, reach);
      }
    }
    return (left: left, right: right);
  }
}
