import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/src/foundation/ambient.dart';
import 'package:apple_liquid_glass/src/foundation/media.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/keyboard_guide.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

part 'package:apple_liquid_glass/src/widgets/presentations/sheet.style.g.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/sheet_detents.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/sheet_parts.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/sheet_placement.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/sheet_render.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/sheet_scroll.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/sheet_view.dart';

/// The look of sheets, and of popovers that adapt to one; a null field
/// leaves it to the theme's style, then the default.
///
/// See also:
///
///  * [showGlassSheet], which wears it.
///  * `GlassPopoverStyle`, the style of popovers.
@immutable
class const GlassSheetStyle({
  /// The opaque fill of a sheet that fills the screen or sits under another;
  /// `GlassColors.systemBackground` at the elevated level by default: white
  /// in light and 0x1C1C1E in dark.
  ///
  /// Measured on the iOS simulator (sheets passport, "Background").
  final Color? backgroundColor,

  /// The drag handle; 0x3C3C43 at 30 percent in light and 0xEBEBF5 at 30
  /// percent in dark, tertiaryLabel's color, by default.
  ///
  /// Measured on the iOS 27.2 simulator (colors passport, "Labels and
  /// separators").
  final Color? dragHandleColor,

  /// The default text of the content, over 17 points in label.
  ///
  /// Measured on the iOS 27.2 simulator: 17 points is iOS's body size
  /// (typography passport, "Text styles and Dynamic Type").
  final TextStyle? textStyle,

  /// The radius of the sheet's corners, or null for UIKit's: 38 at the top and,
  /// below the large detent, the display's less 8 at the bottom (UIKit
  /// `preferredCornerRadius`, SwiftUI `presentationCornerRadius`).
  ///
  /// A floating sheet takes it at all four corners, a docked one at its top
  /// two, its bottom resting square. A sheet clear of the window's edges on a
  /// tablet takes it at all four, 32 by default.
  ///
  /// From UIKit's code, checked on the iOS 27.2 simulator (sheets passport,
  /// "Corner radii").
  final double? cornerRadius,

  /// The card of a form sheet ([GlassSheetSizing.form]) in a tablet's window
  /// regular in width and height, as UIKit's form sheet takes the
  /// `preferredContentSize` of what it presents; null for the measured card,
  /// which follows the screen: 540 x 620 on a screen up to 1024 points long,
  /// 580 x 660 on the 11 and 13 inch iPads and 620 x 700 past 1590.
  ///
  /// The card stays inside the window's safe area, centered, as UIKit's does. A
  /// form sheet with detents below the large one takes its width alone and
  /// stands from the safe area's top to its bottom. A form sheet of a size of
  /// its own follows UIKit's documentation, not a measurement.
  ///
  /// From UIKit's code: its table of sizes, taken 20 points taller as the 11
  /// and 13 inch iPads draw it on the iOS 27.2 simulator.
  final Size? formSize,

  /// Builds the sheet's background in place of [GlassSheetBackground]: the
  /// glass it floats on and the fill it docks into.
  ///
  /// It runs when the sheet's placement or look changes, not as the sheet
  /// moves: the outline and the fill reach it as listenables in its
  /// details. It runs below the sheet, so [GlassSheet.of] inside it
  /// rebuilds it alone when the detent changes, as a background that
  /// differs by detent needs. The sheet's content reads glass or fill by
  /// the details' fill, whatever the builder draws.
  ///
  /// Null leaves it to the theme's builder, then [GlassSheetBackground].
  final GlassSheetBackgroundBuilder? backgroundBuilder,

  /// Builds what the grabber band at the sheet's top draws in place of
  /// [GlassSheetGrabber].
  ///
  /// The sheet keeps the band around what it draws: its place, its 44
  /// point target, its semantics and the steps through the detents a tap,
  /// a key or a screen reader takes. Screen readers read the band, not what
  /// the builder draws. What it returns lays out loosely
  /// below the band's top 6 points, centered, in at most 60 by 38 points;
  /// a little taller on a sheet that hangs from the bottom edge, whose band
  /// grows to stay 44 points tall on screen as the sheet scales down at its
  /// smaller detents. It runs where the band shows:
  /// a sheet with a drag handle or more than one detent, never a form
  /// sheet's card or a sheet that covers the window; and again only when
  /// the detent, the detents, the drag handle or the look change.
  ///
  /// Null leaves it to the theme's builder, then [GlassSheetGrabber].
  final GlassSheetGrabberBuilder? grabberBuilder,

  /// The springs and the release the sheet moves on in place of the
  /// measured ones.
  ///
  /// It merges field by field: an instance's fling velocity keeps the
  /// theme's spring. Null leaves it to the theme's style, then the measured
  /// motion. The sheet reads it once, when it is shown, from the context it
  /// is shown from.
  final GlassSheetMotionStyle? motion,
}) extends GlassStyle<GlassSheetStyle> with _$GlassSheetStyle {
  /// Creates a style.
  this;
}

/// The springs and the release a glass sheet moves on in place of the
/// measured iOS 27 ones; a null field leaves it to the theme's style, then
/// the measured motion.
///
/// UIKit and SwiftUI: none, their sheets move on the system's spring.
/// Flutter: `showModalBottomSheet`'s `sheetAnimationStyle`.
///
/// The rest of the law stays measured: the swell and the stretch under a
/// finger, the rubber band past the detents, the rise over the keyboard and
/// the release of a form sheet's card. A sheet reads it once, when it is
/// shown, from the context it is shown from: a theme that changes while it
/// shows leaves its springs as they were, as Flutter's route transitions
/// read their theme when they are pushed. Under Reduce Motion the sheet
/// moves on the measured law, whatever this says.
///
/// Fidelity. UIKit gives an app no say over a sheet's motion, so a sheet on
/// other springs no longer moves as iOS's.
///
/// See also:
///
///  * [GlassSheetStyle.motion], which holds it.
///  * `GlassMenuMotionStyle`, the same for menus.
@immutable
class const GlassSheetMotionStyle({
  /// The spring the sheet comes in, leaves and moves between its detents
  /// on, and its fill turns between glass and opaque on.
  ///
  /// Null keeps the measured one: critically damped, of response 0.344
  /// seconds.
  final Spring? spring,

  /// The spring a release at [flingVelocity] or faster settles on.
  ///
  /// Null keeps the measured one: the measured spring's response at a
  /// damping ratio of 0.8.
  final Spring? flingSpring,

  /// How far the velocity of a release carries the sheet's top before the
  /// sheet settles on the detent nearest to where it lands, or leaves the
  /// screen where that is nearer.
  ///
  /// Null keeps the measured one: 0.099 seconds of the velocity ahead, as
  /// `Projection.fast` (UIKit's fast deceleration), and nothing below 250
  /// points per second.
  final Projection? release,

  /// The release speed, in points per second, from which a release that
  /// would settle where it started goes one detent on in its direction, or
  /// off the screen from the smallest detent, and settles on [flingSpring].
  ///
  /// Null keeps the measured 1000.
  final double? flingVelocity,
}) with Diagnosticable, _$GlassSheetMotionStyle {
  /// Creates a style.
  this;

  /// The style between [a] and [b] at [t].
  static GlassSheetMotionStyle? lerp(
    GlassSheetMotionStyle? a,
    GlassSheetMotionStyle? b,
    double t,
  ) => _$lerpGlassSheetMotionStyle(a, b, t);
}

/// Package-internal members of [GlassSheetStyle].
@internal
extension GlassSheetStyleInternal on GlassSheetStyle {
  /// [style] over the theme's style over the defaults at [context], with
  /// the background and the drag handle colors set and resolved.
  ///
  /// The other fields keep null as their default: a null text style leaves
  /// the content's own, a null corner radius UIKit's and a null form size
  /// the measured card. A style this returned comes back as it is.
  static GlassSheetStyle resolve(BuildContext context, GlassSheetStyle? style) {
    if (style != null && (_resolved[style] ?? false)) return style;
    Color resolved(Color color) =>
        GlassDynamicColor.plain(GlassDynamicColor.resolve(color, context));
    final look = GlassTheme.resolveStyle(
      context,
      style,
      const GlassSheetStyle(
        backgroundColor: GlassColors.systemBackground,
        dragHandleColor: _Colors.grabber,
      ),
    );
    final result = look.copyWith(
      backgroundColor: resolved(look.backgroundColor!),
      dragHandleColor: resolved(look.dragHandleColor!),
    );
    _resolved[result] = true;
    return result;
  }

  static final _resolved = Expando<bool>('resolved sheet style');
}

/// Shows an iOS 27 sheet over the page and completes with the result it
/// is closed with.
///
/// UIKit: `UISheetPresentationController`. SwiftUI: `sheet` with
/// `presentationDetents`. Flutter: `showModalBottomSheet`,
/// `showCupertinoSheet`.
///
/// [builder] builds the content; `Navigator.pop(context, result)` inside
/// it closes the sheet with a result. `detents` lists the heights it rests
/// at, such as [GlassSheetDetent.medium] and [GlassSheetDetent.large];
/// `showDragHandle` adds the handle, and `isDismissible` false keeps the
/// sheet up until the app closes it. A vertical scroll view in the content
/// with no controller of its own hands its drags to the sheet on Android
/// and iOS, where Flutter gives such a view the primary scroll controller;
/// elsewhere, below a nested navigator, or with a controller of its own, it
/// passes [GlassSheet.scrollControllerOf] as its controller to do so, as
/// the sample does to hand off on every platform. The [context] needs a
/// [Navigator] above it, as any `WidgetsApp` gives; with `level` at its
/// default the sheet covers the whole app, bars and tabs included.
///
/// ```dart
/// Future<void> showFilters(BuildContext context) async {
///   await showGlassSheet<void>(
///     context,
///     detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
///     showDragHandle: true,
///     builder: (context) => ListView(
///       controller: GlassSheet.scrollControllerOf(context),
///       children: const [Text('Filters')],
///     ),
///   );
/// }
/// ```
///
/// A floating sheet is a `GlassSurface`: liquid glass on the liquid
/// renderer, blurred and lit glass on the fake renderer, and a translucent
/// fill with a hairline rim on the flat renderer. It shows no shadow: the
/// sheet clips its glass to its body, as UIKit's clip cuts its shadow away.
/// A docked sheet is an opaque fill on every renderer. The sheet sits on the
/// outermost navigator, so it draws with the renderer of a `GlassScope`
/// above that navigator, such as one in `WidgetsApp.builder`, and flat
/// with none.
///
/// The sheet rests at one of its `detents`, the first or `initialDetent`
/// to begin with. Below [GlassSheetDetent.large] it floats on glass 8
/// points from the screen's sides and bottom with the display's corners;
/// at the large detent it docks, opaque and square at the bottom. It moves
/// between them on UIKit's critically damped spring of response 0.344, or
/// on the springs of the style's [GlassSheetStyle.motion]: a
/// drag carries it and rubber-bands past its largest and smallest
/// detents, a release picks the detent its speed projects to, a drag down
/// past the smallest dismisses it, and a tap at its top cycles to the next
/// detent.
///
/// Detents at or below `largestUndimmedDetent` leave the page undimmed
/// and touchable; the others dim it 20 percent. A keyboard raises every
/// detent by its height. A drag on the content's main scrollable, the one
/// that hands its drags to the sheet, moves the sheet first while the
/// content is at its top, and expands it toward its largest detent when
/// `scrollingExpandsSheet`. A floating sheet swells under a touch and
/// stretches along a drag, as UIKit's sheets do; `scalesOnTouch` false
/// keeps it its size and shape under a finger, as some apps' sheets are,
/// Maps' among them. Back and `Navigator.pop` close it; a drag
/// down, a tap on the dimming, Escape and a screen reader's dismiss close
/// it when `isDismissible`. With `isDismissible` false a drag down and a
/// tap on the dimming leave it up and call `onDismissAttempt`, and Escape
/// and a screen reader's dismiss are not offered; a `PopScope` in it that
/// vetoes calls `onDismissAttempt` too. Android's predictive back drags
/// the sheet down with the gesture and dismisses it on commit.
/// `onDetentChanged` hears the detents the user picks; a
/// [GlassSheetController] passed as `controller` reads and sets the detent
/// from outside the sheet.
/// `onDismissed` runs once the sheet has gone, however it closed, as
/// SwiftUI's `sheet(onDismiss:)` and the completion of UIKit's dismissal
/// do; the returned future completes earlier, when the sheet starts to
/// close. `routeSettings` names the sheet's route, as `showDialog`'s does,
/// so an app can tell it from an alert on the same navigator.
///
/// The sheet rises over the keyboard by [GlassKeyboard.heightOf], frame by
/// frame, so it also follows a finger that drags the keyboard down from a
/// [GlassKeyboardDismissRegion] inside it. Its content sees the part of the
/// keyboard over the sheet, in the sheet's own points, as its bottom view
/// inset ([GlassKeyboard.heightOf]), as UIKit's keyboard layout guide reads
/// in a sheet, and its bottom padding without it, as Flutter gives padding
/// at the view: content that resizes by the view insets (a page scaffold, a
/// `GlassKeyboardBar`) ends above the keyboard, and a bare scroll view does
/// not, as at the view. Where the keyboard comes to rest reads in the same
/// points ([GlassKeyboard.of]).
///
/// The band at the sheet's top, where a tap cycles the detents, is also
/// the sheet's detent control for the keyboard and screen readers: a
/// target of 44 points named [GlassLocalizations.sheetGrabberLabel] around
/// the drag handle (or where it would be), a focus stop whose arrows, Page
/// Up and Page Down, Home and End step between the detents, read as its
/// value with increase and decrease actions. Screen readers hear the sheet
/// as a dialog named by [semanticLabel], and find the dimming as
/// [GlassLocalizations.sheetDismissLabel] when a tap on it dismisses.
///
/// A sheet shown from inside another stacks on it, as UIKit's sheets do:
/// the page keeps the lower sheet's dim, and the upper one dims the lower
/// one's area by 0.6 of it in step with its own progress. Under a docked
/// lower sheet the upper one docks 10 points lower, and the lower one
/// recedes as the upper one comes in, by 16 points a side on a phone up to
/// 402 wide (20 wider), its top kept where it was so a band of it shows
/// above (not under Reduce Motion). A lower sheet below its large detent
/// hides once the upper one has come in, and shows again as it leaves.
/// The sheet is a [GlassStackHost]: a presentation of the app's own stacks
/// a [GlassStackedPresence] on it the same way, and a sheet shown from
/// inside an app's presentation that places a host stacks on that host
/// (`GlassPresentationBoundary.stackHost`). A form sheet's card takes
/// nothing on it: a presentation shown from a card leaves it drawn, with no
/// dim under the presentation (not measured on UIKit).
///
/// On a hinge, or a fold half open, that splits the screen from top to
/// bottom, the sheet stands in the part left of it, up to the band's
/// center, in either reading direction, its content keeping out of the
/// band, as UIKit's page sheet does on the iPhone Duo at 99 degrees. The
/// dimming covers the whole screen. A band across the screen, as in the
/// laptop posture, leaves the sheet across it, as UIKit's.
///
/// Where the window is compact in height, a phone in landscape, the sheet
/// covers the whole window at every detent, docked, with the display's
/// corners and no drag handle, as UIKit's page sheet does there; a drag
/// still dismisses it.
///
/// In a tablet's window regular in width and height with room for it, the
/// sheet stands clear of the window's edges, as UIKit's page sheet does on
/// an iPad: 936 points wide (928 in a window wider than tall and at least
/// 1024 points tall), centered, from the safe area's top (44 points lower
/// in a window wider than tall) to the safe area's bottom, with corners of
/// 32 at every detent, never docking. Its detents measure its own height,
/// the medium one 0.56 of the largest. A window too narrow for it, the 11
/// inch iPads' in portrait, hangs the sheet from its bottom edge across
/// it, as a phone's.
///
/// With [sizing] set to [GlassSheetSizing.form], on a tablet in a window
/// regular in width and height the sheet is UIKit's form sheet instead: a
/// glass card centered in the window with corners of 32, 580 x 660 on the
/// 11 and 13 inch iPads (540 x 620 on a screen up to 1024 points long, 620
/// x 700 past 1590), that slides up from below the window on the sheet's
/// spring as the page dims, and rises to keep its center at half the
/// keyboard's top. It stands at that size whatever the detents and does not
/// follow a finger; a release moving down at 1000 points per second, or 450
/// points down from where the drag started, dismisses it. Its content reads
/// a compact width, as UIKit's does.
///
/// Fidelity. From UIKit's code, checked on an iPhone 16 Pro: the spring between
/// detents and the release (sheets passport, "Motion" and "Release"). Measured:
/// the corners, with the floating glass one outline whose rim runs unbroken
/// round the bottom corners as UIKit's does (sheets passport, "Corners"), and a
/// sheet stacked on another (sheets passport, "Sheet on sheet"). Measured on
/// the iOS 27.2 simulator: the frames of a sheet clear of the window's edges,
/// with the detents medium and large, on the iPad Pro 11, Air 11 and Air 13 in
/// both orientations, and a form sheet's release. From UIKit's code: a form
/// sheet's size at screen sizes other than the 11 and 13 inch iPads', its table
/// taken 20 points taller as those measure. NEAR: on the iPhone Duo half open a
/// floating sheet stands where UIKit's page sheet does, 8 points short of the
/// crease (fold passport, "Presentations and the crease"); docked it fills the
/// part up to the crease, where UIKit's page sheet, never docking on that
/// display, floats. NEAR: a form sheet's release speed and travel lie inside
/// measured bands (984 to 1032 points per second, 429.5 to 477.5 points on a
/// 660 point card), and whether the travel follows a card of another height is
/// not read. NEAR: its glass is the floating page sheet's, the material of
/// UIKit's not read. NEAR, not measured: a sheet's width at text sizes past the
/// default (896 points of content kept); where 936 turns to 928 between
/// landscape windows 834 and 1024 points tall; why its top stands lower in
/// landscape; the frame of a sheet with one detent, which takes the frame
/// measured with two; the 16 point margins of a window with a safe area at both
/// sides; and a window with no safe area, as a desktop's, where the sheet meets
/// the window's bottom edge, stays on glass, slides up from below the window
/// and keeps the phone's law for its swell and stretch under a finger, a
/// keyboard and a sheet stacked on it. Not ported: UIKit's form sheet cuts
/// itself to its detents.
///
/// See also:
///
///  * [glassSheetRoute], the route it pushes.
///  * [GlassSheetController], which reads and moves it from outside.
///  * `showGlassPopover`, content beside its source.
///  * `showGlassFullScreen`, a page over the whole screen.
Future<T?> showGlassSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  List<GlassSheetDetent> detents = const [GlassSheetDetent.large],
  GlassSheetDetent? initialDetent,
  GlassSheetDetent? largestUndimmedDetent,
  bool showDragHandle = false,
  bool isDismissible = true,
  bool scrollingExpandsSheet = true,
  bool scalesOnTouch = true,
  GlassSheetStyle? style,
  String? semanticLabel,
  ValueChanged<GlassSheetDetent>? onDetentChanged,
  GlassSheetController? controller,
  VoidCallback? onDismissAttempt,
  VoidCallback? onDismissed,
  RouteSettings? routeSettings,
  GlassSheetSizing sizing = GlassSheetSizing.page,
  GlassSheetPlacement placement = GlassSheetPlacement.automatic,
  PresentationLevel level = PresentationLevel.window,
}) => showPresentation(
  context,
  glassSheetRoute<T>(
    context,
    builder: builder,
    detents: detents,
    initialDetent: initialDetent,
    largestUndimmedDetent: largestUndimmedDetent,
    showDragHandle: showDragHandle,
    isDismissible: isDismissible,
    scrollingExpandsSheet: scrollingExpandsSheet,
    scalesOnTouch: scalesOnTouch,
    style: style,
    semanticLabel: semanticLabel,
    onDetentChanged: onDetentChanged,
    controller: controller,
    onDismissAttempt: onDismissAttempt,
    onDismissed: onDismissed,
    routeSettings: routeSettings,
    sizing: sizing,
    placement: placement,
  ),
  level: level,
);

/// The route [showGlassSheet] pushes, for a navigator that restores it:
/// build it in the static builder `Navigator.restorablePush` takes, as
/// Flutter's `CupertinoSheetRoute` is pushed, and the sheet comes back
/// after the app is restarted, at the detent it rested at under
/// [restorationId]; a form sheet ([GlassSheetSizing.form]) has no detent of
/// its own to restore.
///
/// ```dart
/// @pragma('vm:entry-point')
/// static Route<void> _filters(BuildContext context, Object? arguments) =>
///     glassSheetRoute<void>(
///       context,
///       restorationId: 'filters',
///       detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
///       builder: (context) => const Filters(),
///     );
///
/// Navigator.restorablePush(context, _filters);
/// ```
///
/// Its parameters are [showGlassSheet]'s; a [controller] and callbacks given in
/// the static builder come back with it, and the sheet is presented from the
/// navigator it is pushed on. [restorationId] restores the detent only where
/// the route itself is restored; a sheet pushed without restoration keeps
/// nothing.
///
/// See also:
///
///  * [showGlassSheet], which pushes it.
///  * `glassPopoverRoute`, the route of a popover.
PresentationRoute<T> glassSheetRoute<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  List<GlassSheetDetent> detents = const [GlassSheetDetent.large],
  GlassSheetDetent? initialDetent,
  GlassSheetDetent? largestUndimmedDetent,
  bool showDragHandle = false,
  bool isDismissible = true,
  bool scrollingExpandsSheet = true,
  bool scalesOnTouch = true,
  GlassSheetStyle? style,
  String? semanticLabel,
  ValueChanged<GlassSheetDetent>? onDetentChanged,
  GlassSheetController? controller,
  VoidCallback? onDismissAttempt,
  VoidCallback? onDismissed,
  RouteSettings? routeSettings,
  GlassSheetSizing sizing = GlassSheetSizing.page,
  GlassSheetPlacement placement = GlassSheetPlacement.automatic,
  String? restorationId,
}) {
  assert(detents.isNotEmpty, 'a sheet rests at a detent');
  final spec = _SheetSpec(
    builder: builder,
    detents: detents,
    initialDetent: initialDetent,
    largestUndimmedDetent: largestUndimmedDetent,
    showDragHandle: showDragHandle,
    isDismissible: isDismissible,
    scrollingExpandsSheet: scrollingExpandsSheet,
    style: style,
    onDetentChanged: onDetentChanged,
    controller: controller,
    restorationId: restorationId,
    sizing: sizing,
    placement: placement,
  );

  // A sheet shown from inside another stacks on it: the page keeps the
  // first one's dim, and the second dims the first's area instead.
  // A form sheet's card takes no part in it, as host or as guest: it stays
  // drawn under a sheet shown from it, and a page sheet stays drawn under
  // a card shown from it, the card dimming it as a first sheet; no
  // measurement says either recedes or hides as a page sheet below one does.
  final below = GlassPresentationBoundary.stackHostOf(context);
  final card =
      below != null &&
      _placementAt(
        context,
        sizing: sizing,
        placement: placement,
        detented: detents.any((detent) => !detent.isLarge),
      ).form;
  final host = (below is _SheetStack && below._card) || card ? null : below;
  final stack = _SheetStack();
  final dismiss = isDismissible
      ? DismissPolicy.all
      : const DismissPolicy({DismissTrigger.back});
  final barrierLabel = isDismissible
      ? GlassLocalizations.of(context).sheetDismissLabel
      : null;
  final given = GlassTheme.givenStyle(context, style)?.motion;
  return PresentationRoute(
    settings: routeSettings,
    presentation: Presentation<T, SheetMotion>(
      motion: (environment) {
        final own = environment.traits.reduceMotion ? null : given;
        return SheetMotion.presented(
          dismissible: isDismissible,
          scalesOnTouch: scalesOnTouch,
          spring: own?.spring,
          flingSpring: own?.flingSpring,
          release: own?.release,
          flingVelocity: own?.flingVelocity,
          clock: environment.clock,
        );
      },
      builder: (context, motion) => _SheetPart(
        child: GlassPresentationBoundary(
          level: GlassInterfaceLevel.elevated,
          stackHost: stack,
          child: _SheetView(
            motion: motion,
            spec: spec,
            stack: stack,
            stackedOn: host,
          ),
        ),
      ),
      // Back and Navigator.pop close it either way.
      dismiss: dismiss,
      dim: host != null
          ? null
          : (motion) =>
                motion.isLaidOut ? motion.dimOpacity * motion.dimming : 0,
      modal: (motion) => !motion.isLaidOut || motion.dimming > 0,
      onVeto: onDismissAttempt == null ? null : (_) => onDismissAttempt(),
      onDismissed: onDismissed == null ? null : (_) => onDismissed(),
      semanticsLabel: semanticLabel,
      semanticsRole: SemanticsRole.dialog,
      barrierLabel: barrierLabel,
    ),
  );
}

/// What [showGlassSheet] was asked for.
@immutable
class const _SheetSpec({
  required final WidgetBuilder builder,
  required final List<GlassSheetDetent> detents,
  required final GlassSheetDetent? initialDetent,
  required final GlassSheetDetent? largestUndimmedDetent,
  required final bool showDragHandle,
  required final bool isDismissible,
  required final bool scrollingExpandsSheet,
  required final GlassSheetStyle? style,
  required final ValueChanged<GlassSheetDetent>? onDetentChanged,
  required final GlassSheetController? controller,
  required final String? restorationId,
  required final GlassSheetSizing sizing,
  required final GlassSheetPlacement placement,
}) {}

/// What a sheet's content can do with its sheet.
///
/// See also:
///
///  * [showGlassSheet], which shows one.
///  * [GlassSheetController], the same from the code that showed it.
abstract interface class GlassSheet() {
  /// The detent the sheet rests at or heads to.
  GlassSheetDetent get detent;

  /// The sheet's detents.
  List<GlassSheetDetent> get detents;

  /// The largest detent that leaves the page undimmed and touchable, null
  /// where every detent dims.
  GlassSheetDetent? get largestUndimmedDetent;

  /// Moves the sheet to [detent] on the sheet's spring.
  void animateTo(GlassSheetDetent detent);

  /// Resolves the custom detents again, as UIKit's `invalidateDetents`: for a
  /// [GlassSheetDetent.custom] whose resolver reads something that changed.
  ///
  /// The sheet moves to the new height of its detent on its spring.
  void invalidateDetents();

  /// Replaces the sheet's [detents] while it is up, as UIKit's sheet takes
  /// new detents inside `animateChanges`.
  ///
  /// The sheet keeps the detent it rests at or heads to where [detents]
  /// holds an equal one, else moves to [selected], else to the detent of
  /// [detents] nearest its height, on its own spring; a move from here is
  /// not the user's pick, so `onDetentChanged` does not hear it.
  /// [largestUndimmedDetent] replaces the sheet's on every call, null
  /// dimming at every detent: pass [GlassSheet.largestUndimmedDetent] to
  /// keep it.
  ///
  /// A restored sheet comes back with the detents its route was built
  /// with, at the detent it rested at when that is one of them.
  ///
  /// NEAR: the spring of the move is the sheet's own; the curve of UIKit's
  /// `animateChanges` is not read.
  void setDetents(
    List<GlassSheetDetent> detents, {
    GlassSheetDetent? selected,
    GlassSheetDetent? largestUndimmedDetent,
  });

  /// The sheet around [context]; [context] rebuilds when its detent
  /// changes.
  static GlassSheet of(BuildContext context) {
    final sheet = maybeOf(context);
    if (sheet == null) {
      throw FlutterError('GlassSheet.of called outside a glass sheet.');
    }
    return sheet;
  }

  /// The sheet around [context], or null outside one.
  static GlassSheet? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DetentScope>()?.state;

  /// A scroll controller for the sheet's main scrollable that hands its
  /// drags to the sheet as UIKit does; [context] does not rebuild when the
  /// detent changes.
  ///
  /// On Android and iOS a vertical scroll view in the sheet with no
  /// controller of its own takes it by itself, as Flutter's primary scroll
  /// controller; pass it on other platforms, below a navigator nested in the
  /// sheet, or to a scroll view that would otherwise make its own. In a
  /// form sheet's card it hands no drag to the card and keeps the scroll
  /// view's physics, so content that fits leaves a swipe to the card;
  /// Flutter makes a vertical scroll view with no controller of its own
  /// always scrollable, and such a view in a card takes that swipe.
  static ScrollController scrollControllerOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<_SheetScope>();
    if (scope == null) {
      throw FlutterError(
        'GlassSheet.scrollControllerOf called outside a glass sheet.',
      );
    }
    return scope.state._scroll;
  }

  /// How far the sheet around [context] has become a capsule, or null
  /// outside a sheet. It makes no dependency: listen to it.
  static GlassSheetCapsule? capsuleOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_SheetScope>()?.state._capsule;
}

/// How far a sheet has become a capsule, as a page in it reads it.
///
/// A detent of 100 points or less is a capsule: as the sheet heads to it,
/// a page's floating toolbar takes the sheet, as Maps' search field is its
/// collapsed card. By the [share] the page's navigation bar slides up and
/// its content down out of the capsule, by [height] times the share, and
/// its toolbar moves to stand centred in the capsule. They move rather
/// than fade: glass under a fractional opacity reads an empty pass.
/// `GlassPageScaffold` does this by itself; a page of the app's own reads
/// [GlassSheet.capsuleOf] to do the same.
///
/// It notifies its listeners in the frame's motion step, only when [share]
/// or [height] changes: a sheet with no capsule detent never notifies.
abstract interface class GlassSheetCapsule() implements Listenable {
  /// How far the sheet has become its capsule, from 0 (a sheet) to 1.
  double get share;

  /// The height of the capsule the sheet heads to, or 0 before the sheet
  /// is laid out.
  double get height;
}

/// Reads and moves a sheet from the code that showed it, as [GlassSheet.of]
/// does from inside the sheet.
///
/// UIKit: `UISheetPresentationController.selectedDetentIdentifier`.
/// SwiftUI: `presentationDetents(_:selection:)`. Flutter:
/// `DraggableScrollableController`.
///
/// Pass it to [showGlassSheet] as `controller`. It is attached while that
/// sheet is up and tells its listeners each time the sheet's detent
/// changes, whether a drag, a tap or [animateTo] changed it. As Flutter's
/// `MenuController`, it follows the newest sheet shown with it, its
/// listeners moving along, and a sheet lets it go only while it still
/// holds it, so a sheet shown with the controller of one still closing
/// takes it.
///
/// See also:
///
///  * [GlassSheet.of], the same from inside the sheet.
///  * [showGlassSheet], which takes it.
class GlassSheetController() extends ChangeNotifier {
  /// Creates a controller no sheet has taken yet.
  this;

  _SheetViewState? _sheet;

  /// Whether a sheet shown with this controller is up.
  bool get isAttached => _sheet != null;

  _SheetViewState _attached(String member) {
    final sheet = _sheet;
    if (sheet == null) {
      throw FlutterError('GlassSheetController.$member read with no sheet.');
    }
    return sheet;
  }

  /// The detent the sheet rests at or heads to.
  GlassSheetDetent get detent => _attached('detent').detent;

  /// The sheet's detents.
  List<GlassSheetDetent> get detents => _attached('detents').detents;

  /// The largest detent that leaves the page undimmed, null where every
  /// detent dims.
  GlassSheetDetent? get largestUndimmedDetent =>
      _attached('largestUndimmedDetent').largestUndimmedDetent;

  /// Moves the sheet to [detent] on the sheet's spring; does nothing with
  /// no sheet attached.
  void animateTo(GlassSheetDetent detent) => _sheet?.animateTo(detent);

  /// See [GlassSheet.invalidateDetents]; does nothing with no sheet
  /// attached.
  void invalidateDetents() => _sheet?.invalidateDetents();

  /// See [GlassSheet.setDetents]; does nothing with no sheet attached.
  void setDetents(
    List<GlassSheetDetent> detents, {
    GlassSheetDetent? selected,
    GlassSheetDetent? largestUndimmedDetent,
  }) => _sheet?.setDetents(
    detents,
    selected: selected,
    largestUndimmedDetent: largestUndimmedDetent,
  );

  void _attach(_SheetViewState sheet) {
    final held = _sheet;
    if (identical(held, sheet)) return;
    held?._detent.removeListener(notifyListeners);
    _sheet = sheet;
    sheet._detent.addListener(notifyListeners);
  }

  void _detach(_SheetViewState sheet) {
    if (!identical(_sheet, sheet)) return;
    sheet._detent.removeListener(notifyListeners);
    _sheet = null;
  }
}

// A sheet pushed restorably keeps its detent under its spec's
// restorationId; the motion reads the detent at its first layout.
mixin _RestoresDetent<W extends StatefulWidget>
    on State<W>, RestorationMixin<W> {
  _SheetSpec get _spec;
  _DetentIndex get _detent;
  List<GlassSheetDetent> get detents;
  GlassSheetDetent get detent;

  final RestorableIntN _restoredDetent = RestorableIntN(null);
  bool _keeps = false;

  @override
  String? get restorationId => _spec.restorationId;

  @override
  void initState() {
    super.initState();
    _detent.addListener(_keepDetent);
  }

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_restoredDetent, 'detent');
    _keeps = true;
    final restored = _restoredDetent.value;
    if (initialRestore &&
        restored != null &&
        restored >= 0 &&
        restored < _spec.detents.length) {
      _detent.value = math.max(0, detents.indexOf(_spec.detents[restored]));
    }
    _keepDetent();
  }

  // The index in the route's own detents, which a restored route is built
  // with again: a detent only the app set later restores the initial one.
  void _keepDetent() {
    if (!_keeps) return;
    final kept = _spec.detents.indexOf(detent);
    _restoredDetent.value = kept < 0 ? null : kept;
  }

  @override
  void dispose() {
    _restoredDetent.dispose();
    super.dispose();
  }
}

// What is shown from inside a sheet stands on: a sheet's own stack. A form
// sheet's card takes nothing on it, as no measurement says it recedes or
// hides.
final class _SheetStack() extends ChangeNotifier implements GlassStackHost {
  // The sheet's view while it is built.
  _SheetViewState? _view;

  // The presentation stacked on the sheet.
  GlassStackedPresence? _top;

  bool get _card => _view?._placement.form ?? false;

  @override
  double get dock => _view?.widget.motion.dock ?? 0;

  void _moved() => notifyListeners();

  @override
  void stack(GlassStackedPresence presence) {
    if (_card || identical(presence, _top)) return;
    _top?.removeListener(_moved);
    _top = presence..addListener(_moved);
    notifyListeners();
  }

  @override
  void unstack(GlassStackedPresence presence) {
    if (!identical(presence, _top)) return;
    presence.removeListener(_moved);
    _top = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _top?.removeListener(_moved);
    _top = null;
    super.dispose();
  }
}

class const _SheetScope({
  required final _SheetViewState state,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_SheetScope oldWidget) => false;
}

/// Rebuilds what read the sheet with [GlassSheet.of] when its detent
/// changes, and nothing else.
class const _DetentScope({
  required final GlassSheet state,
  required _DetentIndex detent,
  required super.child,
}) extends InheritedNotifier<_DetentIndex> {
  this : super(notifier: detent);
}

/// The position of a sheet's detent in its detents.
class _DetentIndex() extends ChangeNotifier implements ValueListenable<int> {
  int _value = 0;

  @override
  int get value => _value;

  set value(int value) {
    if (value == _value) return;
    _value = value;
    notifyListeners();
  }

  /// Points at [index] of new detents, telling the listeners only where the
  /// detent [changed].
  void point(int index, {required bool changed}) {
    _value = index;
    if (changed) notifyListeners();
  }
}

/// The sheet's geometry in one frame.
@immutable
class const _Frame({
  required final double height,
  required final Matrix4 transform,
  required final RSuperellipse body,
  // Whether a sheet stacked over this one hides it.
  final bool hidden = false,
  // The opacity of the black a sheet stacked over this one dims it with.
  final double cover = 0,
}) {}

/// The colors of a sheet, light and dark (simulator).
abstract final class _Colors() {
  static const grabber = GlassDynamicColor.withBrightness(
    color: Color(0x4D3C3C43),
    darkColor: Color(0x4DEBEBF5),
  );
}
