import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/foundation.dart'
    show GlassScrollIndicatorShade;

part 'package:apple_liquid_glass/src/widgets/controls/scroll_indicator.style.g.dart';

/// The look of a [GlassScrollIndicator]; a null field leaves it to the theme's
/// style, then iOS's.
///
/// In a theme it reaches the indicators of every page and text view:
///
/// ```dart
/// const GlassThemeData(
///   styles: [
///     GlassScrollIndicatorStyle(color: Color(0xB3FF6A3D), thickness: 5),
///   ],
/// )
/// ```
///
/// UIKit: `indicatorStyle`, which picks one of three colors. Flutter:
/// `ScrollbarThemeData`.
///
/// See also:
///
///  * [GlassScrollIndicator], which wears it.
///  * `GlassContentScroll.showsIndicators`, which leaves the indicators out.
@immutable
final class const GlassScrollIndicatorStyle({
  /// The indicator, its alpha included; by default iOS's black at 0.35, white
  /// at 0.5 in dark, or what [GlassScrollIndicator.shade] and
  /// [GlassScrollIndicator.luma] say.
  ///
  /// In the indicator's own style it wins over [GlassScrollIndicator.shade] and
  /// [GlassScrollIndicator.luma]; an indicator given one of those keeps it
  /// under a theme's color.
  final Color? color,

  /// How thick the indicator is at rest; 3 points by default
  /// ([ScrollIndicatorMotion.restingThickness]).
  final double? thickness,

  /// How thick it grows under a finger that holds it; 8 points by default
  /// ([ScrollIndicatorMotion.expandedThickness]), and no less than
  /// [thickness].
  final double? heldThickness,
}) extends GlassStyle<GlassScrollIndicatorStyle>
    with _$GlassScrollIndicatorStyle {
  /// Creates a style.
  this;
}

/// iOS 27's scroll indicator over the scroll view [child]: hidden at rest, it
/// fades in as the content scrolls and out a second after it stops, and a
/// finger held on it while it shows grabs it and scrubs the content.
///
/// UIKit: a `UIScrollView`'s indicator (`showsVerticalScrollIndicator`,
/// `flashScrollIndicators()`). SwiftUI: `scrollIndicators(_:)` and
/// `scrollIndicatorsFlash(trigger:)`. Flutter: `RawScrollbar`.
///
/// `GlassPageScaffold` puts one over each vertical scroll view it hosts, so
/// an app builds one itself only over a scroll view of its own. [controller]
/// is the scroll view's, attached to that one scroll view; the indicator
/// follows its position below build, so a frame of scroll repaints the
/// indicator and builds nothing, and a hidden indicator paints nothing.
///
/// The track keeps clear of the scroll view's adjusted [insets] and of the
/// display's [displayCorners] ([ScrollIndicatorMotion.thumbRect]). A press on
/// the indicator takes no touch unless the indicator shows whole and no fade
/// runs; then a press held [ScrollIndicatorMotion.grabDelay] widens it, and
/// once the finger moves it narrows again and the content follows, so the
/// indicator moves with the finger point for point. Let go while the finger
/// moves, the content goes on at the speed it had under it and slows down as
/// after a pan; let go still, it stays. Under a finger that holds it still the
/// indicator fades out when it was due to, and the first move shows it again at
/// once. Anywhere else a touch reaches the scroll view as if no indicator were
/// there.
///
/// A mouse that points at the edge the indicator runs along shows it, wide, for
/// as long as it stays, and drags it at once; the content stays where it is let
/// go.
///
/// Measured on the iOS 27.2 simulator (scroll API passport, "Scroll
/// indicators"); measured (scroll indicator passport). NEAR: the speed the
/// content goes on at, measured at one speed of the finger: 1128 points a
/// second let the content go at 5190. NEAR: an indicator whose finger stops in
/// the middle of a scrub shows until it lifts, not measured, as is all a mouse
/// does.
///
/// See also:
///
///  * [GlassScrollIndicatorStyle], its look.
///  * [ScrollIndicatorMotion], its geometry, fades and springs.
///  * `GlassContentScroll.showsIndicators`, which turns it off over a page's
///    scroll views.
class const GlassScrollIndicator({
  /// The controller of the scroll view the indicator shows over.
  required final ScrollController controller,

  /// The scroll view.
  required final Widget child,

  /// Scroll axis (`Axis.vertical` draws on the trailing edge;
  /// `Axis.horizontal` draws on the bottom edge).
  final Axis axis = Axis.vertical,

  /// The scroll view's adjusted insets, which the track keeps clear of: the
  /// bars over it and the home indicator.
  final EdgeInsets insets = EdgeInsets.zero,

  /// The corner radii of the display, which the track keeps clear of at the
  /// edge the indicator runs along; zero for a scroll view away from the
  /// display's corners.
  final BorderRadius displayCorners = BorderRadius.zero,

  /// Standard indicator shade when [luma] is null.
  final GlassScrollIndicatorShade shade = GlassScrollIndicatorShade.automatic,

  /// Optional backdrop luma (`0...1`); when non-null, drives UIKit's
  /// continuous luma-reactive color law instead of [shade].
  final ValueListenable<double>? luma,

  /// A value that flashes the indicator each time it changes, as SwiftUI's
  /// `scrollIndicatorsFlash(trigger:)` does: it fades in, shows for a moment
  /// and fades out, as UIKit's `flashScrollIndicators()` does, when the
  /// content does not fit.
  final ValueListenable<Object?>? flashTrigger,

  /// The look, over the theme's and iOS's.
  final GlassScrollIndicatorStyle? style,
  super.key,
}) extends StatefulWidget {
  /// Creates a scroll indicator over the scroll view [child] that
  /// [controller] scrolls.
  this;

  @override
  State<GlassScrollIndicator> createState() => _GlassScrollIndicatorState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<ScrollController>('controller', controller))
      ..add(EnumProperty<Axis>('axis', axis, defaultValue: Axis.vertical))
      ..add(
        DiagnosticsProperty<EdgeInsets>(
          'insets',
          insets,
          defaultValue: EdgeInsets.zero,
        ),
      )
      ..add(
        DiagnosticsProperty<BorderRadius>(
          'displayCorners',
          displayCorners,
          defaultValue: BorderRadius.zero,
        ),
      )
      ..add(
        EnumProperty<GlassScrollIndicatorShade>(
          'shade',
          shade,
          defaultValue: GlassScrollIndicatorShade.automatic,
        ),
      )
      ..add(
        DiagnosticsProperty<ValueListenable<double>>(
          'luma',
          luma,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<ValueListenable<Object?>>(
          'flashTrigger',
          flashTrigger,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassScrollIndicatorStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      );
  }
}

class _GlassScrollIndicatorState() extends State<GlassScrollIndicator> {
  late final ScrollIndicatorMotion _motion;
  late List<Interaction> _interactions = _grabAlong(widget.axis);
  Drag? _drag;
  ScrollPosition? _scrubs;
  double _ratio = 0;
  double _travel = 0;
  bool _byMouse = false;

  @override
  void initState() {
    super.initState();
    _motion = ScrollIndicatorMotion(clock: MotionClockScope.of(context));
  }

  @override
  void didUpdateWidget(GlassScrollIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.axis != widget.axis) _interactions = _grabAlong(widget.axis);
  }

  @override
  void dispose() {
    _dropDrag();
    super.dispose();
  }

  List<Interaction> _grabAlong(Axis axis) => [
    _Grab(
      _grabbableAt,
      LongPressInteraction(
        duration: ScrollIndicatorMotion.grabDelay,
        onStart: _held,
        onCommit: _let,
        onCancel: _let,
      ).sequenced(
        DragInteraction(
          axis: axis,
          slop: 0,
          onStart: _fingerStarted,
          onUpdate: _scrubbed,
          onEnd: _scrubEnded,
          onCancel: _scrubCancelled,
        ),
      ),
    ),
    _Point(
      axis: axis,
      trackHolds: (position) => _box?.trackHolds(position) ?? false,
      thumbHolds: (position) => _box?.thumbHolds(position) ?? false,
      onPointed: _pointed,
      onStart: (details) => _scrubStarted(details, byMouse: true),
      onUpdate: _scrubbed,
      onEnd: _scrubEnded,
      onCancel: _scrubCancelled,
    ),
  ];

  RenderGlassScrollIndicator? get _box =>
      context.findRenderObject() as RenderGlassScrollIndicator?;

  bool _grabbableAt(Offset position) => _box?.grabbableAt(position) ?? false;

  // A hold leaves the hide as it was due: the indicator fades under a still
  // finger, and the scrub's first move shows it again.
  void _held(double t) => _motion.setExpanded(t, expanded: true);

  void _let(double t) => _motion.setExpanded(t, expanded: false);

  void _pointed(double t, {required bool pointed}) {
    _motion.setPointed(t, pointed: pointed);
    final scrolls = _box?.position?.isScrollingNotifier.value ?? false;
    if (!pointed && !scrolls) _motion.hide(t);
  }

  void _fingerStarted(DragInteractionDetails details) {
    _motion
      ..show(details.time, animated: false)
      ..setExpanded(details.time, expanded: false);
    _scrubStarted(details, byMouse: false);
  }

  void _scrubStarted(DragInteractionDetails details, {required bool byMouse}) {
    final box = _box;
    final position = box?.position;
    if (box == null || position == null) return;
    _byMouse = byMouse;
    _ratio = box.scrubRatio;
    _travel = 0;
    _scrubs = position;
    _drag = position.drag(DragStartDetails(), _dragGone);
    _scrubbed(details);
  }

  void _scrubbed(DragInteractionDetails details) {
    final drag = _drag;
    final position = _scrubs;
    if (drag == null || position == null) return;
    var moved = (_along(details.translation) - _travel) * _ratio;
    if (_byMouse) {
      final reversed = axisDirectionIsReversed(position.axisDirection);
      final (before, after) = reversed
          ? (position.extentAfter, position.extentBefore)
          : (position.extentBefore, position.extentAfter);
      moved = moved.clamp(-before, after);
    }
    if (moved == 0) return;
    _travel += moved / _ratio;
    drag.update(
      DragUpdateDetails(
        globalPosition: Offset.zero,
        delta: _offsetOf(-moved),
        primaryDelta: -moved,
      ),
    );
  }

  // The content keeps the speed it had under the finger, and none under a
  // mouse, as under any scrollbar.
  void _scrubEnded(DragInteractionDetails details) {
    final velocity = _byMouse || details.heldStill
        ? 0.0
        : -_along(details.velocity) * _ratio;
    _drag?.end(
      DragEndDetails(
        velocity: Velocity(pixelsPerSecond: _offsetOf(velocity)),
        primaryVelocity: velocity,
      ),
    );
  }

  Offset _offsetOf(double along) => switch (widget.axis) {
    Axis.vertical => Offset(0, along),
    Axis.horizontal => Offset(along, 0),
  };

  double _along(Offset offset) => switch (widget.axis) {
    Axis.vertical => offset.dy,
    Axis.horizontal => offset.dx,
  };

  void _scrubCancelled(double t) => _dropDrag();

  // A page that goes while a finger scrubs takes its scroll view along, which
  // can no longer tell of the drag's end.
  void _dropDrag() {
    if (_scrubs?.context.notificationContext != null) _drag?.cancel();
  }

  void _dragGone() => _drag = null;

  // A shade or a luma given here is nearer than the theme's color.
  Color? _colorOf(BuildContext context) =>
      widget.style?.color ??
      (widget.luma != null ||
              widget.shade != GlassScrollIndicatorShade.automatic
          ? null
          : GlassTheme.styleOf<GlassScrollIndicatorStyle>(context)?.color);

  @override
  Widget build(BuildContext context) => _IndicatorBox(
    style: GlassTheme.givenStyle(context, widget.style),
    color: _colorOf(context),
    controller: widget.controller,
    motion: _motion,
    axis: widget.axis,
    insets: widget.insets,
    displayCorners: widget.displayCorners,
    shade: widget.shade,
    luma: widget.luma,
    flashTrigger: widget.flashTrigger,
    scrollable: context.findAncestorStateOfType<ScrollableState>(),
    child: InputRegion(interactions: _interactions, child: widget.child),
  );
}

final class _Grab(
  final bool Function(Offset position) _grabbable,
  final Interaction _hold,
) extends Interaction {
  this;

  @override
  Set<InputKind> get takes => const {InputKind.pointer};

  @override
  bool get dragged => _hold.dragged;

  @override
  bool accepts(PointerDownInput down) =>
      super.accepts(down) &&
      down.kind != PointerDeviceKind.mouse &&
      _grabbable(down.position);

  // From the touch on the indicator until the hold grabs it or fails.
  bool _undecided = false;

  @override
  bool get goesBeforeDrags => _undecided;

  @override
  InteractionUpdate handle(InteractionInput input) {
    if (input is PointerDownInput) {
      if (!accepts(input)) return InteractionUpdate.none;
      _undecided = true;
    }
    return _decided(_hold.handle(input));
  }

  @override
  double? get nextDue => _hold.nextDue;

  @override
  InteractionUpdate advance(double time) => _decided(_hold.advance(time));

  InteractionUpdate _decided(InteractionUpdate update) {
    if (update.claims || update.fails) _undecided = false;
    return update;
  }
}

/// A mouse on the indicator: it points at it and drags it from the first move
/// on, where a finger holds it first.
final class _Point({
  required super.axis,

  /// Whether the indicator runs along the edge a mouse at a position is at.
  required final bool Function(Offset position) trackHolds,

  /// Whether a mouse at a position is on the indicator.
  required final bool Function(Offset position) thumbHolds,
  required final void Function(double t, {required bool pointed}) onPointed,
  required super.onStart,
  required super.onUpdate,
  required super.onEnd,
  required super.onCancel,
}) extends DragInteraction {
  this : super(slop: 0, contendsWithControls: true, trackpadPans: false);

  bool _over = false;
  bool _points = false;

  // The press is the indicator's, whatever the mouse would do with what lies
  // under it, text it selects included.
  @override
  Set<Axis> get dragAxes => const {};

  @override
  bool accepts(PointerDownInput down) =>
      super.accepts(down) &&
      down.kind == PointerDeviceKind.mouse &&
      thumbHolds(down.position);

  @override
  InteractionUpdate handle(InteractionInput input) {
    final update = super.handle(input);
    if (input case PointerHoverInput(:final position, :final inside)) {
      _over = inside && trackHolds(position);
    }
    // A mouse that holds the indicator may leave it, and the scroll view.
    final points = _over || dragged;
    if (points != _points) {
      _points = points;
      onPointed(input.time, pointed: points);
    }
    return input is PointerDownInput && accepts(input)
        ? const InteractionUpdate(verdict: .recognized)
        : update;
  }
}

class const _IndicatorBox({
  required final GlassScrollIndicatorStyle? style,
  required final Color? color,
  required final ScrollController controller,
  required final ScrollIndicatorMotion motion,
  required final Axis axis,
  required final EdgeInsets insets,
  required final BorderRadius displayCorners,
  required final GlassScrollIndicatorShade shade,
  required final ValueListenable<double>? luma,
  required final ValueListenable<Object?>? flashTrigger,
  required final ScrollContext? scrollable,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderGlassScrollIndicator createRenderObject(BuildContext context) =>
      RenderGlassScrollIndicator(
          controller: controller,
          motion: motion,
          axis: axis,
          insets: insets,
          displayCorners: displayCorners,
          shade: shade,
          brightness: GlassTraits.of(context).brightness,
          textDirection: Directionality.of(context),
          luma: luma,
          flashTrigger: flashTrigger,
        )
        .._wear(style, GlassDynamicColor.maybeResolve(color, context))
        ..following = followsMotion(context)
        .._follow(scrollable);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderGlassScrollIndicator renderObject,
  ) {
    renderObject
      ..controller = controller
      ..motion = motion
      ..axis = axis
      ..insets = insets
      ..displayCorners = displayCorners
      ..shade = shade
      ..brightness = GlassTraits.of(context).brightness
      ..textDirection = Directionality.of(context)
      ..luma = luma
      ..flashTrigger = flashTrigger
      .._wear(style, GlassDynamicColor.maybeResolve(color, context))
      .._follow(scrollable)
      ..following = followsMotion(context);
  }
}

/// Render object for [GlassScrollIndicator]: the scroll view as its child,
/// the indicator painted over it.
///
/// It is never hit itself: a touch reaches the scroll view under it, and the
/// widget's input region takes the touches that grab the indicator.
class RenderGlassScrollIndicator({
  required var ScrollController _controller,
  required var ScrollIndicatorMotion _motion,
  required var Axis _axis,
  required var EdgeInsets _insets,
  required var BorderRadius _displayCorners,
  required var GlassScrollIndicatorShade _shade,
  required var Brightness _brightness,
  required var TextDirection _textDirection,
  required var ValueListenable<double>? _luma,
  required var ValueListenable<Object?>? _flashTrigger,
}) extends RenderProxyBox with RenderMotionFollowMixin {
  /// Creates the scroll indicator render object.
  this {
    _flashed = _flashTrigger?.value;
    _hear();
  }

  late MotionSelection<(double, double)> _selection = _select(_motion);
  ScrollContext? _owner;
  ScrollPosition? _position;
  bool _scrolling = false;
  Object? _flashed;

  static MotionSelection<(double, double)> _select(ScrollIndicatorMotion m) =>
      m.select((s) => (s.opacity, s.expansion));

  // A controller several scroll views share, as a route's primary one is,
  // holds a position for each: the indicator follows the scroll view that
  // built it, or the controller's one position.
  ScrollPosition? _positionOf(ScrollController controller) {
    final positions = controller.positions;
    for (final position in positions) {
      if (identical(position.context, _owner)) return position;
    }
    return positions.length == 1 ? positions.first : null;
  }

  void _follow(ScrollContext? value) {
    if (identical(_owner, value)) return;
    _owner = value;
    _hear();
    markNeedsPaint();
  }

  /// The controller of the scroll view ([GlassScrollIndicator.controller]).
  ///
  /// Setting it again reads the controller's position again, which the
  /// scroll view replaces when its physics change.
  ScrollController get controller => _controller;
  set controller(ScrollController value) {
    if (identical(_controller, value) &&
        identical(_positionOf(value), _position)) {
      return;
    }
    _controller = value;
    _hear();
    markNeedsPaint();
  }

  /// The opacity and expansion motion.
  ScrollIndicatorMotion get motion => _motion;
  set motion(ScrollIndicatorMotion value) {
    if (identical(_motion, value)) return;
    _motion = value;
    _selection = _select(value);
    _hear();
    markNeedsPaint();
  }

  /// The scroll axis ([GlassScrollIndicator.axis]).
  Axis get axis => _axis;
  set axis(Axis value) {
    if (_axis == value) return;
    _axis = value;
    markNeedsPaint();
  }

  /// The adjusted insets ([GlassScrollIndicator.insets]).
  EdgeInsets get insets => _insets;
  set insets(EdgeInsets value) {
    if (_insets == value) return;
    _insets = value;
    markNeedsPaint();
  }

  /// The display's corner radii ([GlassScrollIndicator.displayCorners]).
  BorderRadius get displayCorners => _displayCorners;
  set displayCorners(BorderRadius value) {
    if (_displayCorners == value) return;
    _displayCorners = value;
    markNeedsPaint();
  }

  /// The standard shade when [luma] is null ([GlassScrollIndicator.shade]).
  GlassScrollIndicatorShade get shade => _shade;
  set shade(GlassScrollIndicatorShade value) {
    if (_shade == value) return;
    _shade = value;
    markNeedsPaint();
  }

  /// The brightness of the surrounding `GlassTraits`.
  Brightness get brightness => _brightness;
  set brightness(Brightness value) {
    if (_brightness == value) return;
    _brightness = value;
    markNeedsPaint();
  }

  /// The ambient text direction.
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsPaint();
  }

  /// The color the indicator is drawn in whatever its shade and the backdrop
  /// ([GlassScrollIndicatorStyle.color]), or null.
  Color? get color => _color;
  Color? _color;

  /// How thick the indicator is now, between its resting thickness and the one
  /// it has under a finger.
  double get thickness => _resting + (_held - _resting) * _motion.expansion;
  double _resting = ScrollIndicatorMotion.restingThickness;
  double _held = ScrollIndicatorMotion.expandedThickness;

  void _wear(GlassScrollIndicatorStyle? style, Color? color) {
    final resting = style?.thickness ?? ScrollIndicatorMotion.restingThickness;
    final held = math.max(
      resting,
      style?.heldThickness ?? ScrollIndicatorMotion.expandedThickness,
    );
    if (color == _color && resting == _resting && held == _held) return;
    _color = color;
    _resting = resting;
    _held = held;
    markNeedsPaint();
  }

  /// The backdrop luma, or null ([GlassScrollIndicator.luma]).
  ValueListenable<double>? get luma => _luma;
  set luma(ValueListenable<double>? value) {
    if (identical(_luma, value)) return;
    _luma = value;
    _hear();
    markNeedsPaint();
  }

  /// The value that flashes the indicator as it changes
  /// ([GlassScrollIndicator.flashTrigger]).
  ValueListenable<Object?>? get flashTrigger => _flashTrigger;
  set flashTrigger(ValueListenable<Object?>? value) {
    if (identical(_flashTrigger, value)) return;
    _flashTrigger = value;
    _flashed = value?.value;
    _hear();
  }

  /// The scroll position the indicator follows, or null while the
  /// controller holds none or several.
  ScrollPosition? get position => _position;

  void _hear() {
    final position = _positionOf(_controller);
    if (!identical(position, _position)) {
      final was = _scrolling;
      _position = position;
      _scrolling = position?.isScrollingNotifier.value ?? false;
      // The end of the scroll is told by the position that has gone.
      if (was && !_scrolling) _motion.hide(_motion.clock.now);
    }
    motionFollow.hear([
      (_selection, markNeedsPaint),
      (_controller, _scrolled),
      if (position != null) (position.isScrollingNotifier, _scrollingChanged),
      if (_luma case final luma?) (luma, markNeedsPaint),
      if (_flashTrigger case final trigger?) (trigger, _triggered),
    ]);
  }

  void _scrolled() {
    if (!identical(_positionOf(_controller), _position)) {
      _hear();
      // The scroll that tells of the position began before it was heard.
      if (_scrolling) {
        _scrolling = false;
        _scrollingChanged();
      }
    }
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    // The scroll view may have replaced its position, and disposed the one
    // heard here, since the indicator was built.
    if (!identical(_positionOf(_controller), _position)) _hear();
    super.attach(owner);
  }

  bool get _overflows {
    final position = _position;
    return position != null &&
        position.hasContentDimensions &&
        position.maxScrollExtent > position.minScrollExtent;
  }

  void _scrollingChanged() {
    final scrolling = _position?.isScrollingNotifier.value ?? false;
    if (scrolling == _scrolling) return;
    _scrolling = scrolling;
    final t = _motion.clock.now;
    if (_overflows) {
      scrolling ? _motion.show(t) : _motion.flash(t);
    } else if (!scrolling) {
      // The rows came to fit during the scroll. They may overflow again.
      _motion.hide(t);
    }
  }

  void _triggered() {
    final value = _flashTrigger?.value;
    if (value == _flashed) return;
    _flashed = value;
    _findPosition();
    if (_overflows) _motion.flash(_motion.clock.now);
  }

  // The scroll view builds after the indicator, and nothing tells of its
  // position until it scrolls.
  void _findPosition() {
    if (!identical(_positionOf(_controller), _position)) _hear();
  }

  /// The indicator's rectangle now, or null while it has none: no position,
  /// content that fits, no room for a track.
  Rect? get thumb {
    final position = _position;
    if (position == null ||
        !position.hasContentDimensions ||
        !position.hasPixels) {
      return null;
    }
    return ScrollIndicatorMotion.thumbRect(
      box: size,
      axis: _axis,
      offset: position.pixels - position.minScrollExtent,
      range: position.maxScrollExtent - position.minScrollExtent,
      thickness: thickness,
      insets: _insets,
      corners: _displayCorners,
      reversed: axisDirectionIsReversed(position.axisDirection),
      textDirection: _textDirection,
    );
  }

  /// How far the content moves for each point the grabbed indicator moves
  /// ([ScrollIndicatorMotion.scrubRatio]).
  double get scrubRatio {
    final position = _position;
    if (position == null || !position.hasContentDimensions) return 0;
    return ScrollIndicatorMotion.scrubRatio(
      box: size,
      axis: _axis,
      range: position.maxScrollExtent - position.minScrollExtent,
      insets: _insets,
      corners: _displayCorners,
      textDirection: _textDirection,
    );
  }

  /// Whether a press at [point] grabs the indicator: it shows whole, no fade
  /// runs, and [point] lies within its hit outsets
  /// ([ScrollIndicatorMotion.hitHorizontalOutset]).
  bool grabbableAt(Offset point) {
    if (!_motion.grabbableAt(_motion.clock.now)) return false;
    final rect = thumb;
    return rect != null &&
        Rect.fromLTRB(
          rect.left - ScrollIndicatorMotion.hitHorizontalOutset,
          rect.top - ScrollIndicatorMotion.hitVerticalOutset,
          rect.right + ScrollIndicatorMotion.hitHorizontalOutset,
          rect.bottom + ScrollIndicatorMotion.hitVerticalOutset,
        ).contains(point);
  }

  /// Whether [point] lies at the edge the indicator runs along, no farther in
  /// than the indicator reaches under a finger and its margin again, while a
  /// drag scrolls the content.
  bool trackHolds(Offset point) {
    _findPosition();
    final position = _position;
    if (position == null ||
        thumb == null ||
        !size.contains(point) ||
        !position.physics.shouldAcceptUserOffset(position)) {
      return false;
    }
    final depth = _held + 2 * ScrollIndicatorMotion.margin;
    return switch (_axis) {
      Axis.vertical when _textDirection == TextDirection.rtl =>
        point.dx <= depth,
      Axis.vertical => point.dx >= size.width - depth,
      Axis.horizontal => point.dy >= size.height - depth,
    };
  }

  /// Whether a mouse at [point] is on the indicator: across it anywhere on the
  /// track ([trackHolds]), and along it as far past its ends as a finger
  /// ([grabbableAt]).
  bool thumbHolds(Offset point) {
    final rect = thumb;
    if (rect == null || !trackHolds(point)) return false;
    const outset = ScrollIndicatorMotion.hitVerticalOutset;
    return switch (_axis) {
      Axis.vertical =>
        point.dy >= rect.top - outset && point.dy <= rect.bottom + outset,
      Axis.horizontal =>
        point.dx >= rect.left - outset && point.dx <= rect.right + outset,
    };
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final opacity = _motion.opacity;
    if (opacity <= 0) return;
    final rect = thumb;
    if (rect == null) return;
    final base = switch (_luma) {
      _ when _color != null => _color!,
      final luma? => ScrollIndicatorMotion.lumaColor(luma.value),
      null => ScrollIndicatorMotion.colorForShade(_shade, _brightness),
    };
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.shift(offset),
        Radius.circular(thickness / 2),
      ),
      Paint()..color = base.withValues(alpha: base.a * opacity),
    );
  }
}
