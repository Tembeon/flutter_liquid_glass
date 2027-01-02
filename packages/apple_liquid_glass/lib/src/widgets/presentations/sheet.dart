import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/ambient.dart';
import 'package:apple_liquid_glass/src/foundation/heard_in_frame.dart';
import 'package:apple_liquid_glass/src/foundation/media.dart';
import 'package:apple_liquid_glass/src/foundation/misuse.dart';
import 'package:apple_liquid_glass/src/foundation/theme.dart';
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_column.dart'
    show glassColumnWidth;
import 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart'
    show SheetMotionLiquid, ZoomGlass;
import 'package:apple_liquid_glass/src/raw/sheet.dart';
import 'package:apple_liquid_glass/src/surfaces/ground.dart';
import 'package:apple_liquid_glass/src/surfaces/highlight.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart'
    show GlassSharedBars;
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_background.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_route.dart'
    show
        GlassPageRoute,
        GlassZoomSource,
        ZoomSourceLook,
        zoomGlassOf,
        zoomLookOf,
        zoomSourceOf,
        zoomsFromGlass;
import 'package:apple_liquid_glass/src/widgets/presentations/dimming.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/foundation.dart'
    show GlassFrame, GlassSheetDetent;
export 'package:apple_liquid_glass/motion/animation.dart' show Projection;
export 'package:apple_liquid_glass/motion_laws.dart'
    show
        EdgeAttachedSheetStance,
        FloatingSheetStance,
        FormSheetStance,
        FullScreenSheetStance,
        InsetSheetStance,
        SheetStance;
export 'package:apple_liquid_glass/raw.dart'
    show
        GlassSheet,
        GlassSheetCapsule,
        GlassSheetController,
        GlassSheetPlacement,
        GlassSheetSizing,
        RawGlassSheetBackgroundDetails,
        RawGlassSheetDragHandleDetails;

part 'package:apple_liquid_glass/src/widgets/presentations/sheet.style.g.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/sheet_parts.dart';

/// The look of sheets, and of popovers that adapt to one; a null field
/// leaves it to the theme's style, then the default.
///
/// See also:
///
///  * [showGlassSheet], which wears it.
///  * `GlassPopoverStyle`, the style of popovers.
@immutable
final class const GlassSheetStyle({
  /// The opaque fill of a sheet that fills the screen or sits under another,
  /// and of a `GlassPageScaffold` in it that sets no color of its own;
  /// [GlassColorScheme.background] of the theme, else
  /// `GlassColors.systemBackground`, at the elevated level by default: white
  /// in light and 0x1C1C1E in dark.
  ///
  /// Measured on the iOS simulator (sheets passport, "Background").
  final Color? backgroundColor,

  /// What the sheet dims the page with at its full strength, alpha
  /// included; the theme's [GlassColorScheme.dimming] by default, else black at
  /// [GlassColors.dimmingOpacityOf], 0.2 in light mode and 0.48 in dark.
  ///
  /// A sheet dims the sheet it stacks on with it too, at the share iOS does. A
  /// transparent color dims nothing, and the page still takes no touches: a
  /// detent that leaves it live is `largestUndimmedDetent`'s.
  final Color? dimmingColor,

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
  /// Measured on the iOS 27.2 simulator (sheets passport, "Corner radii").
  final double? cornerRadius,

  /// The card of a form sheet ([GlassSheetSizing.form]) in a tablet's window
  /// regular in width and height, as UIKit's form sheet takes the
  /// `preferredContentSize` of what it presents; null for the measured card,
  /// which follows the screen: 540 x 620 on a screen up to 1024 points long,
  /// 580 x 660 on the 11 and 13 inch iPads and 620 x 700 past 1590.
  ///
  /// The card stays inside the window's safe area, centered, as UIKit's does. A
  /// form sheet that fits its content ([GlassSheetDetent.fitted]) takes its
  /// width alone, and so does one with detents below the large one, which
  /// stands from the safe area's top to its bottom. A form sheet of a size of
  /// its own follows UIKit's documentation, not a measurement.
  ///
  /// Measured: UIKit's form sheet sizes, taken 20 points taller as the 11 and
  /// 13 inch iPads draw them on the iOS 27.2 simulator.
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

  /// Builds what the drag handle band at the sheet's top draws in place of
  /// [GlassSheetDragHandle].
  ///
  /// The sheet keeps the band around what it draws: its place, its 44
  /// point target, its semantics and the steps through the detents a tap,
  /// a key or a screen reader takes. Screen readers read the band, not what
  /// the builder draws. That the keyboard is on the band is the builder's to
  /// show, from [GlassSheetDragHandleDetails.statesListenable].
  ///
  /// What it returns lays out loosely below the band's top 6 points,
  /// centered, in at most 60 by 38 points; a little taller on a sheet that
  /// hangs from the bottom edge, whose band grows to stay 44 points tall on
  /// screen as the sheet scales down at its smaller detents. It runs where the
  /// band shows: a sheet with a drag handle or more than one detent, never a
  /// form sheet's card or a sheet that covers the window; and again only when
  /// the detent, the detents, the drag handle or the look change.
  ///
  /// Null leaves it to the theme's builder, then [GlassSheetDragHandle].
  final GlassSheetDragHandleBuilder? dragHandleBuilder,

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
/// moves on the measured springs, whatever this says, and a release still
/// settles by [release] and [flingVelocity].
///
/// Fidelity. UIKit gives an app no say over a sheet's motion, so a sheet on
/// other springs no longer moves as iOS's.
///
/// See also:
///
///  * [GlassSheetStyle.motion], which holds it.
///  * `GlassMenuMotionStyle`, the same for menus.
@immutable
final class const GlassSheetMotionStyle({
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
      GlassSheetStyle(
        backgroundColor: GlassTheme.colorsOf(context).background,
        dragHandleColor: _Colors.dragHandle,
      ),
    );
    final result = look.copyWith(
      backgroundColor: resolved(
        glassPageColorOf(context, look.backgroundColor!),
      ),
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
/// sheet up until the app closes it. A drag of any vertical scroll view in
/// the content moves the sheet too: up it expands the sheet before the
/// content scrolls, and down from the content's top it takes the sheet along.
/// A scroll view with a `GlassSliverRefreshControl` keeps its drags, as on
/// iOS, and so does one in a `ScrollHandoffRegion` with `ScrollHandoff.none`,
/// as another refresh indicator needs. The [context] needs a [Navigator] above
/// it, as any `WidgetsApp` gives; with `level` at its default the sheet covers
/// the whole app, bars and tabs included.
///
/// ```dart
/// Future<void> showFilters(BuildContext context) async {
///   await showGlassSheet<void>(
///     context: context,
///     detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
///     showDragHandle: true,
///     builder: (context) => ListView(children: const [Text('Filters')]),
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
/// [style] sets the sheet's look over the theme's: the fill, the drag
/// handle, the text, the corners, a form sheet's size and the springs, or
/// builders that draw the background and the handle ([GlassSheetStyle]).
///
/// Detents at or below `largestUndimmedDetent` leave the page undimmed
/// and touchable; the others dim it 20 percent. A keyboard raises every
/// detent by its height. A drag on the content's main scrollable, the one
/// that hands its drags to the sheet, moves the sheet first while the
/// content is at its top, and expands it toward its largest detent when
/// `scrollingExpandsSheet`. Where the page is live, a drag on it picks the
/// sheet up as the finger crosses its top edge, unless `pageDragsMoveSheet`
/// is false, as over a map that goes on following the finger. A floating
/// sheet swells under a touch and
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
/// target of 44 points named [GlassLocalizations.sheetDragHandleLabel] around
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
/// draws in to the height of a shorter one as that comes in, hides once the
/// upper one is in, and shows again as it leaves, growing back to its own.
/// The sheet is a [GlassStackHost]: a presentation of the app's own stacks
/// a [GlassStackedPresence] on it the same way, and a sheet shown from
/// inside an app's presentation that places a host stacks on that host
/// (`GlassPresentationBoundary.stackHost`). A form sheet's card takes
/// nothing on it: a presentation shown from a card leaves it drawn, with no
/// dim under the presentation (not measured on UIKit).
///
/// Only a sheet that stands in the lower one's place stacks on it. In a
/// tablet's window a column ([GlassSheetSizing.form] with detents) over a page
/// sheet, or at another [GlassSheetPlacement], leaves the lower sheet as it is
/// and dims the whole page, as the first one does.
/// NEAR: UIKit's rule as we know it; the two sheets have not been measured on
/// an iPad.
/// So does, in any window, a sheet pushed on a navigator inside the lower one
/// ([PresentationLevel.page]): it stands in that sheet's content and dims it.
///
/// On iPhone Duo the sheet stands in from the window's sides at every detent,
/// docked too, as UIKit's does there: 8 points on the cover display, in the
/// middle and 653 points wide on the inner one, 8 points under the window's
/// top or at the safe area's. A corner of it that stands in one of the
/// display's is concentric with that one. In portrait on the inner display one
/// at the medium detent stands whole below the crease, folded or flat. In
/// landscape on the cover display the medium detent is inactive, and the sheet
/// is as wide as the window leaves it. [sizing]
/// changes nothing but the width class its content reads, compact in a form
/// sheet, and the dimming covers the whole window. A phone is a Duo by what its
/// system reports of the window, which a [GlassPlatformScope] reads.
///
/// On the cover display it stands over the column of the page's bars and has
/// one of its own in the same place, as UIKit's has: the bars and the tabs of a
/// `GlassPageScaffold` and a `GlassTabScaffold` in it stand there, and its
/// content ends before it. Under a sheet so low that it is a capsule the column
/// is one button. On the inner display the sheet stands beside the page's
/// column and has its bars in rows.
///
/// On a hinge, or a fold half open, that splits the screen from top to
/// bottom, the sheet stands in the part left of it, up to the band's
/// center, in either reading direction, its content keeping out of the band.
/// On the iPhone Duo it ends 8 points before the center, as UIKit's page sheet
/// does at 99 degrees, and its content has all of its width. The dimming covers
/// the whole screen. A band across the screen, as in the laptop posture, leaves
/// a sheet at its large detent across it, as UIKit's.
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
/// keyboard's top. It stands at that size and does not follow a finger; a
/// release moving down at 1000 points per second, or 450 points down from
/// where the drag started, dismisses it. Its content reads
/// a compact width, as UIKit's does. With [GlassSheetDetent.fitted] alone the
/// card is as tall as its content. With other detents, or at a [placement] of
/// your choice, it is a column of the card's width instead, which rests at its
/// detents on the window's bottom safe area: in the middle, or 25 points in
/// from the window's leading or trailing side. [placement] does nothing for any
/// other sheet.
///
/// With a [source], shown by a [GlassZoomSource], the sheet zooms out of
/// it as UIKit's sheet with the zoom transition does
/// (`preferredTransition = .zoom`): its container grows from the source's
/// frame to the sheet's at its detent, its content drawn at its size scaled
/// to fit the container from its top leading corner, its corners turning
/// from the source's to the sheet's, and the source's look, stretched over
/// the container, crossfades into it; dismissed, it zooms back into the
/// source and goes along with it, as a zoomed page does, the source hidden
/// meanwhile, and one opened again on its way back takes its place at once.
/// Dragged below its smallest detent it shrinks under the finger instead of
/// sliding, as the zoomed page of a [GlassPageRoute] does, and let go far or
/// fast enough it zooms into the source from there. Under Reduce Motion it
/// stands in its place at once and fades out there, the source in sight, and
/// zooms only under a finger.
///
/// Where the source is a glass control, as a `GlassButton`, and the sheet
/// stands on its default glass, the sheet grows out of the control's glass
/// as UIKit's liquid morph grows it: its glass swells from a droplet at the
/// control's center while the control's glass drifts into it and flattens,
/// the two fused into one body, the control's label riding its glass as
/// the sheet's content fades in; dismissed, the sheet shrinks into the
/// droplet as the control's glass flows back and regains its shape. The
/// opaque fill of a docked sheet comes and goes with its content. A control
/// smaller than its source, as a button on a card, leaves the source a card.
///
/// Fidelity. Measured on an iPhone 16 Pro: the spring between detents and the
/// release (sheets passport, "Motion" and "Release"). Measured: the corners,
/// with the floating glass one outline whose rim runs unbroken round the bottom
/// corners as UIKit's does (sheets passport, "Corners"), and a sheet stacked on
/// another (sheets passport, "Sheet on sheet"). Measured on the iOS 27.2
/// simulator: the frames of a sheet clear of the window's edges, with the
/// detents medium and large, on the iPad Pro 11, Air 11 and Air 13 in both
/// orientations, and a form sheet's release. A form sheet's size at screen
/// sizes other than the 11 and 13 inch iPads' follows UIKit's sizes, taken 20
/// points taller as those measure. Measured on the iOS 27.2 simulator: a
/// sheet's frame on iPhone Duo's displays, half open as well (fold passport,
/// "Presentations and the crease"), and its way between detents there (sheets
/// passport, "Wide windows and the Duo"). Measured there on the iOS 27.3
/// simulator: its corners, its capsule, a sheet stacked on another, the medium
/// detent in portrait and in the laptop posture, and a drag on both displays.
/// NEAR: a form sheet's release speed and travel lie inside measured bands (984
/// to 1032 points per second, 429.5 to 477.5 points on a 660 point card), and
/// whether the travel follows a card of another height is not measured. NEAR:
/// its glass is the floating page sheet's; UIKit's material is not measured.
/// NEAR, not measured: a sheet's
/// width at text sizes past the default (896 points of content kept); where 936
/// turns to 928 between landscape windows 834 and 1024 points tall; why its top
/// stands lower in landscape; the frame of a sheet with one detent, which takes
/// the frame measured with two; the 16 point margins of a window with a safe
/// area at both sides; and a window with no safe area, as a desktop's, where
/// the sheet meets the window's bottom edge, stays on glass, slides up from
/// below the window and keeps the phone's law for its swell and stretch under a
/// finger, a keyboard and a sheet stacked on it. Measured on the simulator, not
/// on a device: the zoom's springs, its crossfade and the law of its drag, the
/// zoomed page's.
/// Sampled on a device, the liquid zoom's springs and delays (sheets passport,
/// "Spec - liquid zoom from a glass source"); NEAR: its fusion is the menu's
/// envelope, the control's glass rests at least 24 points inside the sheet
/// where a third of the way to its center falls outside it, and a sheet docked
/// at its large detent closes on the medium detent's springs, where UIKit
/// shrinks its height faster, into an 11.9 point circle. NEAR, not measured:
/// the fill of a docked sheet comes and goes over the fused glass with the
/// sheet's content; a container taller for its width than the sheet, as a short
/// detent's out of a tall source, is covered by the sheet scaled to its height
/// and cut at the sheet's trailing side. Not ported: UIKit's form sheet cuts
/// itself to its detents.
///
/// See also:
///
///  * [glassSheetRoute], the route it pushes.
///  * [GlassSheetController], which reads and moves it from outside.
///  * `showGlassPopover`, content beside its source.
///  * `showGlassFullScreen`, a page over the whole screen.
Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  List<GlassSheetDetent> detents = const [GlassSheetDetent.large],
  GlassSheetDetent? initialDetent,
  GlassSheetDetent? largestUndimmedDetent,
  bool showDragHandle = false,
  bool isDismissible = true,
  bool scrollingExpandsSheet = true,
  bool pageDragsMoveSheet = true,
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
  MotionSource? source,
}) {
  assert(debugCheckCanShow(context, 'showGlassSheet'), 'a place to show it');
  debugTellSource(source, 'showGlassSheet');
  return showPresentation(
    context,
    glassSheetRoute<T>(
      context: context,
      source: source,
      builder: builder,
      detents: detents,
      initialDetent: initialDetent,
      largestUndimmedDetent: largestUndimmedDetent,
      showDragHandle: showDragHandle,
      isDismissible: isDismissible,
      scrollingExpandsSheet: scrollingExpandsSheet,
      pageDragsMoveSheet: pageDragsMoveSheet,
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
}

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
///       context: context,
///       restorationId: 'filters',
///       detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
///       builder: (context) => const Filters(),
///     );
///
/// void filter() => Navigator.restorablePush(context, _filters);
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
PresentationRoute<T> glassSheetRoute<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  List<GlassSheetDetent> detents = const [GlassSheetDetent.large],
  GlassSheetDetent? initialDetent,
  GlassSheetDetent? largestUndimmedDetent,
  bool showDragHandle = false,
  bool isDismissible = true,
  bool scrollingExpandsSheet = true,
  bool pageDragsMoveSheet = true,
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
  MotionSource? source,
}) {
  assert(
    detents.isNotEmpty,
    'detents must name a height the sheet rests at, such as '
    'GlassSheetDetent.medium.',
  );
  assert(
    initialDetent == null || detents.contains(initialDetent),
    'initialDetent, $initialDetent, must be one of detents, $detents. Two '
    'custom detents are the same one with the same resolver, kept in a field, '
    'or with the same identifier.',
  );
  return _sheetRoute(
    context,
    _SheetSpec(
      source: source,
      builder: builder,
      detents: detents,
      initialDetent: initialDetent,
      largestUndimmedDetent: largestUndimmedDetent,
      showDragHandle: showDragHandle,
      scrollingExpandsSheet: scrollingExpandsSheet,
      pageDragsMoveSheet: pageDragsMoveSheet,
      styleOf: (_) => style,
      onDetentChanged: onDetentChanged,
      controller: controller,
      restorationId: restorationId,
      sizing: sizing,
      placement: placement,
    ),
    isDismissible: isDismissible,
    scalesOnTouch: scalesOnTouch,
    semanticLabel: semanticLabel,
    onDismissAttempt: onDismissAttempt,
    onDismissed: onDismissed,
    routeSettings: routeSettings,
  );
}

/// The route of a sheet at its large detent that shows what another
/// presentation adapts to it, in the style [styleOf] reads where the sheet
/// stands, and again as that changes.
@internal
PresentationRoute<T> adaptedSheetRoute<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  required GlassSheetStyle Function(BuildContext context) styleOf,
  required String? semanticLabel,
  required bool isDismissible,
  required VoidCallback? onDismissAttempt,
  required VoidCallback? onDismissed,
  required RouteSettings? routeSettings,
}) => _sheetRoute(
  context,
  _SheetSpec(builder: builder, styleOf: styleOf),
  isDismissible: isDismissible,
  semanticLabel: semanticLabel,
  onDismissAttempt: onDismissAttempt,
  onDismissed: onDismissed,
  routeSettings: routeSettings,
);

PresentationRoute<T> _sheetRoute<T>(
  BuildContext context,
  _SheetSpec spec, {
  required bool isDismissible,
  required String? semanticLabel,
  required VoidCallback? onDismissAttempt,
  required VoidCallback? onDismissed,
  required RouteSettings? routeSettings,
  bool scalesOnTouch = true,
}) {
  final below = GlassPresentationBoundary.maybeStackHostOf(context);
  // A sheet of a navigator inside what it is shown from stands in that one's
  // content, not on it. The navigator tells: the route carries the stack of
  // where it was shown to its own content.
  bool standsInside(BuildContext context) =>
      switch (Navigator.maybeOf(context)) {
        final navigator? => identical(
          GlassPresentationBoundary.maybeStackHostOf(navigator.context),
          below,
        ),
        null => false,
      };
  final stack = GlassSheetStackHost();
  final dismiss = isDismissible
      ? DismissPolicy.all
      : const DismissPolicy({DismissTrigger.back});
  final given = GlassTheme.givenStyle(context, spec.styleOf(context))?.motion;
  return PresentationRoute(
    settings: routeSettings,
    presentation: Presentation<T, SheetMotion>(
      source: spec.source,
      motion: (environment) {
        final reduced = environment.traits.reduceMotion;
        final motion = SheetMotion.presented(
          dismissible: isDismissible,
          scalesOnTouch: scalesOnTouch,
          spring: reduced ? null : given?.spring,
          flingSpring: reduced ? null : given?.flingSpring,
          release: given?.release,
          flingVelocity: given?.flingVelocity,
          clock: environment.clock,
        );
        if (spec.source case final source?) {
          final lookOf = zoomLookOf(source);
          motion
            ..lookOf = lookOf
            ..preview = (zoomSourceOf(source)?.isPreview ?? false)
                ? lookOf()
                : null
            ..landing = _sheetOf[source];
          _sheetOf[source] = motion;
        }
        return motion;
      },
      // The band first, so what the route reads around the sheet is read in
      // the part of the window the sheet stands in.
      builder: (context, motion) => UnseenInsets(
        child: GlassSheetBand(
          child: GlassPresentationBoundary(
            level: GlassInterfaceLevel.elevated,
            stackHost: stack,
            child: _SheetAssembly(
              motion: motion,
              spec: spec,
              stack: stack,
              stackedOn: standsInside(context) ? null : below,
            ),
          ),
        ),
      ),
      // Back and Navigator.pop close it either way.
      dismiss: dismiss,
      dim: (motion) => motion.isLaidOut && !glassSheetStacks(stack)
          ? motion.dimOpacity * motion.dimming
          : 0,
      dimBuilder: (context) => dimmingFill(
        context,
        GlassTheme.givenStyle(context, spec.styleOf(context))?.dimmingColor,
      ),
      modal: (motion) => !motion.isLaidOut || motion.dimming > 0,
      onDismissAttempt: onDismissAttempt == null
          ? null
          : (_) => onDismissAttempt(),
      onDismissed: onDismissed == null ? null : (_) => onDismissed(),
      semanticLabel: semanticLabel,
      semanticsRole: SemanticsRole.dialog,
      barrierLabelOf: isDismissible
          ? (context) => GlassLocalizations.of(context).sheetDismissLabel
          : null,
    ),
  );
}

// The sheet that last left each source.
final _sheetOf = Expando<SheetMotion>('SheetMotion');

/// What [showGlassSheet] was asked for.
@immutable
class const _SheetSpec({
  required final WidgetBuilder builder,

  /// The sheet's own style where it stands.
  required final GlassSheetStyle? Function(BuildContext context) styleOf,
  final MotionSource? source,
  final List<GlassSheetDetent> detents = const [GlassSheetDetent.large],
  final GlassSheetDetent? initialDetent,
  final GlassSheetDetent? largestUndimmedDetent,
  final bool showDragHandle = false,
  final bool scrollingExpandsSheet = true,
  final bool pageDragsMoveSheet = true,
  final ValueChanged<GlassSheetDetent>? onDetentChanged,
  final GlassSheetController? controller,
  final String? restorationId,
  final GlassSheetSizing sizing = GlassSheetSizing.page,
  final GlassSheetPlacement placement = GlassSheetPlacement.automatic,
}) {}

// The glass sheet on its core: the look resolved where the sheet stands,
// the presentation's dismissal, and the content's bars and material.
class const _SheetAssembly({
  required final SheetMotion motion,
  required final _SheetSpec spec,
  // The sheet's own stack, which what is shown from inside it stands on.
  required final GlassSheetStackHost stack,
  // The presentation this one was shown from, which it stacks on.
  required final GlassStackHost? stackedOn,
}) extends StatefulWidget {
  @override
  State<_SheetAssembly> createState() => _SheetAssemblyState();
}

class _SheetAssemblyState() extends State<_SheetAssembly> {
  // The app's content, one widget for the sheet's life: a new wrapper
  // around it leaves the app's builder alone, and its key keeps its state where
  // the window comes to have a column.
  late final Widget _app = switch ((
    Builder(key: GlobalKey(), builder: widget.spec.builder),
    widget.spec.source,
  )) {
    (final app, final source?) => _part(MatchedZoomPart.page, source, app),
    (final app, null) => app,
  };

  // The core runs a builder again when it is a new function, so each is
  // made again only when what it draws with changes: the look, by value.
  GlassSheetStyle? _look;
  late RawGlassSheetBackgroundBuilder _background;
  late RawGlassSheetDragHandleBuilder _dragHandle;
  NavigationBarSize? _bars;
  TextStyle? _textStyle;
  Color? _pageColor;
  BarColumnBox? _column;
  WidgetBuilder? _content;
  // The parts the content shares with the look of its source.
  late final _shared = MatchedZoom(
    progress: widget.motion.select((m) => m.zoom?.reach ?? 1),
  );
  late final _lookShows = widget.motion.select((m) => (m.zoom?.look ?? 0) > 0);

  Widget _part(MatchedZoomPart part, MotionSource source, Widget child) =>
      MatchedZoomScope(
        source: source,
        part: part,
        zoom: _shared,
        child: child,
      );

  // The glass of the source the sheet zooms out of, read as each zoom
  // starts; null for a source of no glass of its own.
  ({ZoomGlass glass, ValueGetter<RenderBox?> content})? _sourceGlass;

  ZoomGlass? _readSourceGlass() {
    final source = widget.spec.source;
    _sourceGlass = source == null ? null : zoomGlassOf(source);
    return _sourceGlass?.glass;
  }

  // The source's content draws in the sheet only while the sheet holds the
  // source: the source paints it again from the frame it is let go.
  RenderBox? _sourceContentBox() => switch (widget.spec.source) {
    final source? when source.isHidden => _sourceGlass?.content(),
    _ => null,
  };

  // Whether the sheet may grow out of its source's glass, decided as it is
  // first built, so that a sheet zooming out of a flat source, or of none,
  // builds none of what the liquid zoom draws.
  late final bool _mayGrowFromGlass = switch (widget.spec.source) {
    final source? => zoomsFromGlass(source),
    null => false,
  };

  @override
  void dispose() {
    widget.motion.sheetGone();
    super.dispose();
  }

  void _resolved(GlassSheetStyle look) {
    if (look == _look) return;
    _look = look;
    _background = (context, details) {
      final glass = GlassSheetBackgroundDetails(
        frame: details.frame,
        fill: details.fill,
        stance: details.stance,
        style: look,
      );
      return look.backgroundBuilder?.call(context, glass) ??
          GlassSheetBackground(details: glass);
    };
    _dragHandle = (context, details) {
      final glass = GlassSheetDragHandleDetails(
        shown: details.shown,
        detent: details.detent,
        detents: details.detents,
        statesListenable: details.statesListenable,
        style: look,
      );
      return GlassMaterialScope(
        glass: glassSheetGlassOf(context),
        child: Builder(
          builder: (context) =>
              look.dragHandleBuilder?.call(context, glass) ??
              GlassSheetDragHandle(details: glass),
        ),
      );
    };
  }

  // A sheet is no part of the window's first row: its bars lie flat, as UIKit's
  // do, in the bar size of the place it stands in, but for what [column] takes
  // of them, the window's. Its pages fill with [pageColor], or with their own.
  WidgetBuilder _contentOf(
    NavigationBarSize bars,
    BarColumnBox? column,
    TextStyle? textStyle,
    Color? pageColor,
  ) {
    if (_content case final content?
        when bars == _bars &&
            column.isSameAs(_column) &&
            textStyle == _textStyle &&
            pageColor == _pageColor) {
      return content;
    }
    _bars = bars;
    _column = column;
    _textStyle = textStyle;
    _pageColor = pageColor;
    return _content = (context) => NavigationBarWindow(
      size: bars,
      rowTop: NavigationBarWindow.sheetRowTop,
      sheet: true,
      child: GlassEnvironmentOverride(
        windowControls: GlassWindowControls.none,
        barColumn: GlassBarColumn.none,
        occlusions: const [],
        child: GlassMaterialScope(
          glass: glassSheetGlassOf(context),
          child: GlassLookText(
            style: textStyle,
            child: GlassPageBackground(
              color: pageColor,
              child: column == null
                  ? _app
                  : _SheetColumn(
                      motion: widget.motion,
                      window: column,
                      child: _app,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    final look = GlassSheetStyleInternal.resolve(
      context,
      spec.styleOf(context),
    );
    _resolved(look);
    // A background of the app's own is no glass the source's could fuse
    // with: such a sheet zooms as a card.
    widget.motion.glassSource =
        _mayGrowFromGlass && look.backgroundBuilder == null
        ? _readSourceGlass
        : null;
    final handle = PresentationHandle.of(context);
    final background = GlassDynamicColor.resolve(
      GlassTheme.colorsOf(context).background,
      context,
    );
    return RawGlassSheet(
      motion: widget.motion,
      builder: _contentOf(
        BarRoom.presentedSizeOf(context),
        BarRoom.columnBoxOf(context),
        look.textStyle,
        look.backgroundColor == background ? null : look.backgroundColor,
      ),
      canDismiss: () => handle.canDismiss(DismissTrigger.interaction),
      onDismiss: () => handle.dismiss(DismissTrigger.interaction),
      dismissing: _Dismissing(handle),
      detents: spec.detents,
      initialDetent: spec.initialDetent,
      largestUndimmedDetent: spec.largestUndimmedDetent,
      showDragHandle: spec.showDragHandle,
      scrollingExpandsSheet: spec.scrollingExpandsSheet,
      pageDragsMoveSheet: spec.pageDragsMoveSheet,
      onDetentChanged: spec.onDetentChanged,
      controller: spec.controller,
      restorationId: spec.restorationId,
      sizing: spec.sizing,
      placement: spec.placement,
      dimmingColor: look.dimmingColor,
      cornerRadius: look.cornerRadius,
      formSize: look.formSize,
      backgroundBuilder: _background,
      dragHandleBuilder: _dragHandle,
      stackedOn: widget.stackedOn,
      stackHost: widget.stack,
      sourceLook: switch (spec.source) {
        final source? when zoomSourceOf(source) != null => _part(
          MatchedZoomPart.look,
          source,
          // Stretched to all of the container, however large that is.
          ZoomSourceLook(
            source,
            shows: _lookShows,
            placed: (size) =>
                Matrix4.diagonal3Values(1 / size.width, 1 / size.height, 1),
          ),
        ),
        _ => null,
      },
      sourceContent: _mayGrowFromGlass
          ? _SourceContent(motion: widget.motion, content: _sourceContentBox)
          : null,
    );
  }
}

// What a glass source draws on its glass, drawn live where the source's
// glass is in each frame of a liquid zoom, scaled with it, as its look
// fades (SheetMotionLiquid.liquid); it covers the sheet's container.
class const _SourceContent({
  required final SheetMotion motion,
  required final ValueGetter<RenderBox?> content,
}) extends LeafRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSourceContent(motion, content);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSourceContent renderObject,
  ) => renderObject
    ..motion = motion
    ..content = content;
}

class _RenderSourceContent(
  var SheetMotion _motion,
  var ValueGetter<RenderBox?> content,
) extends RenderBox {
  this : _frames = _framesOf(_motion);

  MotionSelection<Object?> _frames;
  final _fade = LayerHandle<OpacityLayer>();
  final _place = LayerHandle<TransformLayer>();
  // Whether a liquid zoom draws, the only time this composites.
  bool _drawing = false;

  // The source's content as this last drew it. Drawn here, its layer hangs
  // in this layer tree, where the source's own paint does not find it.
  RenderBox? _lent;

  // The layer it last drew in here, and how it lay in this box: what still
  // shows of a source that is gone while the sheet goes back.
  final _drawn = LayerHandle<OffsetLayer>();
  Matrix4 _drawnAt = Matrix4.identity();
  bool get _isGone => _lent?.attached == false;

  // Hands the source's content back: its parent paints again and takes the
  // content's layer back into the source's layer tree. Outside paint, as a
  // paint marks no other box to paint.
  void _giveBack() {
    final lent = _lent;
    _lent = null;
    _drawn.layer = null;
    if (lent != null && lent.attached) lent.parent?.markNeedsPaint();
  }

  void _changed() {
    final drawing = _frames.value != null;
    if (drawing != _drawing) {
      _drawing = drawing;
      markNeedsCompositingBitsUpdate();
    }
    if (_lent != null && (!drawing || !_isGone && content() == null)) {
      _giveBack();
    }
    markNeedsPaint();
  }

  static MotionSelection<Object?> _framesOf(SheetMotion motion) =>
      motion.select((m) {
        final liquid = m.liquid;
        return liquid == null ? null : (liquid.drop, liquid.look);
      });

  SheetMotion get motion => _motion;
  set motion(SheetMotion value) {
    if (identical(value, _motion)) return;
    _motion = value;
    if (attached) _frames.removeRenderListener(_changed);
    _frames = _framesOf(value);
    if (attached) {
      _frames.addRenderListener(_changed);
      _changed();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _drawing = _frames.value != null;
    _frames.addRenderListener(_changed);
  }

  @override
  void detach() {
    _frames.removeRenderListener(_changed);
    _giveBack();
    super.detach();
  }

  @override
  void dispose() {
    _fade.layer = null;
    _place.layer = null;
    _drawn.layer = null;
    super.dispose();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool get alwaysNeedsCompositing => _drawing;

  @override
  void paint(PaintingContext context, Offset offset) {
    final liquid = _motion.liquid;
    final box = content();
    if (liquid == null || box == null && !_isGone || liquid.look <= 0) {
      _fade.layer = null;
      _place.layer = null;
      return;
    }
    if (box != null) {
      _lent = box;
      _drawnAt = transformBetween(box, this);
    }
    final from = liquid.source;
    final to = liquid.drop.outerRect;
    final scale = from.isEmpty
        ? 0.0
        : math.min(to.width / from.width, to.height / from.height);
    final place = Matrix4.translationValues(to.center.dx, to.center.dy, 0)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-from.center.dx, -from.center.dy, 0, 1)
      ..multiply(_drawnAt);
    _fade.layer = context.pushOpacity(
      offset,
      (liquid.look * 255).round(),
      (context, offset) {
        _place.layer = context.pushTransform(
          true,
          offset,
          place,
          (context, offset) {
            if (box != null) return context.paintChild(box, offset);
            if (_drawn.layer case final last?) context.addLayer(last);
          },
          oldLayer: _place.layer,
        );
      },
      oldLayer: _fade.layer,
    );
    if (box != null) {
      _drawn.layer = _place.layer?.firstChild as OffsetLayer?;
    }
  }
}

// Whether the presentation closes, as the sheet reads it at each touch:
// the handle's own answer, which a dismissal begun in a build already
// gives while its notifier waits for the build to end.
final class _Dismissing(final PresentationHandle _handle)
    extends HeardThrough
    implements ValueListenable<bool> {
  @override
  bool get value => _handle.isDismissing;

  @override
  Iterable<Listenable> get sources => [_handle.dismissing];
}

/// The colors of a sheet, light and dark (simulator).
abstract final class _Colors() {
  static const dragHandle = GlassDynamicColor.withBrightness(
    color: Color(0x4D3C3C43),
    darkColor: Color(0x4DEBEBF5),
  );
}

// Gives the pages of a sheet the part of iPhone Duo's column of bars, the one
// of [window], that the sheet stands over, as on the cover display, whose
// column stays where it is as a sheet comes: under the status cluster and as
// far from the window's edges as a page's, but from the sheet's top as far as
// from its side.
//
// A sheet beside the column, as on the inner display, has its bars in rows.
//
// Measured on the iOS 27.3 simulator at 70 points and at the medium and the
// large detent. NEAR: a sheet over the whole of a window compact in height, and
// a sheet between two detents.
class const _SheetColumn({
  required final SheetMotion motion,
  required final BarColumnBox window,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_SheetColumn> createState() => _SheetColumnState();
}

class _SheetColumnState() extends State<_SheetColumn> {
  late final _place = widget.motion.select((m) => m.place);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _place,
    builder: (context, _) => LayoutBuilder(
      builder: (context, constraints) => _inColumn(
        context,
        Size(
          constraints.maxWidth,
          constraints.hasTightHeight
              ? constraints.maxHeight
              : widget.motion.laidHeight,
        ),
      ),
    ),
  );

  // The bars in the box of [size] the content has, all it is laid out in.
  Widget _inColumn(BuildContext context, Size size) {
    final box = _boxOf(size);
    final column = box?.column ?? GlassBarColumn.none;
    final media = MediaQuery.of(context);
    EdgeInsets clear(EdgeInsets insets) => switch (column.side) {
      GlassBarColumnSide.left => insets.copyWith(
        left: math.max(insets.left, column.reservedWidth),
      ),
      GlassBarColumnSide.right => insets.copyWith(
        right: math.max(insets.right, column.reservedWidth),
      ),
      null => insets,
    };
    return MediaQuery(
      data: media.copyWith(
        padding: clear(media.padding),
        viewPadding: clear(media.viewPadding),
      ),
      child: GlassEnvironmentOverride(
        barColumn: column,
        child: GlassSharedBars(box: box, child: widget.child),
      ),
    );
  }

  BarColumnBox? _boxOf(Size size) {
    final (:column, size: window, :occlusions, below: _, outside: _) =
        widget.window;
    final place = _place.value;
    final side = (window.width - size.width) / 2;
    final reserved = column.reservedWidth - side;
    if (place == null || reserved < glassColumnWidth) return null;
    final outside = EdgeInsets.fromLTRB(
      side,
      side,
      side,
      (window.height - place.bottom).clamp(0, side),
    );
    final to = Offset(-side, -place.top);
    return (
      column: GlassBarColumn(side: column.side!, reservedWidth: reserved),
      size: size,
      occlusions: [for (final occlusion in occlusions) occlusion.shift(to)],
      below: 0.0,
      outside: outside,
    );
  }
}
