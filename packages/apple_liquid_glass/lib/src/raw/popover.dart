import 'dart:math' as math;
import 'dart:ui' show DisplayFeature;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/media.dart';
import 'package:apple_liquid_glass/src/motion_laws/popover_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/popover_shape.dart'
    show TurningPopoverShape;
import 'package:apple_liquid_glass/src/raw/anchor.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/foundation.dart'
    show GlassPopoverArrowDirection;
export 'package:apple_liquid_glass/motion_laws.dart'
    show PopoverMotion, PopoverShape;

/// Builds a popover's glass from [GlassPopoverDetails].
typedef GlassPopoverBackgroundBuilder = Widget Function(
  BuildContext context,
  GlassPopoverDetails details,
);

/// What a [RawGlassPopover] gives the builder of its glass.
@immutable
final class const GlassPopoverDetails({
  /// The outline of the popover's content and arrow as one body, in the
  /// glass's box, which is the shape's [PopoverShape.bounds] in size.
  required final PopoverShape shape,

  /// How present the popover is: 0 before it shows and once it has gone.
  required final MotionSelection<double> opacity,
}) {
  /// Details of a popover of [shape] at [opacity].
  this;
}

/// The core of an iOS 27 popover: lays out [child] next to its [anchor] as
/// UIKit places a popover, joins an arrow to it, and draws the glass
/// [backgroundBuilder] builds under it, both growing out of the arrow's tip as
/// [motion] runs.
///
/// UIKit: `UIPopoverPresentationController`'s layout. Flutter: none.
///
/// The content takes its own size, at most [maxWidth] across and the room
/// between the safe area above and the keyboard or the safe area below;
/// along a side where it takes all the room it is offered, as a list does,
/// it takes [defaultContentSize] there instead, within that room. The
/// popover places it above, after, below or before the anchor, among
/// [permittedArrowDirections], [margin] in from the safe area and from 10
/// points off the sides ([placePopover]); with [canOverlapAnchor] a popover
/// its side does not hold keeps its size over the anchor. On a view a hinge
/// splits it stays on the part nearest the anchor.
///
/// It follows the anchor: in every frame after layout it reads where the
/// anchor is ([GlassAnchor.locate]) and, where that moved, places the
/// popover again before the frame paints. On its side it is squeezed as the
/// room there ends, to 87 points; then it stands on another side, from one
/// frame to the next, and goes back as soon as the first holds it whole. Below
/// an anchor that goes past the top of the room it goes there too, and off the
/// screen.
///
/// Content of a new size takes it on the spring it presents on, laid out at
/// each size on the way; content that animates its size itself carries the
/// popover along. Where another side shows more of it then, or in a room of
/// another size, it travels there on the same spring, its arrow drawing in and
/// growing out again. Under Reduce Motion it stands there at once. An anchor
/// that leaves keeps the popover where it was. A popover that leaves goes along
/// with its anchor, whole and on the side it stands on.
///
/// The content is clipped to the popover's body, the shape the glass
/// draws. Neither paints nor takes touches while [motion]'s opacity is 0.
///
/// A core has no look of its own: [backgroundBuilder] draws the glass from the
/// popover's shape, and the content's look is [child]'s.
///
/// See also:
///
///  * `showGlassPopover`, the popover on this core.
///  * [GlassAnchor], where it points.
///  * [PopoverMotion], the motion it runs on.
class const RawGlassPopover({
  /// Where the popover points.
  required final GlassAnchor anchor,

  /// The popover's motion: its scale about the arrow's tip and its
  /// opacity.
  required final PopoverMotion motion,

  /// Builds the popover's glass.
  required final GlassPopoverBackgroundBuilder backgroundBuilder,

  /// The popover's content.
  required final Widget child,

  /// The sides of the anchor the popover may sit on, as the arrow points
  /// from them.
  final Set<GlassPopoverArrowDirection> permittedArrowDirections =
      GlassPopoverArrowDirection.any,

  /// Whether a popover no side holds keeps its size over the anchor rather
  /// than being squeezed beside or below it (UIKit
  /// `canOverlapSourceViewRect`).
  final bool canOverlapAnchor = false,

  /// The widest the content may be, or null for the popover's box less
  /// the safe area, at least 10 points a side, and [margin].
  final double? maxWidth,

  /// The size of the content along a side where it takes all the room it
  /// is offered, however much, or null to lay it out within the room alone.
  ///
  /// UIKit's default, 320 by 480 points, by default: a content of its own
  /// size along a side keeps it, at most [PopoverMotion.maxContentExtent].
  final Size? defaultContentSize = PopoverMotion.defaultContentSize,

  /// How much further in from the box's sides the popover keeps, past the
  /// 10 points it always keeps or the larger safe area, and the keyboard (UIKit
  /// `popoverLayoutMargins`).
  final EdgeInsets margin = EdgeInsets.zero,
  super.key,
}) extends StatefulWidget {
  /// A popover pointing at [anchor] with [child] in it.
  this;

  @override
  State<RawGlassPopover> createState() => _RawGlassPopoverState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<GlassAnchor>('anchor', anchor))
      ..add(DiagnosticsProperty<PopoverMotion>('motion', motion))
      ..add(
        IterableProperty<GlassPopoverArrowDirection>(
          'permittedArrowDirections',
          permittedArrowDirections,
        ),
      )
      ..add(
        FlagProperty(
          'canOverlapAnchor',
          value: canOverlapAnchor,
          ifTrue: 'canOverlapAnchor',
        ),
      )
      ..add(DoubleProperty('maxWidth', maxWidth, defaultValue: null))
      ..add(
        DiagnosticsProperty<Size>(
          'defaultContentSize',
          defaultContentSize,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<EdgeInsets>(
          'margin',
          margin,
          defaultValue: EdgeInsets.zero,
        ),
      );
  }
}

class _RawGlassPopoverState() extends State<RawGlassPopover> {
  late MotionSelection<MotionPose> _pose;
  late MotionSelection<double> _opacity;
  late PopoverTurn _turn;
  late MotionSelection<double> _turned;
  KeepAliveHandle _anchorStays = KeepAliveHandle();

  @override
  void initState() {
    super.initState();
    _select();
    widget.anchor.keepAlive(_anchorStays);
  }

  @override
  void didUpdateWidget(RawGlassPopover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.motion, widget.motion)) _select();
    if (oldWidget.anchor != widget.anchor) {
      final before = _anchorStays;
      widget.anchor.keepAlive(_anchorStays = KeepAliveHandle());
      before.dispose();
    }
  }

  @override
  void dispose() {
    _anchorStays.dispose();
    super.dispose();
  }

  void _select() {
    _pose = widget.motion.select((m) => m.pose);
    _opacity = widget.motion.select((m) => m.pose.opacity);
    _turn = PopoverTurn(clock: widget.motion.clock);
    _turned = _turn.select((m) => m.progress);
  }

  @override
  Widget build(BuildContext context) => _PopoverLayout(
    anchor: widget.anchor,
    pose: _pose,
    opacity: _opacity,
    turned: _turned,
    turn: _turn,
    turns: () => !widget.motion.traits.reduceMotion,
    leaves: () => widget.motion.presence == PresenceStatus.leaving,
    maxWidth: widget.maxWidth,
    defaultContentSize: widget.defaultContentSize,
    padding: GlassInsets.paddingAboveKeyboardOf(context),
    margin: widget.margin,
    displayFeatures: MediaQuery.displayFeaturesOf(context),
    textDirection: Directionality.of(context),
    permittedArrowDirections: widget.permittedArrowDirections,
    canOverlapAnchor: widget.canOverlapAnchor,
    glass: LayoutBuilder(
      builder: (context, box) => widget.backgroundBuilder(
        context,
        GlassPopoverDetails(
          shape: (box as _PopoverConstraints).shape,
          opacity: _opacity,
        ),
      ),
    ),
    card: widget.child,
  );
}

class const _PopoverLayout._({
  required final GlassAnchor anchor,
  required final ValueListenable<MotionPose> pose,
  required final ValueListenable<double> opacity,
  required final ValueListenable<double> turned,
  required final PopoverTurn turn,
  required final ValueGetter<bool> turns,
  required final ValueGetter<bool> leaves,
  required final double? maxWidth,
  required final Size? defaultContentSize,
  required final EdgeInsets padding,
  required final EdgeInsets margin,
  required final List<DisplayFeature> displayFeatures,
  required final TextDirection textDirection,
  required final Set<GlassPopoverArrowDirection> permittedArrowDirections,
  required final bool canOverlapAnchor,
  required super.children,
}) extends MultiChildRenderObjectWidget {
  factory _PopoverLayout({
    required GlassAnchor anchor,
    required ValueListenable<MotionPose> pose,
    required ValueListenable<double> opacity,
    required ValueListenable<double> turned,
    required PopoverTurn turn,
    required ValueGetter<bool> turns,
    required ValueGetter<bool> leaves,
    required double? maxWidth,
    required Size? defaultContentSize,
    required EdgeInsets padding,
    required EdgeInsets margin,
    required List<DisplayFeature> displayFeatures,
    required TextDirection textDirection,
    required Set<GlassPopoverArrowDirection> permittedArrowDirections,
    required bool canOverlapAnchor,
    required Widget glass,
    required Widget card,
  }) => _PopoverLayout._(
    anchor: anchor,
    pose: pose,
    opacity: opacity,
    turned: turned,
    turn: turn,
    turns: turns,
    leaves: leaves,
    maxWidth: maxWidth,
    defaultContentSize: defaultContentSize,
    padding: padding,
    margin: margin,
    displayFeatures: displayFeatures,
    textDirection: textDirection,
    permittedArrowDirections: permittedArrowDirections,
    canOverlapAnchor: canOverlapAnchor,
    children: [glass, card],
  );

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPopover(
    anchor: anchor,
    pose: pose,
    opacity: opacity,
    turned: turned,
    turn: turn,
    turns: turns,
    leaves: leaves,
    maxWidth: maxWidth,
    defaultContentSize: defaultContentSize,
    padding: padding,
    margin: margin,
    displayFeatures: displayFeatures,
    textDirection: textDirection,
    permittedArrowDirections: permittedArrowDirections,
    canOverlapAnchor: canOverlapAnchor,
  )..following = followsMotion(context);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderPopover)
      ..runOn(pose: pose, opacity: opacity, turned: turned, turn: turn)
      ..turns = turns
      ..leaves = leaves
      ..update(
        anchor: anchor,
        maxWidth: maxWidth,
        defaultContentSize: defaultContentSize,
        padding: padding,
        margin: margin,
        displayFeatures: displayFeatures,
        textDirection: textDirection,
        permittedArrowDirections: permittedArrowDirections,
        canOverlapAnchor: canOverlapAnchor,
      )
      ..following = followsMotion(context);
  }
}

class _PopoverConstraints(final PopoverShape shape) extends BoxConstraints {
  this : super.tight(shape.bounds.size);

  @override
  bool operator ==(Object other) =>
      other is _PopoverConstraints && other.shape == shape;

  @override
  int get hashCode => shape.hashCode;
}

/// The size of content on its way to another, which hears its own size change
/// on the way: a box laid out at tight constraints does not tell its parent.
class _HeardConstraints(super.size) extends BoxConstraints {
  this : super.tight();

  @override
  bool get isTight => false;
}

/// How the popover shows: at its placement, or on its way there from another
/// side.
typedef _Standing = ({
  Rect content,
  GlassPopoverArrowDirection side,

  // The arrow's center along its edge, and how much of it is out.
  double arrowAt,
  double arrowOut,

  // The point the popover grows out of and shrinks into.
  Offset anchor,
});

/// What a popover that changes sides or size leaves behind: where it showed,
/// how far that is from the place it goes to, and its arrow.
typedef _Departure = ({
  Rect content,
  Offset topLeft,
  Offset bottomRight,
  Offset anchor,
  GlassPopoverArrowDirection side,
  double arrowOut,
});

class _PopoverParentData() extends ContainerBoxParentData<RenderBox> {}

class _RenderPopover({
  required var GlassAnchor _anchor,
  required var ValueListenable<MotionPose> _pose,
  required var ValueListenable<double> _opacity,
  required var ValueListenable<double> _turned,
  required var PopoverTurn _turn,

  /// Whether a change of sides or of size is a motion, not under Reduce
  /// Motion: asked as one comes, as nothing builds the popover when the
  /// setting changes.
  required var ValueGetter<bool> turns,

  /// Whether the popover is on its way out, where it holds its place at the
  /// anchor: asked in the frames that move the anchor.
  required var ValueGetter<bool> leaves,
  required var double? _maxWidth,
  required var Size? _defaultContentSize,
  required var EdgeInsets _padding,
  required var EdgeInsets _margin,
  required var List<DisplayFeature> _displayFeatures,
  required var TextDirection _textDirection,
  required var Set<GlassPopoverArrowDirection> _permittedArrowDirections,
  required var bool _canOverlapAnchor,
}) extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PopoverParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PopoverParentData>,
        MotionResolveHost,
        RenderMotionFollowMixin {
  this {
    _hear();
  }

  void _hear() => motionFollow.hear([
    (_pose, _scaled),
    (_opacity, markNeedsPaint),
    (_turned, _moved),
  ]);

  /// Takes the values of the state's motion, new ones where that changed.
  void runOn({
    required ValueListenable<MotionPose> pose,
    required ValueListenable<double> opacity,
    required ValueListenable<double> turned,
    required PopoverTurn turn,
  }) {
    if (identical(pose, _pose)) return;
    _pose = pose;
    _opacity = opacity;
    _turned = turned;
    _turn = turn;
    if (_departure != null) {
      // Nothing moves it on from where the turn before had it.
      _departure = null;
      _moved();
    }
    _hear();
    _scaled();
  }

  void update({
    required GlassAnchor anchor,
    required double? maxWidth,
    required Size? defaultContentSize,
    required EdgeInsets padding,
    required EdgeInsets margin,
    required List<DisplayFeature> displayFeatures,
    required TextDirection textDirection,
    required Set<GlassPopoverArrowDirection> permittedArrowDirections,
    required bool canOverlapAnchor,
  }) {
    if (anchor != _anchor) {
      _anchor = anchor;
      _located = null;
      _center = null;
      _placement = null;
      markNeedsLayout();
    }
    if (maxWidth == _maxWidth &&
        defaultContentSize == _defaultContentSize &&
        padding == _padding &&
        margin == _margin &&
        listEquals(displayFeatures, _displayFeatures) &&
        textDirection == _textDirection &&
        setEquals(permittedArrowDirections, _permittedArrowDirections) &&
        canOverlapAnchor == _canOverlapAnchor) {
      return;
    }
    _maxWidth = maxWidth;
    _defaultContentSize = defaultContentSize;
    _padding = padding;
    _margin = margin;
    _displayFeatures = displayFeatures;
    _textDirection = textDirection;
    _permittedArrowDirections = permittedArrowDirections;
    _canOverlapAnchor = canOverlapAnchor;
    markNeedsLayout();
  }

  // Where the anchor was found, in the popover's own coordinates, and its
  // center in global ones, which a hinge's parts are measured in.
  Rect? _located;
  Offset? _center;

  // Where the popover stands, the anchor it was placed at, whether it only goes
  // along with that on its way out, and how it shows there or on its way there.
  PopoverPlacement? _placement;
  late Rect _source;
  bool _goesAlong = false;
  late _Standing _standing;
  _Departure? _departure;

  // Whether this frame's layout found it on another side or of another size,
  // which its resolve starts the way to.
  bool _departs = false;

  // Whether the content is on its way to another size, laid out at the one the
  // popover shows.
  bool _resizing = false;

  // What the last frame that laid it out measured the content at, in which
  // room, and that frame's time where the size changed in it: content that
  // animates its own size, another one in every frame, carries the popover
  // along.
  ({Size size, Size room, double? changed})? _stood;

  // The time of the last frame that placed it for more than an anchor that
  // moved: a frame lays it out more than once.
  double? _remade;

  // The content's box as it was last measured, and the room it was offered;
  // none once anything but the popover's place changed.
  late BoxConstraints _offered;
  Size? _measured;
  late Size _room;
  bool _onlyMoves = false;

  PopoverShape? _shape;

  // What the glass is laid out for before the popover has a place.
  static const _unplaced = PopoverShape(
    content: Rect.fromLTWH(
      0,
      0,
      PopoverTuning.arrowBase,
      PopoverTuning.arrowBase,
    ),
    arrowDirection: GlassPopoverArrowDirection.down,
    arrowCenter: PopoverTuning.arrowBase / 2,
    cornerRadius: PopoverTuning.cornerRadius,
  );

  late Path _cardClip;
  final _glassLayer = LayerHandle<TransformLayer>();
  final _cardLayer = LayerHandle<TransformLayer>();
  final _clipLayer = LayerHandle<ClipPathLayer>();

  RenderBox get _glass => firstChild!;
  RenderBox get _card => lastChild!;

  bool get _shown => _opacity.value > 0 && _placement != null;

  @override
  void markNeedsLayout() {
    if (!_onlyMoves) _measured = null;
    super.markNeedsLayout();
  }

  // Lays out again for another place alone: the content keeps its size.
  void _moved() {
    _onlyMoves = true;
    markNeedsLayout();
    _onlyMoves = false;
  }

  // The content's semantics take the popover's scale once it rests.
  void _scaled() {
    markNeedsPaint();
    markNeedsSemanticsAtRest();
  }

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
    _clipLayer.layer = null;
    super.dispose();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    // Locating the anchor reads its ancestors' sizes, which layout may not:
    // the first layout places nothing, and the resolve phase after it finds
    // the anchor and lays the popover out again in the same frame. The glass
    // is laid out in both, as glass comes into a view in its layout, but for
    // the smallest shape in the first: the field of the popover's own costs
    // more than all else its first frame does.
    final anchor = _located;
    final safe = GlassMediaQueryDataInternal.onSubScreenIn(
      _padding,
      size: size,
      displayFeatures: _displayFeatures,
      anchorPoint: _center,
    );
    final padding =
        safe.copyWith(
          left: math.max(PopoverMotion.margin, safe.left),
          right: math.max(PopoverMotion.margin, safe.right),
        ) +
        _margin;
    final stood = _stood;
    final last = _placement;
    final leaves = last != null && this.leaves();
    final room = leaves
        ? stood!.room
        : Size(
            math.max(0, _maxWidth ?? size.width - padding.horizontal),
            math.max(0, size.height - padding.vertical),
          );
    _measure(room);
    final changed =
        stood != null && stood.room == room && stood.size != _measured;
    final now = _turn.clock.frameTime;
    _stood = (
      size: _measured!,
      room: room,
      // A frame lays the popover out more than once.
      changed: changed || stood?.changed == now ? now : null,
    );
    if (anchor == null) {
      _placement = null;
      _glass.layout(_PopoverConstraints(_shape ?? _unplaced));
      return;
    }
    final wentAlong = _goesAlong;
    _goesAlong = leaves && !changed;
    if (stood == null ||
        stood.room != room ||
        changed ||
        wentAlong && !_goesAlong) {
      _remade = now;
    }
    final sourceMoves = _remade != now;
    final placement = _placement = _goesAlong
        ? _shifted(last!, anchor.center - _source.center)
        : _placementAt(
            anchor,
            padding: padding,
            shownOn: _opacity.value > 0 ? last?.arrowDirection : null,
            sourceMoves: sourceMoves,
          );
    _source = anchor;
    final before = stood?.changed;
    final resizes =
        changed &&
        (before == null || now - before > PopoverTuning.ownResizePause);
    final turned =
        last != null && last.arrowDirection != placement.arrowDirection;
    if (turned && sourceMoves) {
      _departure = null;
      _departs = false;
    } else if (turns() &&
        last != null &&
        (resizes || turned || wentAlong && !_goesAlong) &&
        _opacity.value > 0) {
      _resizing = resizes || _resizing && _departure != null;
      final (:content, :side, arrowAt: _, :arrowOut, anchor: from) = _standing;
      _departure = (
        content: content,
        topLeft: content.topLeft - placement.content.topLeft,
        bottomRight: content.bottomRight - placement.content.bottomRight,
        anchor: from - placement.anchor,
        side: side,
        arrowOut: arrowOut,
      );
      _departs = true;
      scheduleResolve();
    }
    final standing = _standing = _standingNow(placement, anchor);
    if (_departure == null) _resizing = false;
    // Loose, so that content that shrinks while its side squeezes it is heard.
    _card.layout(
      _resizing
          ? _HeardConstraints(standing.content.size)
          : placement.content.size == _measured
          ? _offered
          : BoxConstraints.loose(placement.content.size),
      parentUsesSize: true,
    );
    final shape = _shapeOf(standing);
    if (!_sameShape(shape, _shape)) {
      _shape = shape;
      _cardClip = shape.path.shift(
        _boundsOf(standing).topLeft - standing.content.topLeft,
      );
    }
    _glass.layout(_PopoverConstraints(_shape!));
  }

  // Lays the content out in [room] at its own size, but where only the
  // popover's place changed since it was.
  void _measure(Size room) {
    final fallback = _defaultContentSize;
    if (fallback == null) {
      final offered = BoxConstraints.loose(room);
      if (_measured != null && offered == _offered) return;
      _offered = offered;
    } else {
      if (_measured != null && room == _room) return;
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
      _offered = BoxConstraints.loose(
        Size(
          fit(own.width, room.width, fallback.width),
          fit(own.height, room.height, fallback.height),
        ),
      );
    }
    _room = room;
    _card.layout(_offered, parentUsesSize: true);
    _measured = _card.size;
  }

  // [placement] at an anchor that has moved by [offset].
  static PopoverPlacement _shifted(PopoverPlacement placement, Offset offset) =>
      PopoverPlacement(
        content: placement.content.shift(offset),
        arrowDirection: placement.arrowDirection,
        arrowCenter:
            placement.arrowCenter +
            (placement.arrowDirection.isVertical ? offset.dx : offset.dy),
      );

  static _Standing _standingAt(PopoverPlacement placement) => (
    content: placement.content,
    side: placement.arrowDirection,
    arrowAt: placement.arrowCenter,
    arrowOut: 1,
    anchor: placement.anchor,
  );

  // How the popover shows now: on its way to [placement], what is left of its
  // [_departure] away from there.
  _Standing _standingNow(PopoverPlacement placement, Rect source) {
    final departure = _departure;
    final progress = _departs ? 0.0 : _turned.value;
    if (departure == null || progress == 1) {
      _departure = null;
      return _standingAt(placement);
    }
    final left = 1 - progress;
    final from = departure.content;
    final to = placement.content;
    final topLeft = departure.topLeft;
    final bottomRight = departure.bottomRight;
    final (x, right) = _onTheWay(
      (from.left, from.right),
      (to.left, to.right),
      (topLeft.dx, bottomRight.dx),
      left,
    );
    final (y, bottom) = _onTheWay(
      (from.top, from.bottom),
      (to.top, to.bottom),
      (topLeft.dy, bottomRight.dy),
      left,
    );
    final content = Rect.fromLTRB(x, y, right, bottom);
    if (departure.side == placement.arrowDirection) {
      return (
        content: content,
        side: departure.side,
        arrowAt: popoverArrowCenter(departure.side, content, source),
        arrowOut: departure.arrowOut + (1 - departure.arrowOut) * progress,
        anchor: placement.anchor + departure.anchor * left,
      );
    }
    final arrives = progress >= 0.5;
    final side = arrives ? placement.arrowDirection : departure.side;
    return (
      content: content,
      side: side,
      arrowAt: popoverArrowCenter(side, content, source),
      arrowOut: arrives
          ? math.min(1, 2 * progress - 1)
          : departure.arrowOut * (1 - 2 * progress),
      anchor: placement.anchor + departure.anchor * left,
    );
  }

  // Where the content starts and ends along one axis, which left [from] with
  // its edges [away] from where they go, and has the part [left] of the way to
  // go. That place, now [to], may move and change its size under way, as in a
  // window that turns or over a keyboard that rises: where it turned back, the
  // rest of the way would carry the content past where it started, out of the
  // window. So it stays between the two, no smaller and no larger than both
  // are. Past the way's end the spring carries it on.
  static (double, double) _onTheWay(
    (double, double) from,
    (double, double) to,
    (double, double) away,
    double left,
  ) {
    final start = to.$1 + away.$1 * left;
    final end = to.$2 + away.$2 * left;
    if (left < 0) return (start, math.max(start, end));
    final had = from.$2 - from.$1;
    final has = to.$2 - to.$1;
    final extent = clampDouble(
      end - start,
      math.min(had, has),
      math.max(had, has),
    );
    final first = math.min(from.$1, to.$1);
    final last = math.max(from.$2, to.$2) - extent;
    final at = clampDouble(start, first, math.max(first, last));
    return (at, at + extent);
  }

  PopoverPlacement _placementAt(
    Rect anchor, {
    EdgeInsets padding = EdgeInsets.zero,
    bool sourceMoves = false,
    GlassPopoverArrowDirection? shownOn,
  }) => placeShownPopover(
    shownOn: shownOn,
    sourceMoves: sourceMoves,
    size: _measured!,
    source: anchor,
    screen: size,
    padding: padding,
    textDirection: _textDirection,
    permittedArrowDirections: _permittedArrowDirections,
    canOverlapSource: _canOverlapAnchor,
  );

  // The box of the content and what is out of the arrow.
  static Rect _boundsOf(_Standing standing) {
    final Rect(:left, :top, :right, :bottom) = standing.content;
    final arrow = PopoverTuning.arrowLength * standing.arrowOut;
    return switch (standing.side) {
      GlassPopoverArrowDirection.down => .fromLTRB(
        left,
        top,
        right,
        bottom + arrow,
      ),
      GlassPopoverArrowDirection.up => .fromLTRB(
        left,
        top - arrow,
        right,
        bottom,
      ),
      GlassPopoverArrowDirection.left => .fromLTRB(
        left - arrow,
        top,
        right,
        bottom,
      ),
      GlassPopoverArrowDirection.right => .fromLTRB(
        left,
        top,
        right + arrow,
        bottom,
      ),
    };
  }

  static PopoverShape _shapeOf(_Standing standing) {
    final Rect(:topLeft) = _boundsOf(standing);
    final content = standing.content.shift(-topLeft);
    final side = standing.side;
    final center =
        standing.arrowAt - (side.isVertical ? topLeft.dx : topLeft.dy);
    return standing.arrowOut == 1
        ? PopoverShape(
            content: content,
            arrowDirection: side,
            arrowCenter: center,
            cornerRadius: PopoverTuning.cornerRadius,
          )
        : TurningPopoverShape(
            content: content,
            arrowDirection: side,
            arrowCenter: center,
            cornerRadius: PopoverTuning.cornerRadius,
            arrowExtent: standing.arrowOut,
          );
  }

  // A popover that only moves keeps its shape, so its glass keeps the
  // outline it sampled: a shape worked out at another place differs from
  // it by rounding alone.
  static bool _sameShape(PopoverShape shape, PopoverShape? kept) {
    if (kept == null) return false;
    if (shape is TurningPopoverShape || kept is TurningPopoverShape) {
      return shape == kept;
    }
    const within = 1e-6;
    bool near(double a, double b) => (a - b).abs() <= within;
    return shape.arrowDirection == kept.arrowDirection &&
        shape.cornerRadius == kept.cornerRadius &&
        near(shape.arrowCenter, kept.arrowCenter) &&
        near(shape.content.left, kept.content.left) &&
        near(shape.content.top, kept.content.top) &&
        near(shape.content.right, kept.content.right) &&
        near(shape.content.bottom, kept.content.bottom);
  }

  Matrix4 _around(Offset at) {
    final anchor = _standing.anchor;
    final pose = _pose.value;
    final s = pose.scale;
    final to = anchor + pose.offsetFor(_boundsOf(_standing).size);
    final m = Matrix4.translationValues(to.dx, to.dy, 0);
    if (pose.rotation != 0) m.rotateZ(pose.rotation);
    m.multiply(Matrix4.diagonal3Values(s, s, 1));
    m.multiply(
      Matrix4.translationValues(at.dx - anchor.dx, at.dy - anchor.dy, 0),
    );
    return m;
  }

  Matrix4 _transformOf(RenderBox child) => _around(
    identical(child, _glass)
        ? _boundsOf(_standing).topLeft
        : _standing.content.topLeft,
  );

  Rect? get _whereabouts => _anchor.whereabouts(found: _located != null);

  // The anchor can move without laying the popover out: a scroll under it,
  // a nested navigator's page sliding, a sheet dragged. Each round reads
  // where it stands, and a frame in which it stays runs no round for it.
  @override
  bool get resolvesEveryFrame {
    final at = _whereabouts;
    return at != null && at.shift(-localToGlobal(Offset.zero)) != _located;
  }

  // Placed for another position of the anchor, or of the popover's own box,
  // the popover lays out again in the same frame, before it paints.
  @override
  void resolve() {
    if (_departs) {
      _departs = false;
      _turn.start(_turn.clock.now);
    }
    final at = _whereabouts;
    if (at == null) return;
    final local = at.shift(-localToGlobal(Offset.zero));
    if (local == _located) return;
    _located = local;
    _center = at.center;
    _moved();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_shown) {
      _glassLayer.layer = null;
      _cardLayer.layer = null;
      _clipLayer.layer = null;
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
      (context, offset) {
        _clipLayer.layer = context.pushClipPath(
          needsCompositing,
          offset,
          Offset.zero & _card.size,
          _cardClip,
          (context, offset) => context.paintChild(_card, offset),
          oldLayer: _clipLayer.layer,
        );
      },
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
