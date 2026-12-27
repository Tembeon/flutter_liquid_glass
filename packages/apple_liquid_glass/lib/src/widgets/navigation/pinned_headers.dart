import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// A section of slivers whose [header] pins at the bar while the section
/// scrolls under it, and grows the bar's edge effect by the header's height.
///
/// UIKit: a section of a plain `UITableView`, whose header pins. Flutter: a
/// [SliverMainAxisGroup] whose first sliver is a `PinnedHeaderSliver`.
///
/// Lay it out in the `CustomScrollView` of a `GlassPageScaffold`: once the
/// header's place passes the bar's far edge, which rises as a large title
/// collapses, the header stands there over [slivers] scrolling under it, and
/// the page's top scroll edge effect reaches past the bar
/// by the header's height in the same frame, to cover them. The section's end
/// pushes the header up, and it fades over its height as it goes; the edge
/// effect lets it go once the section's end has passed the bar. Outside a page
/// and a `GlassContentScroll` the header pins at the scroll view's top and
/// grows no edge effect.
///
/// The header of a plain `GlassSliverListSection` pins the same way.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the plain table's header
/// (lists passport, "Recheck: grouped and plain tables").
///
/// See also:
///
///  * `GlassContentScroll`, which sets the edge effect the header grows.
///  * [SliverMainAxisGroup], Flutter's group of slivers, which it lays
///    [slivers] out as.
class const GlassPinnedSection({
  /// The header that pins at the bar, usually a [Text] on the page's
  /// background.
  required final Widget header,

  /// The slivers of the section, laid out after [header].
  required final List<Widget> slivers,
  super.key,
}) extends StatelessWidget {
  /// Lays out [slivers] after [header], which pins at the bar.
  this;

  @override
  Widget build(BuildContext context) {
    final scope = PinnedHeaderScope.maybeOf(context);
    return PinnedSectionLayout(
      headers: scope?.headers,
      gap: 0,
      staysOutOfView: slivers.every(_laysOutAlike),
      slivers: [
        PinnedSectionHeader(scope: scope, child: header),
        ...slivers,
      ],
    );
  }

  // Whether [sliver] is known to lay out alike wherever past the view it lies,
  // which one that follows the scroll offset does not.
  static bool _laysOutAlike(Widget sliver) => switch (sliver) {
    SliverToBoxAdapter() ||
    SliverJumpList() ||
    SliverMotionList() ||
    SliverMotionDragList() => true,
    SliverPadding(:final child?) => _laysOutAlike(child),
    _ => false,
  };
}

/// Where the section headers a scroll view pins stand, and what they tell
/// the top edge effect: a `GlassContentScroll` gives it to its scroll view.
///
/// UIKit pins a plain list's section header at the bar's far edge, which
/// rises as a large title collapses, and grows the bar's band by the
/// header's height while a header is pinned (list passport).
@internal
class const PinnedHeaderScope({
  /// The distance from the scroll view's top to the bar's far edge with
  /// the content at rest.
  required final double top,

  /// How far the bar's far edge rises as the content scrolls: its large
  /// title and stacked search field going away.
  required final double collapse,

  /// Where pinned headers tell the band how far past the bar they reach.
  required final PinnedHeaders headers,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Pins headers [top] points down the scroll view, rising by up to
  /// [collapse] as the content scrolls, and tells [headers] of them.
  this;

  /// The scope above [context], or null outside a content scroll.
  static PinnedHeaderScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PinnedHeaderScope>();

  @override
  bool updateShouldNotify(PinnedHeaderScope oldWidget) =>
      top != oldWidget.top ||
      collapse != oldWidget.collapse ||
      !identical(headers, oldWidget.headers);
}

/// How far past the bar the pinned headers reach: the tallest pinned
/// header's height, 0 with none pinned.
@internal
final class PinnedHeaders() extends ValueNotifier<double> {
  /// Creates the registry with no header pinned.
  this : super(0);

  /// The rows between the line the headers pin at and the nearest section with
  /// a header, in points: 0 while one is pinned, infinite with no such
  /// section as near as rows dissolve ([GlassScrollEdgeBand.softReach]).
  ///
  /// Rows may dissolve toward the line over that length, and no header does.
  ValueListenable<double> get rows => _rows;
  final _rows = ValueNotifier<double>(double.infinity);

  final Map<Object, ({double height, double rows})> _headers = {};

  /// [header] is [height] points tall while pinned, 0 while not, with [rows]
  /// points between the line and its section.
  void report(Object header, {required double height, required double rows}) {
    if (rows >= GlassScrollEdgeBand.softReach) return forget(header);
    _headers[header] = (height: height, rows: rows);
    _tell();
  }

  /// [header] is gone.
  void forget(Object header) {
    if (_headers.remove(header) != null) _tell();
  }

  void _tell() {
    var height = 0.0;
    var rows = double.infinity;
    for (final header in _headers.values) {
      height = math.max(height, header.height);
      rows = math.min(rows, header.rows);
    }
    value = height;
    _rows.value = rows;
  }

  @override
  void dispose() {
    _rows.dispose();
    super.dispose();
  }
}

/// The header of a plain list section or a [GlassPinnedSection], which pins
/// at the bar's far edge while its section scrolls under it, as UIKit's plain
/// table pins it.
///
/// It pins once it would pass the line, and its [PinnedSectionLayout] pushes it
/// out with its last row and fades it.
///
/// The keyboard finds what it holds before the section's rows, wherever it
/// stands over them.
///
/// Measured on the iOS 27.2 simulator (lists passport, "Recheck: grouped and
/// plain tables"). NEAR, not measured: where the keys find it.
@internal
class const PinnedSectionHeader({
  /// The line the header pins at, or null for the scroll view's top.
  required final PinnedHeaderScope? scope,
  required final Widget child,
  super.key,
}) extends StatefulWidget {
  /// Pins [child] where [scope] says.
  this;

  @override
  State<PinnedSectionHeader> createState() => _PinnedSectionHeaderState();
}

class _PinnedSectionHeaderState() extends State<PinnedSectionHeader> {
  final _focus = _HeaderFocus();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _PinnedHeader(
    scope: widget.scope,
    child: Focus(
      focusNode: _focus,
      canRequestFocus: false,
      skipTraversal: true,
      descendantsAreTraversable: true,
      includeSemantics: false,
      child: widget.child,
    ),
  );
}

/// The keys go from one control to the next by where they stand on the screen,
/// and a header that pins stands over the rows that went under it. They pass by
/// what it holds while one of those rows is to come first.
class _HeaderFocus() extends FocusNode {
  this : super(debugLabel: 'PinnedSectionHeader');

  @override
  bool get descendantsAreTraversable => !_coversNext;

  // Focus writes back at each build what it read here.
  @override
  set descendantsAreTraversable(bool value) =>
      super.descendantsAreTraversable = true;

  bool get _coversNext {
    // A frame has no places to tell while it is laid out, and asks for none.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      return false;
    }
    final focus = FocusManager.instance.primaryFocus;
    final header = context
        ?.findAncestorRenderObjectOfType<_RenderPinnedHeader>();
    final section = header?.parent;
    if (focus == null ||
        focus is FocusScopeNode ||
        hasFocus ||
        section is! _RenderPinnedSection ||
        !header!.pinned ||
        section.geometry!.cacheExtent <= 0 ||
        !_isIn(RenderAbstractViewport.maybeOf(section), focus)) {
      return false;
    }
    final at = focus.rect;
    return focus.nearestScope!.descendants.any(
      (node) =>
          _isIn(section, node) &&
          !node.ancestors.contains(this) &&
          node.canRequestFocus &&
          !node.skipTraversal &&
          section.isBefore(node.rect, at),
    );
  }

  static bool _isIn(RenderObject? place, FocusNode node) {
    var at = node.context?.findRenderObject();
    while (at != null && !identical(at, place)) {
      at = at.parent;
    }
    return at != null;
  }
}

class const _PinnedHeader({
  required final PinnedHeaderScope? scope,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderSliverSingleBoxAdapter createRenderObject(BuildContext context) =>
      _RenderPinnedHeader(
        top: scope?.top ?? 0,
        collapse: scope?.collapse ?? 0,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSliverSingleBoxAdapter renderObject,
  ) => (renderObject as _RenderPinnedHeader)
    ..top = scope?.top ?? 0
    ..collapse = scope?.collapse ?? 0;
}

class _RenderPinnedHeader({
  required var double _top,
  required var double _collapse,
}) extends RenderSliverSingleBoxAdapter {
  final _fade = LayerHandle<OpacityLayer>();

  /// The line's distance from the viewport's top with the content at rest.
  double get top => _top;
  set top(double value) {
    if (value == _top) return;
    _top = value;
    markNeedsLayout();
  }

  /// How far the line rises as the content scrolls.
  double get collapse => _collapse;
  set collapse(double value) {
    if (value == _collapse) return;
    _collapse = value;
    markNeedsLayout();
  }

  /// Where the header pins at the last layout, from the viewport's top.
  double line = 0;

  /// Where it pins as the scroll view stands now.
  double get lineNow {
    final viewport = RenderAbstractViewport.maybeOf(this);
    final scrolled = viewport is RenderViewportBase
        ? viewport.offset.pixels
        : 0.0;
    return _top - scrolled.clamp(0.0, _collapse);
  }

  /// Where the header's place in the list stands at the last layout, from
  /// the viewport's top.
  double natural = 0;

  /// Whether the header stood pinned at the last layout: its place had
  /// passed the line.
  bool get pinned => natural < line;

  /// How opaque the header draws, as its section pushes it past the line.
  double get opacity => _opacity;
  double _opacity = 1;
  set opacity(double value) {
    if (value == _opacity) return;
    _opacity = value;
    markNeedsPaint();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      geometry = SliverGeometry.zero;
      return;
    }
    child.layout(constraints.asBoxConstraints(), parentUsesSize: true);
    final height = child.size.height;
    line = lineNow;
    final start =
        constraints.viewportMainAxisExtent - constraints.remainingPaintExtent;
    natural = start - constraints.scrollOffset;
    // A line past the end of what shows, as under a bar taller than the page
    // is over a keyboard, leaves no room to paint in.
    final origin = math.min(
      math.max(natural, line) - start,
      constraints.remainingPaintExtent,
    );
    final paintExtent = clampDouble(
      height,
      0,
      constraints.remainingPaintExtent - origin,
    );
    final layoutExtent = clampDouble(
      height - constraints.scrollOffset,
      0,
      math.min(constraints.remainingPaintExtent, paintExtent),
    );
    geometry = SliverGeometry(
      scrollExtent: height,
      paintOrigin: origin,
      paintExtent: paintExtent,
      layoutExtent: layoutExtent,
      maxPaintExtent: height,
      maxScrollObstructionExtent: height,
      hasVisualOverflow: paintExtent < height,
    );
    (child.parentData! as SliverPhysicalParentData).paintOffset = Offset.zero;
  }

  @override
  double childMainAxisPosition(RenderBox child) => 0;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null || !geometry!.visible || _opacity <= 0) {
      _fade.layer = null;
      return;
    }
    if (_opacity >= 1) {
      _fade.layer = null;
      context.paintChild(child, offset);
      return;
    }
    _fade.layer = context.pushOpacity(
      offset,
      Color.getAlphaFromOpacity(_opacity),
      (context, offset) => context.paintChild(child, offset),
      oldLayer: _fade.layer,
    );
  }

  @override
  void dispose() {
    _fade.layer = null;
    super.dispose();
  }
}

/// A plain list section or a [GlassPinnedSection], whose header pins: after
/// laying its slivers out as a `SliverMainAxisGroup` does, which pushes the
/// pinned header up with the section's end, it fades the header by how far it
/// is pushed past the line, over its height, and tells [headers] the header's
/// height while it is pinned and its section has not passed the line by [gap],
/// the space before the next section's header, as UIKit's band keeps the
/// header's height until the next header reaches the line.
///
/// Measured on the iOS 27.2 simulator (lists passport, "Recheck: grouped and
/// plain tables").
@internal
class const PinnedSectionLayout({
  /// What hears the height of the pinned header, or null.
  required final PinnedHeaders? headers,

  /// The space before the next section's header.
  required final double gap,

  /// Whether its slivers lay out alike wherever past the view they lie, as
  /// those of a list section do: it leaves them as they are then, so that a
  /// page of hundreds of sections lays out those near the view alone.
  required final bool staysOutOfView,
  required super.slivers,
  super.key,
}) extends SliverMainAxisGroup {
  /// Lays out `slivers` as a section whose header pins.
  this;

  @override
  RenderSliverMainAxisGroup createRenderObject(BuildContext context) =>
      _RenderPinnedSection(
        headers: headers,
        gap: gap,
        staysOutOfView: staysOutOfView,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSliverMainAxisGroup renderObject,
  ) => (renderObject as _RenderPinnedSection)
    ..headers = headers
    ..gap = gap
    ..staysOutOfView = staysOutOfView;
}

/// Where a section lies of which the scroll view keeps nothing.
enum _Away() {
  before,
  after,
}

class _RenderPinnedSection({
  required var PinnedHeaders? _headers,
  required var double _gap,
  required var bool staysOutOfView,
}) extends RenderSliverMainAxisGroup {
  // Where it lay at the last layout, holding no row, and the constraints it
  // had; null once it may lay out otherwise there.
  _Away? _left;
  SliverConstraints? _leftAt;

  double get gap => _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  PinnedHeaders? get headers => _headers;
  set headers(PinnedHeaders? value) {
    if (identical(value, _headers)) return;
    _headers?.forget(this);
    _headers = value;
    markNeedsLayout();
  }

  @override
  void markNeedsLayout() {
    _left = null;
    super.markNeedsLayout();
  }

  /// Whether what lies at [one] on the screen comes before what lies at [other]
  /// along the list, by the measure of the arrow keys.
  bool isBefore(Rect one, Rect other) =>
      switch (applyGrowthDirectionToAxisDirection(
        constraints.axisDirection,
        constraints.growthDirection,
      )) {
        AxisDirection.down => one.center.dy <= other.top,
        AxisDirection.up => one.center.dy >= other.bottom,
        AxisDirection.right => one.center.dx <= other.left,
        AxisDirection.left => one.center.dx >= other.right,
      };

  // The header that pins, or null.
  _RenderPinnedHeader? get _pinned {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (child is _RenderPinnedHeader) return child;
    }
    return null;
  }

  // Null where the scroll view keeps some of it, or its header is as near the
  // line as [headers] hears of it.
  _Away? get _away {
    final length = geometry?.scrollExtent;
    if (length == null) return null;
    final (scrolled, line) = (constraints.scrollOffset, _pinned?.lineNow);
    if (scrolled > 0) {
      if (scrolled + constraints.cacheOrigin < length) return null;
      final past = scrolled - length - gap;
      return line == null || line + past >= GlassScrollEdgeBand.softReach
          ? _Away.before
          : null;
    }
    if (constraints.remainingCacheExtent > precisionErrorTolerance) return null;
    final ahead = constraints.viewportMainAxisExtent;
    return line == null || ahead - line >= GlassScrollEdgeBand.softReach
        ? _Away.after
        : null;
  }

  double _lengthBefore(RenderSliver child) {
    final before = switch (constraints.growthDirection) {
      GrowthDirection.forward => childBefore,
      GrowthDirection.reverse => childAfter,
    };
    var length = 0.0;
    for (var sliver = before(child); sliver != null; sliver = before(sliver)) {
      length += sliver.geometry!.scrollExtent;
    }
    return length;
  }

  // How much further on [child] stands than the last layout put it, which is
  // still asked for where it shows nothing, as by the focus on its way through
  // the page. A section left as it is before the view scrolls on. The header
  // that pins goes with the section's end, and the layout leaves it at the
  // view's start however far on that is. All that lies past the view's end the
  // layout puts in one place, there.
  double _standsOn(RenderSliver child) {
    final ahead = _lengthBefore(child) - constraints.scrollOffset;
    if (ahead > 0 && !child.geometry!.visible) {
      return ahead - super.childMainAxisPosition(child);
    }
    if (child is _RenderPinnedHeader) {
      return math.min(0, geometry!.scrollExtent - constraints.scrollOffset);
    }
    return _left == null ? 0 : _leftAt!.scrollOffset - constraints.scrollOffset;
  }

  @override
  double childMainAxisPosition(RenderSliver child) =>
      super.childMainAxisPosition(child) + _standsOn(child);

  @override
  void applyPaintTransform(RenderSliver child, Matrix4 transform) {
    final by = _standsOn(child);
    final Offset(:dx, :dy) = switch (applyGrowthDirectionToAxisDirection(
      constraints.axisDirection,
      constraints.growthDirection,
    )) {
      AxisDirection.down => Offset(0, by),
      AxisDirection.up => Offset(0, -by),
      AxisDirection.right => Offset(by, 0),
      AxisDirection.left => Offset(-by, 0),
    };
    transform.translateByDouble(dx, dy, 0, 1);
    super.applyPaintTransform(child, transform);
  }

  // Whether [sliver] has a list for which [test] holds.
  static bool _hasList(
    RenderObject sliver,
    bool Function(RenderSliverMultiBoxAdaptor list) test,
  ) {
    if (sliver is RenderSliverMultiBoxAdaptor) return test(sliver);
    var has = false;
    if (sliver is RenderSliver) {
      sliver.visitChildren((child) => has = has || _hasList(child, test));
    }
    return has;
  }

  // Whether no such section with a list comes after it in the scroll view. The
  // last list there lands a jump to the end once all before it are laid out,
  // and so is laid out itself.
  bool get _isLast {
    bool isBefore(RenderObject sliver) {
      if (sliver is _RenderPinnedSection && sliver.staysOutOfView) {
        return _hasList(sliver, (_) => true);
      }
      var found = false;
      if (sliver is RenderSliver) {
        sliver.visitChildren((child) => found = found || isBefore(child));
      }
      return found;
    }

    RenderObject? sliver = this;
    while (sliver is RenderSliver) {
      final above = sliver.parent;
      if (above
          case final ContainerRenderObjectMixin<
                RenderSliver,
                ContainerParentDataMixin<RenderSliver>
              >
              row) {
        for (
          var next = row.childAfter(sliver);
          next != null;
          next = row.childAfter(next)
        ) {
          if (isBefore(next)) return false;
        }
      }
      sliver = above;
    }
    return true;
  }

  static bool _isSameView(SliverConstraints one, SliverConstraints two) =>
      one.crossAxisExtent == two.crossAxisExtent &&
      one.viewportMainAxisExtent == two.viewportMainAxisExtent &&
      one.axisDirection == two.axisDirection &&
      one.crossAxisDirection == two.crossAxisDirection &&
      one.growthDirection == two.growthDirection;

  @override
  void performLayout() {
    if (_leftAt case final last?
        when _left != null &&
            _left == _away &&
            _isSameView(last, constraints) &&
            !(_left == _Away.after && _isLast)) {
      return;
    }
    super.performLayout();
    if (geometry!.scrollOffsetCorrection == null) _keepRows();
    _tellHeader();
    _left =
        staysOutOfView &&
            geometry!.scrollOffsetCorrection == null &&
            !_hasList(this, (list) => list.firstChild != null)
        ? _away
        : null;
    _leftAt = constraints;
  }

  // The group moves up all that ends past its own end, with the header that is
  // pushed there. A list that ends the section ends where it does, but for what
  // rounding leaves, and would be moved as well: its rows go with the scroll.
  void _keepRows() {
    final isForward = constraints.growthDirection == GrowthDirection.forward;
    final group = geometry!;
    final end =
        math.max<double>(0, group.scrollExtent - constraints.scrollOffset) +
        Tolerance.defaultTolerance.distance;
    var at = 0.0;
    for (
      var sliver = isForward ? firstChild : lastChild;
      sliver != null;
      sliver = isForward ? childAfter(sliver) : childBefore(sliver)
    ) {
      final laid = sliver.geometry!;
      final start = at + laid.paintOrigin;
      at += laid.layoutExtent;
      if (sliver is _RenderPinnedHeader || start + laid.paintExtent > end) {
        continue;
      }
      final fromEnd = group.paintExtent - start - laid.paintExtent;
      (sliver.parentData! as SliverPhysicalParentData).paintOffset =
          switch (applyGrowthDirectionToAxisDirection(
            constraints.axisDirection,
            constraints.growthDirection,
          )) {
            AxisDirection.down => Offset(0, start),
            AxisDirection.up => Offset(0, fromEnd),
            AxisDirection.right => Offset(start, 0),
            AxisDirection.left => Offset(fromEnd, 0),
          };
    }
  }

  void _tellHeader() {
    final pinned = _pinned;
    if (pinned == null) return;
    final start =
        constraints.viewportMainAxisExtent - constraints.remainingPaintExtent;
    final top =
        start + (pinned.parentData! as SliverPhysicalParentData).paintOffset.dy;
    final height = pinned.geometry!.scrollExtent;
    final pushed = pinned.pinned ? math.max(0, pinned.line - top) : 0.0;
    pinned.opacity = height <= 0 ? 1 : clampDouble(1 - pushed / height, 0, 1);
    final end = start + geometry!.scrollExtent - constraints.scrollOffset + gap;
    final past = pinned.line - end;
    _headers?.report(
      this,
      height: pinned.pinned && past < 0 ? height : 0,
      rows: pinned.pinned ? math.max(0, past) : pinned.natural - pinned.line,
    );
  }

  @override
  void detach() {
    _headers?.forget(this);
    super.detach();
  }
}
