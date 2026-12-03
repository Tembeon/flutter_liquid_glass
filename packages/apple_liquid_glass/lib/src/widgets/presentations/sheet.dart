import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/src/foundation/keyboard.dart';
import 'package:apple_liquid_glass/src/foundation/media.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/toolbar.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

part 'package:apple_liquid_glass/src/widgets/presentations/sheet.style.g.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/sheet_detents.dart';
part 'package:apple_liquid_glass/src/widgets/presentations/sheet_form.dart';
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
class GlassSheetStyle extends GlassStyle<GlassSheetStyle>
    with _$GlassSheetStyle {
  /// Creates a style.
  const GlassSheetStyle({
    this.backgroundColor,
    this.dragHandleColor,
    this.textStyle,
    this.cornerRadius,
    this.formSize,
  });

  /// The theme's [GlassSheetStyle] at [context], or null without one: the
  /// look between a widget's own style and its defaults.
  static GlassSheetStyle? maybeOf(BuildContext context) =>
      GlassTheme.styleOf<GlassSheetStyle>(context);

  /// The opaque fill of a sheet that fills the screen or sits under another;
  /// white in light and 0x1C1C1E in dark by default.
  ///
  /// Measured on the iOS simulator (sheets passport, "Background").
  final Color? backgroundColor;

  /// The drag handle; 0x3C3C43 at 30 percent in light and 0xEBEBF5 at 30
  /// percent in dark, tertiaryLabel's color, by default.
  ///
  /// Measured on the iOS 27.2 simulator (colors passport, "Labels and
  /// separators").
  final Color? dragHandleColor;

  /// The default text of the content, over 17 points in label.
  ///
  /// Measured on the iOS 27.2 simulator: 17 points is iOS's body size
  /// (typography passport, "Text styles and Dynamic Type").
  final TextStyle? textStyle;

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
  final double? cornerRadius;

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
  final Size? formSize;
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
/// sheet up until the app closes it. A scroll view in the content passes
/// [GlassSheet.scrollControllerOf] as its controller, so a drag on it
/// moves the sheet. The [context] needs a [Navigator] above it, as any
/// `WidgetsApp` gives; with `level` at its default the sheet covers the
/// whole app, bars and tabs included.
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
/// between them on UIKit's critically damped spring of response 0.344: a
/// drag carries it and rubber-bands past its largest and smallest
/// detents, a release picks the detent its speed projects to, a drag down
/// past the smallest dismisses it, and a tap at its top cycles to the next
/// detent.
///
/// Detents at or below `largestUndimmedDetent` leave the page undimmed
/// and touchable; the others dim it 20 percent. A keyboard raises every
/// detent by its height. A drag on the content's main scrollable, driven
/// by [GlassSheet.scrollControllerOf], moves the sheet first while the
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

  final dimming = GlassColors.dimmingOpacityOf(
    GlassTraits.of(context).brightness,
  );
  // A sheet shown from inside another stacks on it: the page keeps the
  // first one's dim, and the second dims the first's area instead.
  final host = context.getInheritedWidgetOfExactType<_SheetScope>()?.state;
  final parent = host is _SheetViewState ? host : null;
  final dismiss = isDismissible
      ? DismissPolicy.all
      : const DismissPolicy({DismissTrigger.back});
  final barrierLabel = isDismissible
      ? GlassLocalizations.of(context).sheetDismissLabel
      : null;
  final detented = detents.any((detent) => !detent.isLarge);
  if (_placementAt(context, sizing: sizing, detented: detented).form) {
    return PresentationRoute(
      settings: routeSettings,
      presentation: Presentation<T, FullScreenMotion>(
        motion: (environment) => FullScreenMotion(
          height: environment.bounds.height,
          clock: environment.clock,
        ),
        builder: (context, motion) =>
            _FormSheetView(motion: motion, spec: spec),
        dismiss: dismiss,
        dim: (motion) => dimming * motion.opacity,
        modal: (motion) => true,
        onVeto: onDismissAttempt == null ? null : (_) => onDismissAttempt(),
        onDismissed: onDismissed == null ? null : (_) => onDismissed(),
        semanticsLabel: semanticLabel,
        semanticsRole: SemanticsRole.dialog,
        barrierLabel: barrierLabel,
      ),
    );
  }
  return PresentationRoute(
    settings: routeSettings,
    presentation: Presentation<T, SheetMotion>(
      motion: (environment) => SheetMotion.presented(
        dismissible: isDismissible,
        scalesOnTouch: scalesOnTouch,
        clock: environment.clock,
      ),
      builder: (context, motion) => _SheetPart(
        child: _SheetView(motion: motion, spec: spec, parent: parent),
      ),
      // Back and Navigator.pop close it either way.
      dismiss: dismiss,
      dim: parent != null
          ? null
          : (motion) => motion.isLaidOut ? dimming * motion.dimming : 0,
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
class _SheetSpec {
  const _SheetSpec({
    required this.builder,
    required this.detents,
    required this.initialDetent,
    required this.largestUndimmedDetent,
    required this.showDragHandle,
    required this.isDismissible,
    required this.scrollingExpandsSheet,
    required this.style,
    required this.onDetentChanged,
    required this.controller,
    required this.restorationId,
    required this.sizing,
    required this.placement,
  });

  final WidgetBuilder builder;
  final List<GlassSheetDetent> detents;
  final GlassSheetDetent? initialDetent;
  final GlassSheetDetent? largestUndimmedDetent;
  final bool showDragHandle;
  final bool isDismissible;
  final bool scrollingExpandsSheet;
  final GlassSheetStyle? style;
  final ValueChanged<GlassSheetDetent>? onDetentChanged;
  final GlassSheetController? controller;
  final String? restorationId;
  final GlassSheetSizing sizing;
  final GlassSheetPlacement placement;

  GlassSheetStyle lookOf(BuildContext context) =>
      (style ?? const GlassSheetStyle()).merge(
        GlassSheetStyle.maybeOf(context),
      );
}

/// What a sheet's content can do with its sheet.
///
/// See also:
///
///  * [showGlassSheet], which shows one.
///  * [GlassSheetController], the same from the code that showed it.
abstract interface class GlassSheet {
  /// The detent the sheet rests at or heads to.
  GlassSheetDetent get detent;

  /// The sheet's detents.
  List<GlassSheetDetent> get detents;

  /// Moves the sheet to [detent] on the sheet's spring.
  void animateTo(GlassSheetDetent detent);

  /// Resolves the custom detents again, as UIKit's `invalidateDetents`: for a
  /// [GlassSheetDetent.custom] whose resolver reads something that changed.
  ///
  /// The sheet moves to the new height of its detent on its spring.
  void invalidateDetents();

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
  static ScrollController scrollControllerOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<_SheetScope>();
    if (scope == null) {
      throw FlutterError(
        'GlassSheet.scrollControllerOf called outside a glass sheet.',
      );
    }
    return scope.state._scroll;
  }
}

/// Package-internal members of [GlassSheet].
@internal
extension GlassSheetInternal on GlassSheet {
  /// What a page in the sheet around [context] does as the sheet becomes a
  /// capsule, or null outside a sheet: how far its navigation bar moves up
  /// and its content down, out of the capsule, and how far down its toolbar
  /// moves to stand centred in it.
  static ({
    ValueListenable<double> barShift,
    ValueListenable<double> contentShift,
    ValueListenable<double> toolbarDrop,
  })?
  capsuleOf(BuildContext context) {
    final state = context.getInheritedWidgetOfExactType<_SheetScope>()?.state;
    if (state is! _SheetViewState) return null;
    return (
      barShift: state._barShift,
      contentShift: state._contentShift,
      toolbarDrop: state._toolbarDrop,
    );
  }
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
/// changes, whether a drag, a tap or [animateTo] changed it. A controller
/// serves one sheet at a time.
///
/// See also:
///
///  * [GlassSheet.of], the same from inside the sheet.
///  * [showGlassSheet], which takes it.
class GlassSheetController extends ChangeNotifier {
  _SheetHost? _sheet;

  /// Whether a sheet shown with this controller is up.
  bool get isAttached => _sheet != null;

  /// The detent the sheet rests at or heads to.
  GlassSheetDetent get detent {
    final sheet = _sheet;
    if (sheet == null) {
      throw FlutterError('GlassSheetController.detent read with no sheet.');
    }
    return sheet.detent;
  }

  /// Moves the sheet to [detent] on the sheet's spring; does nothing with
  /// no sheet attached.
  void animateTo(GlassSheetDetent detent) => _sheet?.animateTo(detent);

  /// See [GlassSheet.invalidateDetents]; does nothing with no sheet
  /// attached.
  void invalidateDetents() => _sheet?.invalidateDetents();

  void _attach(_SheetHost sheet) {
    assert(_sheet == null, 'a GlassSheetController serves one sheet at a time');
    _sheet = sheet;
    sheet._detent.addListener(notifyListeners);
  }

  void _detach(_SheetHost sheet) {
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
  ValueNotifier<int> get _detent;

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
      _detent.value = restored;
    }
    _keepDetent();
  }

  void _keepDetent() {
    if (_keeps) _restoredDetent.value = _detent.value;
  }

  @override
  void dispose() {
    _restoredDetent.dispose();
    super.dispose();
  }
}

/// What a sheet's scope gives its content past [GlassSheet]: the
/// controller of its main scrollable.
abstract interface class _SheetHost implements GlassSheet {
  ScrollController get _scroll;
  ValueListenable<int> get _detent;
}

class _SheetScope extends InheritedWidget {
  const _SheetScope({required this.state, required super.child});

  final _SheetHost state;

  @override
  bool updateShouldNotify(_SheetScope oldWidget) => false;
}

/// Rebuilds what read the sheet with [GlassSheet.of] when its detent
/// changes, and nothing else.
class _DetentScope extends InheritedNotifier<ValueNotifier<int>> {
  const _DetentScope({
    required this.state,
    required ValueNotifier<int> detent,
    required super.child,
  }) : super(notifier: detent);

  final GlassSheet state;
}

/// The sheet's geometry in one frame.
@immutable
class _Frame {
  const _Frame({
    required this.height,
    required this.transform,
    required this.body,
    this.hidden = false,
    this.cover = 0,
  });

  final double height;
  final Matrix4 transform;
  final RSuperellipse body;

  // Whether a sheet stacked over this one hides it.
  final bool hidden;

  // The opacity of the black a sheet stacked over this one dims it with.
  final double cover;
}

/// The colors of a sheet, light and dark (simulator).
abstract final class _Colors {
  static const docked = GlassDynamicColor.withBrightness(
    color: Color(0xFFFFFFFF),
    darkColor: Color(0xFF1C1C1E),
  );
  static const grabber = GlassDynamicColor.withBrightness(
    color: Color(0x4D3C3C43),
    darkColor: Color(0x4DEBEBF5),
  );
}
