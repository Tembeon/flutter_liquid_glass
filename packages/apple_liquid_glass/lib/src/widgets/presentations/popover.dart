import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/sheet.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

part 'package:apple_liquid_glass/src/widgets/presentations/popover.style.g.dart';

/// The corner radius of a popover's content.
///
/// From UIKit's code, and measured on an action sheet presented from a source
/// view on iOS 27 (popover passport, "Shape").
@internal
const double popoverCornerRadius = 34;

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
class GlassPopoverStyle extends GlassStyle<GlassPopoverStyle>
    with _$GlassPopoverStyle {
  /// Creates a style.
  const GlassPopoverStyle({this.textStyle, this.backgroundColor, this.margin});

  /// The theme's [GlassPopoverStyle] at [context], or null without one: the
  /// look between a widget's own style and its defaults.
  static GlassPopoverStyle? maybeOf(BuildContext context) =>
      GlassTheme.styleOf<GlassPopoverStyle>(context);

  /// The default text of the content, over 17 points in label.
  ///
  /// Measured on the iOS 27.2 simulator: 17 points is iOS's body size
  /// (typography passport, "Text styles and Dynamic Type").
  final TextStyle? textStyle;

  /// The tint of the popover's glass, or null for clear glass
  /// (`popoverPresentationController.backgroundColor`); on a phone, where
  /// the popover presents as a sheet, the sheet's background.
  final Color? backgroundColor;

  /// How much further in from the screen's sides the popover keeps, past the 10
  /// points it always keeps and the safe area, as UIKit's
  /// `popoverLayoutMargins` does; none by default.
  ///
  /// A popover that adapts to a sheet takes none: the sheet spans the screen.
  ///
  /// From UIKit's code: the 10 points (popover passport, "Sizes").
  final EdgeInsets? margin;
}

/// Shows [builder]'s content in an iOS 27 popover next to its source and
/// completes with the result it is closed with.
///
/// UIKit: a view controller presented with `.popover`. SwiftUI: `popover`.
/// Flutter: none.
///
/// The source is [anchor], a context inside the widget the popover points at,
/// which must be laid out, or [anchorRect] in global coordinates. The content
/// takes its own size, at most 1024 points and the screen less 10 points a
/// side; along a side where it takes all the room it is offered, however much,
/// as a list does, it has no size of its own and takes UIKit's default instead,
/// 320 points across and 480 down, within the screen. The popover places it
/// above, below, after or before the source as UIKit does and joins an arrow to
/// it, glass and arrow one body, 10 points from the screen's sides and up to
/// the safe area above and below. Where no side holds it, it goes where it
/// keeps most of itself and is squeezed into the room beside or below the
/// source, or with `canOverlapAnchor` keeps its size and covers the source
/// (UIKit `canOverlapSourceViewRect`, false by default; [placePopover]). It
/// grows out of the arrow's tip on a spring of response 0.345 and shrinks back
/// into it on one of 0.373; under Reduce Motion it only fades. A tap outside,
/// Escape, Back (Android's predictive back shrinking it with the gesture) and a
/// screen reader's dismiss close it, and so does a scroll of what it was shown
/// from. Screen readers hear a dialog, named by [semanticLabel] when given, and
/// find the dimming as [GlassLocalizations.popoverDismissLabel].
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
/// the popover up, which Escape, Back, a scroll or `Navigator.pop` then
/// close. [GlassPopoverStyle.margin] keeps it further in from the screen's
/// sides. A popover that adapts to a sheet takes neither: the sheet is
/// modal and spans the screen.
///
/// Where the window is compact across ([GlassEnvironment.horizontalSizeClass]:
/// a phone in portrait, a narrow window on a tablet) the popover presents as
/// a sheet at its large detent, as UIKit adapts one in a horizontally compact
/// environment, unless [adaptsToSheet] is false; the sheet takes the
/// popover's dismissal options. A window regular across keeps the popover,
/// a phone's in landscape included where it is regular across (the Plus and
/// Pro Max). `routeSettings` names the route, the sheet's too, as
/// `showDialog`'s does. [glassPopoverRoute] is the route it pushes.
///
/// The size class is the one at [context], the presenter's, as UIKit adapts
/// a popover by its presenter's traits: shown from a split view's column
/// narrower than [GlassEnvironment.regularWidthFrom], or from a form sheet,
/// whose content is compact across, the popover adapts too.
///
/// Fidelity. From UIKit's code: the default size, the 1024 point cap and the 10
/// point margins (popover passport, "Sizes"); at runtime UIKit takes its larger
/// default, 375 by 667, only in a window at least 1024 tall, so an iPhone
/// always takes 320 by 480. From UIKit's code, replayed on an iPhone 16 Pro:
/// the springs (alerts passport, "Action sheet popover"). Measured on an iPhone
/// in portrait: a popover adapts there (presentation passport, "Popover on
/// iPhone"). NEAR: that the horizontal size class alone decides, so a phone
/// regular across and compact in height keeps the popover, is UIKit's
/// documented adaptation, not measured, and so is the adaptation of a popover
/// shown from a compact column or a form sheet in a regular window.
///
/// See also:
///
///  * [glassPopoverRoute], the route it pushes.
///  * [showGlassSheet], what it adapts to in a compact window.
///  * `GlassMenuAnchor`, a menu on a control.
Future<T?> showGlassPopover<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  BuildContext? anchor,
  Rect? anchorRect,
  bool adaptsToSheet = true,
  Set<PopoverArrowDirection> permittedArrowDirections =
      PopoverArrowDirection.any,
  bool canOverlapAnchor = false,
  GlassPopoverStyle? style,
  String? semanticLabel,
  bool modal = true,
  bool isDismissible = true,
  VoidCallback? onDismissAttempt,
  VoidCallback? onDismissed,
  RouteSettings? routeSettings,
  PresentationLevel level = PresentationLevel.window,
}) => showPresentation(
  context,
  glassPopoverRoute<T>(
    context,
    builder: builder,
    anchor: anchor,
    anchorRect: anchorRect,
    adaptsToSheet: adaptsToSheet,
    permittedArrowDirections: permittedArrowDirections,
    canOverlapAnchor: canOverlapAnchor,
    style: style,
    semanticLabel: semanticLabel,
    modal: modal,
    isDismissible: isDismissible,
    onDismissAttempt: onDismissAttempt,
    onDismissed: onDismissed,
    routeSettings: routeSettings,
  ),
  level: level,
);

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
///     context,
///     anchorRect: Rect.fromLTWH(left, top, width, height),
///     builder: (context) => const Info(),
///   );
/// }
///
/// final box = context.findRenderObject()! as RenderBox;
/// final rect = box.localToGlobal(Offset.zero) & box.size;
/// Navigator.restorablePush(
///   context,
///   _info,
///   arguments: [rect.left, rect.top, rect.width, rect.height],
/// );
/// ```
///
/// Its parameters are [showGlassPopover]'s, and the popover is presented
/// from the navigator it is pushed on. The static builder has only the
/// navigator's context, so a restored popover points at an [anchorRect]
/// passed in its arguments rather than at an [anchor], and it adapts to a
/// sheet by the size class at [context]. Pushed by `Navigator.restorablePush`
/// it does not close on a scroll of what it was shown from, which only
/// [showPresentation] tells a route.
///
/// See also:
///
///  * [showGlassPopover], which pushes it.
///  * [glassSheetRoute], the route of a sheet.
PresentationRoute<T> glassPopoverRoute<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  BuildContext? anchor,
  Rect? anchorRect,
  bool adaptsToSheet = true,
  Set<PopoverArrowDirection> permittedArrowDirections =
      PopoverArrowDirection.any,
  bool canOverlapAnchor = false,
  GlassPopoverStyle? style,
  String? semanticLabel,
  bool modal = true,
  bool isDismissible = true,
  VoidCallback? onDismissAttempt,
  VoidCallback? onDismissed,
  RouteSettings? routeSettings,
}) {
  if (adaptsToSheet && !GlassEnvironment.of(context).isRegularWidth) {
    final look = (style ?? const GlassPopoverStyle()).merge(
      GlassPopoverStyle.maybeOf(context),
    );
    return glassSheetRoute<T>(
      context,
      builder: builder,
      style: GlassSheetStyle(
        textStyle: look.textStyle,
        backgroundColor: look.backgroundColor,
      ),
      semanticLabel: semanticLabel,
      isDismissible: isDismissible,
      onDismissAttempt: onDismissAttempt,
      onDismissed: onDismissed,
      routeSettings: routeSettings,
    );
  }
  final source = popoverSource(
    anchor: anchor,
    anchorRect: anchorRect,
    caller: 'showGlassPopover',
  );
  return PresentationRoute(
    settings: routeSettings,
    presentation: Presentation<T, PopoverMotion>(
      motion: (environment) => PopoverMotion(clock: environment.clock),
      builder: (context, motion) => GlassTheme.unoccluded(
        child: _PopoverView(
          motion: motion,
          source: source,
          permitted: permittedArrowDirections,
          canOverlapSource: canOverlapAnchor,
          style: style,
          builder: builder,
        ),
      ),
      dismiss: isDismissible
          ? DismissPolicy.all
          : const DismissPolicy({DismissTrigger.back}),
      semanticsLabel: semanticLabel,
      semanticsRole: SemanticsRole.dialog,
      barrierLabel: isDismissible
          ? GlassLocalizations.of(context).popoverDismissLabel
          : null,
      modal: modal ? null : (_) => false,
      onVeto: onDismissAttempt == null ? null : (_) => onDismissAttempt(),
      onDismissed: onDismissed == null ? null : (_) => onDismissed(),
      dismissesOnScroll: isDismissible,
      dismissesOnOutsideTap: modal,
    ),
  );
}

/// The rect in global coordinates of [anchor], or [anchorRect] when given.
@internal
Rect popoverSource({
  required BuildContext? anchor,
  required Rect? anchorRect,
  required String caller,
}) {
  if (anchorRect != null) return anchorRect;
  if (anchor == null) {
    throw FlutterError('$caller needs an anchor or an anchorRect.');
  }
  if (!anchor.mounted) {
    throw FlutterError('The anchor of $caller is no longer mounted.');
  }
  final box = anchor.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) {
    throw FlutterError('The anchor of $caller must be laid out.');
  }
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

class _PopoverView extends StatefulWidget {
  const _PopoverView({
    required this.motion,
    required this.source,
    required this.permitted,
    required this.canOverlapSource,
    required this.style,
    required this.builder,
  });

  final PopoverMotion motion;
  final Rect source;
  final Set<PopoverArrowDirection> permitted;
  final bool canOverlapSource;
  final GlassPopoverStyle? style;
  final WidgetBuilder builder;

  @override
  State<_PopoverView> createState() => _PopoverViewState();
}

class _PopoverViewState extends State<_PopoverView> {
  late final MotionSelection<double> _scale = widget.motion.select(
    (m) => m.pose.scale,
  );
  late final MotionSelection<double> _opacity = widget.motion.select(
    (m) => m.opacity,
  );

  // The tint of the window under the popover is grey while it is up.
  VoidCallback? _unocclude;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _unocclude ??= GlassTheme.occlude(context, _opacity);
  }

  @override
  void dispose() {
    _unocclude?.call();
    super.dispose();
  }

  TextStyle _textStyle(Color label, BuildContext context) {
    final look = (widget.style ?? const GlassPopoverStyle()).merge(
      GlassPopoverStyle.maybeOf(context),
    );
    final text = TextStyle(fontSize: 17, color: label).merge(look.textStyle);
    return text.copyWith(
      color: GlassDynamicColor.resolve(text.color!, context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final window = MediaQuery.sizeOf(context);
    final label = GlassTheme.labelColorOf(context);
    final look = (widget.style ?? const GlassPopoverStyle()).merge(
      GlassPopoverStyle.maybeOf(context),
    );
    final margin = look.margin ?? EdgeInsets.zero;
    return PopoverLayout(
      source: widget.source,
      permitted: widget.permitted,
      canOverlapSource: widget.canOverlapSource,
      tint: look.backgroundColor,
      scale: _scale,
      opacity: _opacity,
      maxWidth: window.width - 2 * PopoverMotion.margin - margin.horizontal,
      defaultContentSize: PopoverMotion.defaultContentSize,
      padding:
          GlassMediaQueryData.overlayPaddingOf(
            context,
            anchorPoint: widget.source.center,
          ) +
          margin,
      direction: Directionality.of(context),
      card: MotionTransition(
        opacity: _opacity,
        child: ClipRSuperellipse(
          borderRadius: BorderRadius.circular(popoverCornerRadius),
          child: DefaultTextStyle(
            style: GlassTextScale.of(context)
                .resolve(_textStyle(label, context)),
            child: NavigationBarWindow(
              size: BarRoom.presentedSizeOf(context),
              child: GlassEnvironmentOverride(
                windowControls: GlassWindowControls.none,
                barColumn: GlassBarColumn.none,
                occlusions: const [],
                child: GlassOwnBars(child: Builder(builder: widget.builder)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lays out a popover: its card at its own size within [maxWidth], or at
/// [defaultContentSize] along a side where it has none, the placement from
/// it ([placePopover]) next to [source], the card again at the placement's
/// size where that squeezes it, and the glass at the placement's shape;
/// both paint scaled by [scale] about the arrow's tip, and nothing paints
/// or takes touches while [opacity] is 0.
@internal
class PopoverLayout extends MultiChildRenderObjectWidget {
  /// Creates the layout of a popover pointing at [source], in global
  /// coordinates.
  PopoverLayout({
    required this.source,
    required this.scale,
    required this.opacity,
    required this.maxWidth,
    required this.padding,
    required this.direction,
    required Widget card,
    this.defaultContentSize,
    this.permitted = PopoverArrowDirection.any,
    this.canOverlapSource = false,
    Color? tint,
    super.key,
  }) : super(
         children: [
           LayoutBuilder(
             builder: (context, box) => _PopoverGlass(
               shape: (box as _PopoverConstraints).shape,
               opacity: opacity,
               tint: tint,
             ),
           ),
           card,
         ],
       );

  /// The rect the popover points at, in global coordinates.
  final Rect source;

  /// The popover's scale about its arrow's tip.
  final ValueListenable<double> scale;

  /// The opacity the popover's glass paints at; at 0 the popover neither
  /// paints nor takes touches.
  final MotionSelection<double> opacity;

  /// The widest the card may be.
  final double maxWidth;

  /// The size of a card along a side where it takes all the room it is
  /// offered, however much; a card of its own size there keeps it, at most
  /// [PopoverMotion.maxContentExtent]. Null lays the card out within the
  /// room alone.
  final Size? defaultContentSize;

  /// The insets the popover stays inside: the safe area and the keyboard.
  final EdgeInsets padding;

  /// The direction that orders the sides the popover tries.
  final TextDirection direction;

  /// The sides of its source the popover may sit on.
  final Set<PopoverArrowDirection> permitted;

  /// Whether a popover no side holds keeps its size over its source rather
  /// than being squeezed beside or below it.
  final bool canOverlapSource;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPopover(
    source: source,
    scale: scale,
    opacity: opacity,
    maxWidth: maxWidth,
    defaultContentSize: defaultContentSize,
    padding: padding,
    direction: direction,
    permitted: permitted,
    canOverlapSource: canOverlapSource,
    following: followsMotion(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderPopover)
      ..update(
        source: source,
        maxWidth: maxWidth,
        defaultContentSize: defaultContentSize,
        padding: padding,
        direction: direction,
        permitted: permitted,
        canOverlapSource: canOverlapSource,
      )
      ..following = followsMotion(context);
  }
}

/// The glass of a popover: its content box and arrow as one outline.
class _PopoverGlass extends StatefulWidget {
  const _PopoverGlass({
    required this.shape,
    required this.opacity,
    required this.tint,
  });

  final Color? tint;

  final PopoverShape shape;
  final MotionSelection<double> opacity;

  @override
  State<_PopoverGlass> createState() => _PopoverGlassState();
}

class _PopoverGlassState extends State<_PopoverGlass> {
  late MotionSelection<GlassFrame> _frame = _frameNow();

  @override
  void didUpdateWidget(_PopoverGlass oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A selection hears only the motions it reads, never a new shape: a new
    // selection is what makes the glass take the shape in this frame. The
    // old one, which the glass stops following, tracks nothing and needs no
    // dispose.
    if (oldWidget.shape != widget.shape) {
      _frame = _frameNow();
    }
  }

  MotionSelection<GlassFrame> _frameNow() {
    final opacity = widget.opacity;
    final outline = widget.shape.outline;
    return MotionSelection(
      () => GlassFrame(
        shape: const LiquidRoundedSuperellipse(
          radius: popoverCornerRadius,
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
    glass: switch (widget.tint) {
      final tint? => Glass.regular(
        tint: GlassDynamicColor.resolve(tint, context),
      ),
      null => const Glass.regular(),
    },
    frame: _frame,
    child: const SizedBox.expand(),
  );
}

class _PopoverConstraints extends BoxConstraints {
  _PopoverConstraints(this.shape) : super.tight(shape.bounds.size);

  final PopoverShape shape;

  @override
  bool operator ==(Object other) =>
      other is _PopoverConstraints &&
      other.shape.content == shape.content &&
      other.shape.direction == shape.direction &&
      other.shape.arrowCenter == shape.arrowCenter;

  @override
  int get hashCode =>
      Object.hash(shape.content, shape.direction, shape.arrowCenter);
}

class _PopoverParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderPopover extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PopoverParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PopoverParentData>,
        MotionResolveHost,
        RenderMotionFollowMixin {
  _RenderPopover({
    required this._source,
    required this.scale,
    required this.opacity,
    required this._maxWidth,
    required this._defaultContentSize,
    required this._padding,
    required this._direction,
    required this._permitted,
    required this._canOverlapSource,
    required bool following,
  }) {
    this.following = following;
    motionFollow.hear([(scale, markNeedsPaint), (opacity, markNeedsPaint)]);
  }

  // The view's own selections, which live as long as the view.
  final ValueListenable<double> scale;
  final ValueListenable<double> opacity;

  Rect _source;
  double _maxWidth;
  Size? _defaultContentSize;
  EdgeInsets _padding;
  TextDirection _direction;
  Set<PopoverArrowDirection> _permitted;
  bool _canOverlapSource;

  void update({
    required Rect source,
    required double maxWidth,
    required Size? defaultContentSize,
    required EdgeInsets padding,
    required TextDirection direction,
    required Set<PopoverArrowDirection> permitted,
    required bool canOverlapSource,
  }) {
    if (source == _source &&
        maxWidth == _maxWidth &&
        defaultContentSize == _defaultContentSize &&
        padding == _padding &&
        direction == _direction &&
        setEquals(permitted, _permitted) &&
        canOverlapSource == _canOverlapSource) {
      return;
    }
    _source = source;
    _maxWidth = maxWidth;
    _defaultContentSize = defaultContentSize;
    _padding = padding;
    _direction = direction;
    _permitted = permitted;
    _canOverlapSource = canOverlapSource;
    markNeedsLayout();
  }

  PopoverPlacement? _placement;

  // Where the frame's resolve phase found the popover's box, which layout
  // places the popover by: no box's position can be read during layout.
  Offset _seen = Offset.zero;
  Offset _laidOutAt = Offset.zero;
  final _glassLayer = LayerHandle<TransformLayer>();
  final _cardLayer = LayerHandle<TransformLayer>();

  RenderBox get _glass => firstChild!;
  RenderBox get _card => lastChild!;

  bool get _shown => opacity.value > 0 && _placement != null;

  // Every frame of the motion repaints the popover alone.
  @override
  bool get isRepaintBoundary => true;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PopoverParentData) {
      child.parentData = _PopoverParentData();
    }
  }

  @override
  void dispose() {
    _glassLayer.layer = null;
    _cardLayer.layer = null;
    super.dispose();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    final room = Size(
      math.max(0, _maxWidth),
      math.max(0, size.height - _padding.vertical),
    );
    if (_defaultContentSize case final fallback?) {
      // Offered twice the cap, content that takes all of it along a side
      // has no size of its own there.
      const offer = 2 * PopoverMotion.maxContentExtent;
      _card.layout(
        BoxConstraints.loose(const Size.square(offer)),
        parentUsesSize: true,
      );
      final own = _card.size;
      double fit(double own, double room, double fallback) =>
          own >= offer - precisionErrorTolerance
          ? math.min(fallback, room)
          : math.min(room, PopoverMotion.maxContentExtent);
      _card.layout(
        BoxConstraints.loose(
          Size(
            fit(own.width, room.width, fallback.width),
            fit(own.height, room.height, fallback.height),
          ),
        ),
        parentUsesSize: true,
      );
    } else {
      _card.layout(BoxConstraints.loose(room), parentUsesSize: true);
    }
    _laidOutAt = _seen;
    final placement = _placement = placePopover(
      size: _card.size,
      source: _source.shift(-_laidOutAt),
      screen: size,
      padding: _padding,
      textDirection: _direction,
      permitted: _permitted,
      canOverlapSource: _canOverlapSource,
    );
    if (placement.content.size != _card.size) {
      _card.layout(BoxConstraints.tight(placement.content.size));
    }
    final bounds = placement.bounds;
    final vertical =
        placement.arrowDirection == PopoverArrowDirection.down ||
        placement.arrowDirection == PopoverArrowDirection.up;
    _glass.layout(
      _PopoverConstraints(
        PopoverShape(
          content: placement.content.shift(-bounds.topLeft),
          direction: placement.arrowDirection,
          arrowCenter:
              placement.arrowCenter - (vertical ? bounds.left : bounds.top),
          cornerRadius: popoverCornerRadius,
        ),
      ),
    );
  }

  Matrix4 _around(Offset at) {
    final anchor = _placement!.anchor;
    final s = scale.value;
    final m = Matrix4.translationValues(anchor.dx, anchor.dy, 0);
    m.multiply(Matrix4.diagonal3Values(s, s, 1));
    m.multiply(
      Matrix4.translationValues(at.dx - anchor.dx, at.dy - anchor.dy, 0),
    );
    return m;
  }

  Matrix4 _transformOf(RenderBox child) => _around(
    identical(child, _glass)
        ? _placement!.bounds.topLeft
        : _placement!.content.topLeft,
  );

  // The box can move without laying the popover out: an overlay moved, a
  // nested navigator's page sliding.
  @override
  bool get resolvesEveryFrame => true;

  // Laid out for another position of its box, the popover lays out again
  // in the same frame, before it paints.
  @override
  void resolve() {
    final seen = localToGlobal(Offset.zero);
    if (seen == _laidOutAt) return;
    _seen = seen;
    markNeedsLayout();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_shown) {
      _glassLayer.layer = null;
      _cardLayer.layer = null;
      return;
    }
    _glassLayer.layer = context.pushTransform(
      needsCompositing,
      offset,
      _transformOf(_glass),
      (context, offset) => context.paintChild(_glass, offset),
      oldLayer: _glassLayer.layer,
    );
    _cardLayer.layer = context.pushTransform(
      needsCompositing,
      offset,
      _transformOf(_card),
      (context, offset) => context.paintChild(_card, offset),
      oldLayer: _cardLayer.layer,
    );
  }

  // The popover takes taps across its frame, the arrow's strip included,
  // as UIKit's popover view does; the card takes its own first.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (!_shown) return false;
    final hit = result.addWithPaintTransform(
      transform: _transformOf(_card),
      position: position,
      hitTest: (result, position) => _card.hitTest(result, position: position),
    );
    if (hit) return true;
    final toGlass = Matrix4.tryInvert(_transformOf(_glass));
    if (toGlass == null) return false;
    return (Offset.zero & _glass.size).contains(
      MatrixUtils.transformPoint(toGlass, position),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_placement == null) return;
    transform.multiply(_transformOf(child));
  }
}
