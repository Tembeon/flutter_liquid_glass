import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart' show MotionClock;
import 'package:apple_liquid_glass/motion/widgets.dart' show MotionClockScope;
import 'package:apple_liquid_glass/src/foundation/media.dart';
import 'package:apple_liquid_glass/src/motion_laws/arrangement_layout.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_navigators.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_supplements.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/pane.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion_laws.dart'
    show
        GlassArrangementLayout,
        GlassArrangementPlacement,
        GlassArrangementState,
        GlassDimension,
        GlassDimensionRange,
        GlassOverlayArrangement,
        GlassSplitArrangement,
        GlassSplitProperties;

/// Two children laid out by an arrangement: side by side, stacked, one
/// alone, or one over the other.
///
/// UIKit: `UIArrangementViewController` (iOS 27.1). SwiftUI: `ArrangementView`
/// (iOS 27.1). Flutter: none.
///
/// ```dart
/// GlassArrangement(
///   layout: const GlassArrangementLayout.split(
///     primary: GlassSplitProperties(
///       width: GlassDimensionRange(
///         preferred: GlassDimension.fractional(0.4),
///         min: GlassDimension.absolute(320),
///       ),
///     ),
///   ),
///   primary: const Inbox(),
///   secondary: const Message(),
/// )
/// ```
///
/// [GlassSplitProperties], [GlassDimensionRange] and [GlassDimension] come
/// from `package:apple_liquid_glass/motion_laws.dart`.
///
/// A split follows the window's horizontal size class
/// ([GlassEnvironment.horizontalSizeClass]), not the arrangement's width,
/// as UIKit's does ([resolveGlassArrangement]): by default a compact window
/// shows one child over the whole arrangement and hides the other, and with
/// [Axis.vertical] among the split's axes it stacks the two. A hidden child
/// keeps its state, paints nothing, takes no touch and is not read by
/// screen readers. The arrangement draws nothing of its own: no divider,
/// no background, no glass. A new [layout] takes effect at once, as
/// UIKit's does: it does not animate a switch between split and overlay.
///
/// Side by side on a hinge, or a fold half open, that splits the arrangement
/// from top to bottom, the children stand on either side of the band, as
/// UIKit's do on the iPhone Duo half open, whatever widths the layout gives
/// them. The display features of `MediaQuery` are taken in the arrangement's
/// own coordinates, as `GlassSplitView` takes them, so an arrangement placed
/// elsewhere gets them from a `MediaQuery` of its own.
///
/// Each child is a [GlassPane] of the arrangement: it reaches the sides of
/// the arrangement it stands at, so a child that stands away from a side
/// takes nothing of that side's safe area, window buttons or bar column. A
/// child reads which it is, whether it shows and whether it is on top with
/// [maybeStateOf]. A screen reader and Tab go through all of the primary, its
/// bars included, and then through the secondary.
///
/// Children beside each other, or stacked, have bars of their own, each over
/// its child alone: a title and its buttons stay together. The bar that leads
/// has the page's back button. A child over the whole arrangement, alone or in
/// an overlay, has the bars of its page, whose buttons turn into the next
/// page's in a push; give one child of an overlay a bar, as the two share the
/// row. The bars go over in the frame the window changes, as they stand.
///
/// Where the window keeps a column for its bars ([GlassEnvironment.barColumn]),
/// a child that reaches it has its items in the part of it beside the child:
/// side by side the one at that side, stacked each of them.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the frames, on an iPhone 16
/// Pro and the Duo unfolded (arrangement passport, "Split, horizontal axis" and
/// "Overlay"), and the halves of a default split on the Duo half open, 455.67
/// and 455.33 points beside a band of 40. NEAR, not measured: a split with
/// widths of its own there, and a band across the arrangement, which moves
/// nothing here. UIKit animates no switch between split and overlay there, so
/// there is none to port (arrangement passport, "Split and overlay animation").
/// The bars and their column on the Duo's two displays, side by side, half open
/// and stacked (fold passport, "Arrangement as the window root"). NEAR: a
/// toolbar of the upper of two, and right to left, where the child at the
/// column has it. Not measured: why a default split stacks its children on the
/// Duo's cover, where this one shows the primary.
///
/// See also:
///
///  * `GlassSplitView`, two columns with bars of their own.
///  * [GlassPane], what each child is of the arrangement.
///  * [GlassArrangementLayout], the layouts it takes.
///  * [resolveGlassArrangement], the law that places the two children.
class const GlassArrangement({
  /// The child that leads, on top in an overlay.
  required final Widget primary,

  /// The other child.
  required final Widget secondary,

  /// How the children are placed.
  final GlassArrangementLayout layout = const GlassArrangementLayout.split(),
  super.key,
}) extends StatefulWidget {
  /// Arranges [primary] and [secondary] by [layout].
  this;

  /// The state of the child of the arrangement around [context], or null
  /// outside an arrangement.
  ///
  /// UIKit: `UIArrangementViewController.state(for:)`.
  ///
  /// [context] rebuilds when the state of its own child changes, not when
  /// the arrangement rebuilds with the same states.
  static GlassArrangementState? maybeStateOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ArrangementScope>()?.state;

  @override
  State<GlassArrangement> createState() => _GlassArrangementState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      DiagnosticsProperty<GlassArrangementLayout>(
        'layout',
        layout,
        defaultValue: const GlassArrangementLayout.split(),
      ),
    );
  }
}

class _GlassArrangementState() extends State<GlassArrangement> {
  late final _row = GlassBarRow(
    schedule: (callback) => _clock.schedulePublish(callback),
    onTurned: () {
      if (mounted) setState(() {});
    },
  );
  late final MotionClock _clock;

  // Each child's own length along an axis at the last layout, by which the
  // column of bars knows its part of the next.
  Map<(GlassArrangementPlacement, Axis), double> _lengths = {};

  final _keys = {
    for (final placement in GlassArrangementPlacement.values)
      placement: GlobalKey(),
  };

  @override
  void initState() {
    super.initState();
    _clock = MotionClockScope.of(context);
  }

  // Gives [child] its bars: the page's where it has the page to itself, else
  // its own, of which the first in the row has the page's leading end. The
  // trailing end is the last child's side by side, and that first bar's where
  // the children stand one over the other. A child that reaches the window's
  // column of bars has them in its part of it, [column].
  Widget _barsOf(
    GlassArrangementState state,
    Widget child, {
    required Axis? axis,
    required BarColumnBox? column,
  }) {
    final around = GlassBarSupplement.maybeOf(context);
    final page = GlassPageBarLink.maybeOf(context);
    final pops = page != null && page.hasPageBelow;
    final own = !state.shown || axis != null;
    final stacked = axis == Axis.vertical;
    final ends =
        state.shown &&
        (stacked || state.placement == GlassArrangementPlacement.secondary);
    final place = GlassBarPlace(
      _row,
      at: state.placement.index,
      alone: !own,
      turn: _row.turn,
      stacked: stacked,
    );
    final content = GlassMovableSubtree(
      key: _keys[state.placement]!,
      child: child,
    );
    final back = pops ? GlassBarGift(GlassWayBack.of(page)) : around?.back;
    return GlassOwnBars(
      own: own,
      child: GlassBarSupplement(
        trailing: pops || own && !ends ? null : around?.trailing?.at(place),
        beforeBack: around?.beforeBack?.at(place),
        back: back?.at(place),
        backStays: !pops && (around?.backStays ?? false),
        places: [...?around?.places, place],
        child: column == null
            ? content
            : GlassSharedBars(box: column, child: content),
      ),
    );
  }

  // The children measured another length than the column's parts were made of.
  void _measured(Map<(GlassArrangementPlacement, Axis), double> lengths) {
    if (mapEquals(lengths, _lengths)) return;
    _lengths = lengths;
    _clock.schedulePublish(() {
      if (mounted) setState(() {});
    });
  }

  // The band the children stand beside, on whole device pixels.
  static Rect? _bandOf(BuildContext context) {
    final band = GlassInsets.verticalBandOf(context);
    if (band == null) return null;
    final ratio = GlassTraits.of(context).viewPixelRatio;
    return Rect.fromLTRB(
      onDevicePixels(band.left, ratio),
      band.top,
      onDevicePixels(band.right, ratio),
      band.bottom,
    );
  }

  @override
  Widget build(BuildContext context) {
    // A page put under this one gives it a back button.
    ModalRoute.canPopOf(context);
    final layout = widget.layout;
    final regularWidth = GlassEnvironment.of(context).isRegularWidth;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final states = glassArrangementStates(
      layout,
      regularWidth: regularWidth,
    );
    final axis = states.splitAxis;
    final column = axis == null ? null : GlassBarColumnScope.boxOf(context);
    final frames = column == null
        ? null
        : resolveGlassArrangement(
            layout,
            size: column.size,
            regularWidth: regularWidth,
            textDirection: Directionality.of(context),
            intrinsic: (placement, axis) => _lengths[(placement, axis)] ?? 0,
          );
    Widget pane(GlassArrangementState state, Widget child, Rect? frame) {
      final leads = state.placement == GlassArrangementPlacement.primary;
      final (left, top, right, bottom) = switch (states.splitAxis) {
        Axis.horizontal => (leads != rtl, true, leads == rtl, true),
        Axis.vertical => (true, leads, true, !leads),
        null => (true, true, true, true),
      };
      return GlassPane(
        left: left,
        top: top,
        right: right,
        bottom: bottom,
        // A hidden child has no focus, no key of its bar or its menus answers
        // and nothing carried goes there. Its motions run: its bar shows as it
        // rests once the window has it again.
        child: ExcludeFocus(
          excluding: !state.shown,
          child: Visibility.maintain(
            visible: state.shown,
            child: _ArrangementScope(
              state: state,
              child: _barsOf(
                state,
                child,
                axis: axis,
                column: frame == null
                    ? null
                    : BarRoom.columnPartOf(column, frame),
              ),
            ),
          ),
        ),
      );
    }

    return _Arrangement(
      layout: layout,
      band: states.splitAxis == Axis.horizontal ? _bandOf(context) : null,
      regularWidth: regularWidth,
      rtl: rtl,
      onMeasured: column == null ? null : _measured,
      children: [
        pane(states.primary, widget.primary, frames?.primary),
        pane(states.secondary, widget.secondary, frames?.secondary),
      ],
    );
  }
}

class const _ArrangementScope({
  required final GlassArrangementState state,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_ArrangementScope oldWidget) =>
      oldWidget.state != state;
}

typedef _ArrangementMeasured = void Function(
  Map<(GlassArrangementPlacement, Axis), double> lengths,
);

class const _Arrangement({
  required final GlassArrangementLayout layout,
  required final Rect? band,
  required final bool regularWidth,
  required final bool rtl,
  required final _ArrangementMeasured? onMeasured,
  required super.children,
}) extends MultiChildRenderObjectWidget {
  @override
  _RenderArrangement createRenderObject(BuildContext context) =>
      _RenderArrangement(
        arrangement: layout,
        band: band,
        regularWidth: regularWidth,
        rtl: rtl,
        measured: onMeasured,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderArrangement renderObject,
  ) {
    renderObject
      ..arrangement = layout
      ..band = band
      ..regularWidth = regularWidth
      ..rtl = rtl
      ..measured = onMeasured;
  }
}

class _ArrangementParentData() extends ContainerBoxParentData<RenderBox> {
  // Whether the child shows: a hidden one is laid out at nothing.
  bool shown = true;
}

class _RenderArrangement({
  required var GlassArrangementLayout _arrangement,
  required var Rect? _band,
  required var bool _regularWidth,
  required var bool _rtl,

  // Hears the children's own lengths a layout asked for.
  required var _ArrangementMeasured? measured,
}) extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ArrangementParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ArrangementParentData> {
  GlassArrangementLayout get arrangement => _arrangement;
  set arrangement(GlassArrangementLayout value) {
    if (value == _arrangement) return;
    _arrangement = value;
    markNeedsLayout();
  }

  Rect? get band => _band;
  set band(Rect? value) {
    if (value == _band) return;
    _band = value;
    markNeedsLayout();
  }

  bool get regularWidth => _regularWidth;
  set regularWidth(bool value) {
    if (value == _regularWidth) return;
    _regularWidth = value;
    markNeedsLayout();
  }

  bool get rtl => _rtl;
  set rtl(bool value) {
    if (value == _rtl) return;
    _rtl = value;
    markNeedsLayout();
  }

  bool _primaryOnTop = false;

  RenderBox get _primary => firstChild!;
  RenderBox get _secondary => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ArrangementParentData) {
      child.parentData = _ArrangementParentData();
    }
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  double _intrinsic(GlassArrangementPlacement placement, Axis axis) {
    final child = placement == GlassArrangementPlacement.primary
        ? _primary
        : _secondary;
    return axis == Axis.horizontal
        ? child.getMaxIntrinsicWidth(size.height)
        : child.getMaxIntrinsicHeight(size.width);
  }

  @override
  void performLayout() {
    final direction = _rtl ? TextDirection.rtl : TextDirection.ltr;
    final lengths = <(GlassArrangementPlacement, Axis), double>{};
    final frames = switch (_band) {
      final band? when band.right < size.width => glassArrangementBeside(
        band,
        size: size,
        textDirection: direction,
      ),
      _ => resolveGlassArrangement(
        _arrangement,
        size: size,
        regularWidth: _regularWidth,
        textDirection: direction,
        intrinsic: (placement, axis) =>
            lengths[(placement, axis)] = _intrinsic(placement, axis),
      ),
    };
    measured?.call(lengths);
    _primaryOnTop = frames.primaryOnTop;
    for (final (child, frame) in [
      (_primary, frames.primary),
      (_secondary, frames.secondary),
    ]) {
      final data = child.parentData! as _ArrangementParentData;
      if (data.shown != (frame != null)) markNeedsSemanticsUpdate();
      data.shown = frame != null;
      child.layout(BoxConstraints.tight(frame?.size ?? Size.zero));
      data.offset = frame?.topLeft ?? Offset.zero;
    }
  }

  // The children from the bottom up.
  List<RenderBox> get _drawOrder => [
    if (_primaryOnTop) ...[_secondary, _primary] else ...[_primary, _secondary],
  ];

  bool _shows(RenderBox child) =>
      (child.parentData! as _ArrangementParentData).shown;

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in _drawOrder) {
      if (!_shows(child)) continue;
      final data = child.parentData! as _ArrangementParentData;
      context.paintChild(child, offset + data.offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in _drawOrder.reversed) {
      if (!_shows(child)) continue;
      final data = child.parentData! as _ArrangementParentData;
      final hit = result.addWithPaintOffset(
        offset: data.offset,
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final child in _drawOrder) {
      if (_shows(child)) visitor(child);
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final data = child.parentData! as _ArrangementParentData;
    transform.translateByDouble(data.offset.dx, data.offset.dy, 0, 1);
  }
}
