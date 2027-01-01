import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/ambient.dart';
import 'package:apple_liquid_glass/src/foundation/misuse.dart';
import 'package:apple_liquid_glass/src/motion_laws/popover_motion.dart'
    show PopoverTuning;
import 'package:apple_liquid_glass/src/raw/anchor.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/motion_style.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/sheet.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show SemanticsRole;
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/foundation.dart' show GlassEnvironment;
export 'package:apple_liquid_glass/raw.dart'
    show GlassPopoverBackgroundBuilder, GlassPopoverDetails, PopoverShape;

part 'package:apple_liquid_glass/src/widgets/presentations/popover.style.g.dart';

/// The look of popovers; a null field leaves it to the theme's style, then the
/// default.
///
/// A popover that adapts to a sheet draws in the sheet's style with this
/// style's text.
///
/// See also:
///
///  * [showGlassPopover], which wears it.
///  * [GlassSheetStyle], the style of the sheet a popover adapts to.
@immutable
final class const GlassPopoverStyle({
  /// The default text of the content, over 17 points in label.
  ///
  /// Measured on the iOS 27.2 simulator: 17 points is iOS's body size
  /// (typography passport, "Text styles and Dynamic Type").
  final TextStyle? textStyle,

  /// The tint of the popover's glass, or null for untinted glass
  /// (`popoverPresentationController.backgroundColor`); on a phone, where
  /// the popover presents as a sheet, the sheet's background.
  final Color? backgroundColor,

  /// What the popover dims the page with at its full strength, alpha included;
  /// null for nothing, as iOS's, whatever the theme's
  /// [GlassColorScheme.dimming].
  ///
  /// It is for a popover that explains one thing and wants the rest of the page
  /// quiet. A popover that adapts to a sheet dims with it in place of the
  /// sheet's own. The popover reads whether it dims once, as it shows, from the
  /// context it is shown from.
  final Color? dimmingColor,

  /// How the popover comes and goes in place of growing out of its arrow's tip
  /// and shrinking back into it; null for that.
  ///
  /// The arrow's tip stays the point a transition scales and turns the popover
  /// about, whatever its [ContentTransition.alignment], and its blur is left
  /// out. A popover that adapts to a sheet moves as a sheet
  /// (`GlassSheetStyle.motion`).
  final GlassPresentationMotionStyle? motion,

  /// How much further in from the screen's sides the popover keeps, past the 10
  /// points it always keeps and the safe area, as UIKit's
  /// `popoverLayoutMargins` does; none by default.
  ///
  /// A popover that adapts to a sheet takes none: the sheet spans the screen.
  ///
  /// Measured: the 10 points (popover passport, "Sizes").
  final EdgeInsetsGeometry? margin,

  /// Builds what stands under the content and its arrow in place of
  /// [GlassPopoverBackground], which it may keep, such as a speech bubble of
  /// the app's own drawn along the details' shape.
  ///
  /// The popover keeps its place, its motion, its dismissal and its
  /// semantics. What the builder returns grows out of the arrow's tip with the
  /// content, but fades only as it draws itself by the details' opacity. It
  /// runs when the shape changes, not as the popover opens. [backgroundColor]
  /// is the builder's to draw, and a popover that adapts to a sheet has the
  /// sheet's background.
  ///
  /// Null leaves it to the theme's builder, then [GlassPopoverBackground].
  final GlassPopoverBackgroundBuilder? backgroundBuilder,
}) extends GlassStyle<GlassPopoverStyle> with _$GlassPopoverStyle {
  /// Creates a style.
  this;
}

/// Shows [builder]'s content in an iOS 27 popover next to its source and
/// completes with the result it is closed with.
///
/// UIKit: a view controller presented with `.popover`. SwiftUI: `popover`.
/// Flutter: none.
///
/// It points at [anchor] and follows it in the frame it moves, as the anchor's
/// widget reflows or slides with a page; an anchor whose widget leaves keeps
/// the popover where it pointed. The content takes its own size, at most 1024
/// points and the screen less the safe area, at least 10 points a side; along a
/// side where it takes all the room it is offered, however much, as a list
/// does, it has no size of its own and takes UIKit's default instead, 320
/// points across and 480 down, within the screen. The popover places it above,
/// after, below or before the source as UIKit does and joins an arrow to it,
/// glass and arrow one body, up to the safe area and at least 10 points from
/// the screen's sides. [permittedArrowDirections] limits it to the sides whose
/// arrow points one of these ways; it is not empty, and holds every direction
/// by default. It goes to the side that keeps most of it, and where that is too
/// small is squeezed into the room beside or below the source, or with
/// `canOverlapAnchor` keeps its size and covers the source (UIKit
/// `canOverlapSourceViewRect`, false by default; [placePopover]). Open, it
/// goes along with a source that moves, squeezed at the edge of the room above
/// it to 87 points, then below it, and off the screen after a source that
/// scrolls away past the top. It grows out of the arrow's tip on a spring of
/// response 0.345 and shrinks back into it on one of 0.373; under Reduce Motion
/// it only fades. A tap outside, Escape, Back (Android's predictive back
/// shrinking it with the gesture) and a screen reader's dismiss close it, and
/// so does a scroll of what it was shown from. A finger that drags the page
/// beside it scrolls the page, and the popover closes as that begins. Screen
/// readers hear a dialog, named by [semanticLabel] when given, and find the
/// dimming as [GlassLocalizations.popoverDismissLabel].
///
/// With `isDismissible` false only Back and `Navigator.pop` close it, as
/// UIKit's `isModalInPresentation` keeps it up: a tap outside leaves it up
/// and calls `onDismissAttempt`, as `presentationControllerDidAttemptToDismiss`
/// is called, and neither Escape, a screen reader's dismiss nor a scroll is
/// offered. A `PopScope` in it that vetoes calls `onDismissAttempt` too.
/// `onDismissed` runs once the popover has gone, however it closed, as the
/// completion of UIKit's dismissal does; the returned future completes
/// earlier, when it starts to close.
///
/// With `modal` false the page below stays live, as UIKit's
/// `passthroughViews` let it be: touches outside reach the page and leave
/// the popover up, as a scroll of the page does; Escape, Back or
/// `Navigator.pop` then close it, and a finger on the page goes on there
/// meanwhile.
/// [GlassPopoverStyle.margin] keeps it further in from the screen's sides. A
/// popover that adapts to a sheet takes neither: the sheet is modal and spans
/// the screen.
///
/// With `takesFocus` false beside it the focus stays where it is, so the user
/// types on while the popover shows: names to complete, at a
/// `GlassAnchor.text`. The keyboard stays up and has the keys, Escape too, and
/// a tap in the popover leaves the text its focus. The page keeps its accent,
/// which turns gray under any other popover. A sheet it adapts to takes
/// the focus all the same: pass [GlassPopoverAdaptation.none].
///
/// Where the window is compact, [adaptation] decides per axis what the
/// popover presents as ([GlassPopoverAdaptation]): by default a sheet at its
/// large detent where the window is compact across
/// ([GlassEnvironment.horizontalSizeClass]: a phone in portrait, a narrow
/// window on a tablet) or in height (a phone in landscape, where the sheet
/// covers the whole window), as UIKit adapts one. The sheet takes the popover's
/// dismissal options. The choice is made when the popover shows: a window whose
/// size class changes meanwhile keeps it. `routeSettings` names the route, the
/// sheet's too, as `showDialog`'s does. [glassPopoverRoute] is the route it
/// pushes.
///
/// The content reads no safe area and no keyboard in its `MediaQuery`: the
/// popover keeps clear of both.
///
/// The content sits on the popover's glass ([GlassMaterialContext]): a page in
/// it has no ground, and the cards of a list let the glass through, a little
/// darker in light and lighter in dark. A `GlassMaterialScope.opaque` around
/// the content keeps both solid. Measured on the iOS 27.3 simulator: an inset
/// grouped `UITableView` in a popover. A SwiftUI `Form` looks alike in dark and
/// is solid in light.
///
/// The size class is the one at [context], the presenter's, as UIKit adapts
/// a popover by its presenter's traits: shown from a split view's column
/// narrower than [GlassEnvironment.regularWidthFrom], or from a form sheet,
/// whose content is compact across, the popover adapts too.
///
/// [style] sets the text of the content, the tint of the glass and the margin
/// over the theme's, and takes a builder for another background
/// ([GlassPopoverStyle]). The popover is [RawGlassPopover], in `raw.dart`, with
/// the popover's glass and the content's look.
///
/// Fidelity. Measured: the default size, the 1024 point cap and the 10 point
/// margins (popover passport, "Sizes"); at runtime UIKit takes its larger
/// default, 375 by 667, only in a window at least 1024 tall, so an iPhone
/// always takes 320 by 480. Measured on an iPhone 16 Pro: the springs (alerts
/// passport, "Action sheet popover"). Measured on an iPhone in portrait: a
/// popover adapts there (presentation passport, "Popover on iPhone"). Measured
/// on the iOS 27.3 simulator: one shown in a window 956 by 440, regular across
/// and compact in height, is a sheet over the whole of it, also after the phone
/// was upright meanwhile, where it is the sheet of any phone; with the source
/// in no scroll view, what a finger that drags the page up does to a popover,
/// modal or not; and with the source in the page that scrolls under it, where
/// one that is not modal stands then, up to both edges of the screen and past
/// them. NEAR: a finger that goes across that page closes a modal one too, and
/// one on a page that does not scroll leaves it; and a popover beside its
/// source changes sides as one above it does. The adaptation of a popover shown
/// from a compact column or a form sheet in a regular window is UIKit's
/// documented one, not measured.
///
/// See also:
///
///  * [glassPopoverRoute], the route it pushes.
///  * [showGlassSheet], what it adapts to in a compact window.
///  * [RawGlassPopover], its core, in `raw.dart`.
///  * `GlassMenuAnchor`, a menu on a control.
Future<T?> showGlassPopover<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  required GlassAnchor anchor,
  GlassPopoverAdaptation adaptation = const GlassPopoverAdaptation(),
  Set<GlassPopoverArrowDirection> permittedArrowDirections =
      GlassPopoverArrowDirection.any,
  bool canOverlapAnchor = false,
  GlassPopoverStyle? style,
  String? semanticLabel,
  bool modal = true,
  bool takesFocus = true,
  bool isDismissible = true,
  VoidCallback? onDismissAttempt,
  VoidCallback? onDismissed,
  RouteSettings? routeSettings,
  PresentationLevel level = PresentationLevel.window,
}) {
  assert(debugCheckCanShow(context, 'showGlassPopover'), 'a place to show it');
  return showPresentation(
    context,
    glassPopoverRoute<T>(
      context: context,
      builder: builder,
      anchor: anchor,
      adaptation: adaptation,
      permittedArrowDirections: permittedArrowDirections,
      canOverlapAnchor: canOverlapAnchor,
      style: style,
      semanticLabel: semanticLabel,
      modal: modal,
      takesFocus: takesFocus,
      isDismissible: isDismissible,
      onDismissAttempt: onDismissAttempt,
      onDismissed: onDismissed,
      routeSettings: routeSettings,
    ),
    level: level,
  );
}

/// The route [showGlassPopover] pushes, for a navigator that restores it:
/// build it in the static builder `Navigator.restorablePush` takes, and the
/// popover comes back after the app is restarted.
///
/// ```dart
/// @pragma('vm:entry-point')
/// static Route<void> _info(BuildContext context, Object? arguments) {
///   final [left, top, width, height] = (arguments! as List<Object?>)
///       .cast<double>();
///   return glassPopoverRoute<void>(
///     context: context,
///     anchor: GlassAnchor.rect(Rect.fromLTWH(left, top, width, height)),
///     builder: (context) => const Info(),
///   );
/// }
///
/// void showInfo() {
///   final box = context.findRenderObject()! as RenderBox;
///   final rect = box.localToGlobal(Offset.zero) & box.size;
///   Navigator.restorablePush(
///     context,
///     _info,
///     arguments: [rect.left, rect.top, rect.width, rect.height],
///   );
/// }
/// ```
///
/// Its parameters are [showGlassPopover]'s, and the popover is presented
/// from the navigator it is pushed on. The static builder has only the
/// navigator's context, so a restored popover points at a `GlassAnchor.rect`
/// passed in its arguments, as the widget it pointed at is gone, and it
/// adapts by the size classes at [context]. Pushed by
/// `Navigator.restorablePush` it closes only on a scroll by a finger beside it:
/// what it was shown from [showPresentation] alone tells a route.
///
/// See also:
///
///  * [showGlassPopover], which pushes it.
///  * [glassSheetRoute], the route of a sheet.
PresentationRoute<T> glassPopoverRoute<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  required GlassAnchor anchor,
  GlassPopoverAdaptation adaptation = const GlassPopoverAdaptation(),
  Set<GlassPopoverArrowDirection> permittedArrowDirections =
      GlassPopoverArrowDirection.any,
  bool canOverlapAnchor = false,
  GlassPopoverStyle? style,
  String? semanticLabel,
  bool modal = true,
  bool takesFocus = true,
  bool isDismissible = true,
  VoidCallback? onDismissAttempt,
  VoidCallback? onDismissed,
  RouteSettings? routeSettings,
}) {
  if (adaptation.adaptsTo(GlassEnvironment.of(context)) ==
      GlassPopoverAdaptsTo.sheet) {
    return adaptedSheetRoute<T>(
      context: context,
      builder: builder,
      styleOf: (context) {
        final look = GlassTheme.givenStyle(context, style);
        return GlassSheetStyle(
          textStyle: look?.textStyle,
          backgroundColor: look?.backgroundColor,
          dimmingColor: look?.dimmingColor,
        );
      },
      semanticLabel: semanticLabel,
      isDismissible: isDismissible,
      onDismissAttempt: onDismissAttempt,
      onDismissed: onDismissed,
      routeSettings: routeSettings,
    );
  }
  return popoverRoute(
    context: context,
    builder: builder,
    anchor: anchor,
    permittedArrowDirections: permittedArrowDirections,
    canOverlapAnchor: canOverlapAnchor,
    style: style,
    semanticLabel: semanticLabel,
    modal: modal,
    takesFocus: takesFocus,
    isDismissible: isDismissible,
    onDismissAttempt: onDismissAttempt,
    onDismissed: onDismissed,
    routeSettings: routeSettings,
  );
}

/// The route of a popover in every window, whose parameters are
/// [glassPopoverRoute]'s, but for the [safeArea] it keeps clear, over the
/// keyboard, worked out of the window's: that one itself by default.
@internal
PresentationRoute<T> popoverRoute<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  required GlassAnchor anchor,
  EdgeInsets Function(EdgeInsets window)? safeArea,
  Set<GlassPopoverArrowDirection> permittedArrowDirections =
      GlassPopoverArrowDirection.any,
  bool canOverlapAnchor = false,
  GlassPopoverStyle? style,
  String? semanticLabel,
  bool modal = true,
  bool takesFocus = true,
  bool isDismissible = true,
  VoidCallback? onDismissAttempt,
  VoidCallback? onDismissed,
  RouteSettings? routeSettings,
}) {
  assert(
    takesFocus || !modal,
    'A popover that holds the page takes the focus: with takesFocus false '
    'pass modal: false.',
  );
  final opening = anchorLaidOut(anchor, caller: 'showGlassPopover');
  final given = GlassTheme.givenStyle(context, style);
  final dimmingColor = given?.dimmingColor;
  final direction = Directionality.of(context);
  return PresentationRoute(
    settings: routeSettings,
    presentation: Presentation<T, PopoverMotion>(
      motion: (environment) =>
          popoverMotionOf(given?.motion, direction, environment.clock),
      builder: (context, motion) => GlassPresentationBoundary(
        level: GlassInterfaceLevel.elevated,
        child: _PopoverView(
          motion: motion,
          anchor: opening,
          safeArea: safeArea,
          permitted: permittedArrowDirections,
          canOverlapSource: canOverlapAnchor,
          takesFocus: takesFocus,
          style: style,
          builder: builder,
        ),
      ),
      dim: dimmingColor == null ? null : (motion) => motion.opacity,
      dimBuilder: dimmingColor == null
          ? null
          : (context) => ColoredBox(
              color: GlassDynamicColor.resolve(dimmingColor, context),
            ),
      dismiss: isDismissible
          ? DismissPolicy.all
          : const DismissPolicy({DismissTrigger.back}),
      semanticLabel: semanticLabel,
      semanticsRole: SemanticsRole.dialog,
      barrierLabelOf: isDismissible
          ? (context) => GlassLocalizations.of(context).popoverDismissLabel
          : null,
      modal: modal ? null : (_) => false,
      takesFocus: takesFocus,
      onDismissAttempt: onDismissAttempt == null
          ? null
          : (_) => onDismissAttempt(),
      onDismissed: onDismissed == null ? null : (_) => onDismissed(),
      dismissesOnScroll: isDismissible && modal,
      dismissesOnOutsideTap: modal,
    ),
  );
}

/// The motion of a popover on [clock]: the measured one, with what [style]
/// gives in its place, across the screen as [direction] reads.
@internal
PopoverMotion popoverMotionOf(
  GlassPresentationMotionStyle? style,
  TextDirection direction,
  MotionClock clock,
) => PopoverMotion(
  openAnimation: style?.open ?? PopoverTuning.presentSpring,
  leaveAnimation: style?.close ?? PopoverTuning.dismissSpring,
  look: switch (style?.transition) {
    final transition? => (progress) => transition.wornAt(
      progress,
      direction: direction,
    ),
    null => null,
  },
  clock: clock,
);

/// [anchor] with where it is as [caller] shows what points at it; throws
/// where it is not laid out: its widget is gone or has no size yet.
@internal
GlassAnchor anchorLaidOut(GlassAnchor anchor, {required String caller}) =>
    anchor.opening ??
    (throw FlutterError(
      'The anchor of $caller is not laid out: $anchor is gone or has no '
      'size yet.',
    ));

/// What a popover presents as where its presenter's window is compact.
///
/// See also:
///
///  * [GlassPopoverAdaptation], which picks one per axis.
enum GlassPopoverAdaptsTo() {
  /// The popover itself.
  popover,

  /// A sheet at its large detent, with the popover's content and dismissal
  /// options.
  sheet,
}

/// How a popover adapts where its presenter's window is compact, per axis.
///
/// UIKit: the presentation controller's `adaptivePresentationStyle(for:)`.
/// SwiftUI: `presentationCompactAdaptation(horizontal:vertical:)`.
///
/// Where the window is compact across ([GlassEnvironment.isRegularWidth]
/// false) [compactWidth] decides, and where it is compact in height
/// ([GlassEnvironment.isRegularHeight] false) [compactHeight] does; where
/// both are compact, as a phone of most sizes in landscape is, the popover
/// presents as a sheet if either asks for one, and where neither is it stays a
/// popover.
@immutable
final class const GlassPopoverAdaptation({
  /// What the popover presents as where the window is compact across: a
  /// sheet by default, as UIKit adapts a popover on a phone in portrait.
  final GlassPopoverAdaptsTo compactWidth = GlassPopoverAdaptsTo.sheet,

  /// What the popover presents as where the window is compact in height: a
  /// sheet by default, over the whole window, as UIKit adapts a popover on a
  /// phone in landscape that is regular across.
  final GlassPopoverAdaptsTo compactHeight = GlassPopoverAdaptsTo.sheet,
}) {
  /// Adapts to [compactWidth] and [compactHeight].
  this;

  /// Adapts to nothing: the popover presents as itself in every window.
  static const none = GlassPopoverAdaptation(
    compactWidth: GlassPopoverAdaptsTo.popover,
    compactHeight: GlassPopoverAdaptsTo.popover,
  );

  /// What a popover presents as in [environment].
  GlassPopoverAdaptsTo adaptsTo(GlassEnvironment environment) {
    final width = environment.isRegularWidth ? null : compactWidth;
    final height = environment.isRegularHeight ? null : compactHeight;
    return width == GlassPopoverAdaptsTo.sheet ||
            height == GlassPopoverAdaptsTo.sheet
        ? GlassPopoverAdaptsTo.sheet
        : GlassPopoverAdaptsTo.popover;
  }

  @override
  bool operator ==(Object other) =>
      other is GlassPopoverAdaptation &&
      other.compactWidth == compactWidth &&
      other.compactHeight == compactHeight;

  @override
  int get hashCode => Object.hash(compactWidth, compactHeight);

  @override
  String toString() =>
      'GlassPopoverAdaptation(compactWidth: ${compactWidth.name}, '
      'compactHeight: ${compactHeight.name})';
}

class const _PopoverView({
  required final PopoverMotion motion,
  required final GlassAnchor anchor,
  required final EdgeInsets Function(EdgeInsets window)? safeArea,
  required final Set<GlassPopoverArrowDirection> permitted,
  required final bool canOverlapSource,
  required final bool takesFocus,
  required final GlassPopoverStyle? style,
  required final WidgetBuilder builder,
}) extends StatefulWidget {
  @override
  State<_PopoverView> createState() => _PopoverViewState();
}

class _PopoverViewState() extends State<_PopoverView> {
  late final MotionSelection<double> _progress = widget.motion.select(
    (m) => m.opacity,
  );
  late final MotionSelection<double> _opacity = widget.motion.select(
    (m) => m.pose.opacity,
  );

  @override
  Widget build(BuildContext context) {
    final look = GlassTheme.resolveStyle(
      context,
      widget.style,
      const GlassPopoverStyle(),
    );
    final media = MediaQuery.of(context);
    final popover = RawGlassPopover(
      anchor: widget.anchor,
      motion: widget.motion,
      permittedArrowDirections: widget.permitted,
      canOverlapAnchor: widget.canOverlapSource,
      margin:
          look.margin?.resolve(Directionality.of(context)) ?? EdgeInsets.zero,
      backgroundBuilder: (context, details) =>
          look.backgroundBuilder?.call(context, details) ??
          GlassPopoverBackground(details: details, color: look.backgroundColor),
      child: MotionTransition(
        opacity: _opacity,
        child: GlassMaterialScope(
          glass: const AlwaysStoppedAnimation(1),
          child: GlassLookText(
            style: look.textStyle,
            child: GlassKeyboardInsets(
              data: media.removePadding(
                removeLeft: true,
                removeTop: true,
                removeRight: true,
                removeBottom: true,
              ),
              height: 0,
              restHeight: 0,
              child: NavigationBarWindow(
                size: BarRoom.presentedSizeOf(context),
                child: GlassEnvironmentOverride(
                  windowControls: GlassWindowControls.none,
                  barColumn: GlassBarColumn.none,
                  occlusions: const [],
                  child: Builder(builder: widget.builder),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final placed = switch (widget.safeArea) {
      final safeArea? => MediaQuery(
        data: media.copyWith(padding: safeArea(media.padding)),
        child: popover,
      ),
      null => popover,
    };
    // Where the user types on, the page is not set back: its accent would turn
    // grey with every name to complete.
    return widget.takesFocus
        ? GlassTintDimming(progress: _progress, child: placed)
        : placed;
  }
}

/// A glass popover's background, the default one and a part a
/// [GlassPopoverStyle.backgroundBuilder] may keep: glass in the outline of the
/// content and its arrow, tinted [color].
///
/// See also:
///
///  * [GlassPopoverDetails], what it draws.
///  * [GlassPopoverStyle.backgroundColor], its tint.
class const GlassPopoverBackground({
  /// The popover's shape and presence.
  required final GlassPopoverDetails details,

  /// The tint of the glass, or null for untinted glass.
  final Color? color,
  super.key,
}) extends StatefulWidget {
  /// Creates the default background for [details].
  this;

  @override
  State<GlassPopoverBackground> createState() => _GlassPopoverBackgroundState();
}

class _GlassPopoverBackgroundState() extends State<GlassPopoverBackground> {
  late MotionSelection<GlassFrame> _frame = _frameNow();

  @override
  void didUpdateWidget(GlassPopoverBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A selection hears only the motions it reads, never a new shape: a new
    // selection is what makes the glass take the shape in this frame. The
    // old one, which the glass stops following, tracks nothing and needs no
    // dispose.
    if (oldWidget.details.shape != widget.details.shape ||
        !identical(oldWidget.details.opacity, widget.details.opacity)) {
      _frame = _frameNow();
    }
  }

  MotionSelection<GlassFrame> _frameNow() {
    final opacity = widget.details.opacity;
    final outline = widget.details.shape.outline;
    return MotionSelection(
      () => GlassFrame(
        shape: const LiquidRoundedSuperellipse(
          radius: PopoverTuning.cornerRadius,
        ),
        opacity: opacity.value,
        outline: outline,
      ),
      clock: opacity.clock,
    );
  }

  @override
  Widget build(BuildContext context) => GlassSurface.live(
    role: GlassRole.panel,
    glass: switch (widget.color) {
      final tint? => Glass.regular(
        tint: GlassDynamicColor.resolve(tint, context),
      ),
      null => const Glass.regular(),
    },
    frame: _frame,
    child: const SizedBox.expand(),
  );
}
