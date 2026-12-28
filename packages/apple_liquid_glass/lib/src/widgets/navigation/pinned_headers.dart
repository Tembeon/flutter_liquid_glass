import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/top_bar_collapse.dart';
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
/// by the header's height in the same frame, to cover them under the header,
/// which reads whole over it. The section's end pushes the header up, and it
/// fades over its height as it goes; the edge effect lets it go once the
/// section's end has passed the bar. In a `GlassContentScroll` in glass that
/// floats over a page the header pins at the rim, and the edge effect lies
/// behind it alone. Outside a page and a `GlassContentScroll` the header pins
/// at the scroll view's top and grows no edge effect.
///
/// The header of a plain `GlassSliverListSection` pins the same way.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the plain table's header
/// (lists passport, "Recheck: grouped and plain tables"); on the iOS 27.3
/// simulator: that it stands over the edge effect, hard or soft.
///
/// See also:
///
///  * `GlassContentScroll`, which sets the edge effect the header grows.
///  * [SliverMainAxisGroup], Flutter's group of slivers, which it lays
///    [slivers] out as.
class const GlassPinnedSection({
  /// The header that pins at the bar, usually a [Text].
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
  required final TopBarCollapse collapse,

  /// Where pinned headers tell the band how far past the bar they reach.
  required final PinnedHeaders headers,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Pins headers [top] points down the scroll view, rising by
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

/// How far past the bar the pinned headers of a scroll view reach: the tallest
/// pinned header's height, 0 with none pinned.
///
/// A [PinnedHeadersOver] over the bar's band draws those the band reaches.
@internal
final class PinnedHeaders() extends ValueNotifier<double> {
  /// Creates the registry with no header pinned.
  this : super(0);

  /// Whether the scroll view has a header that pins, wherever it stands.
  bool get isNotEmpty => _count > 0;
  int _count = 0;

  // The headers near the line, each with its height while it is pinned there
  // and 0 while not.
  final Map<_RenderPinnedHeader, double> _heights = {};

  /// The height of the header pinned, or of the last one that was, which a
  /// band that lies behind it alone keeps as it fades out.
  ValueListenable<double> get last => _last;
  final _last = ValueNotifier<double>(0);

  _RenderHeadersOver? _over;

  void _report(_RenderPinnedHeader header, double height) {
    _heights[header] = height;
    header.nearBand = this;
    _tell();
  }

  void _forget(_RenderPinnedHeader header) {
    if (_heights.remove(header) == null) return;
    header.nearBand = null;
    _tell();
  }

  void _tell() {
    value = _heights.values.fold(0, math.max);
    if (value > 0) _last.value = value;
  }

  void _drawOver(_RenderHeadersOver? over) {
    _over = over;
    for (final header in _heights.keys) {
      header.markNeedsPaint();
    }
  }

  @override
  void dispose() {
    _last.dispose();
    super.dispose();
  }
}

/// Draws the headers of [headers] that the bar's band reaches, over the band
/// it lies on, and the scroll view under that leaves them out: iOS blurs the
/// rows under a pinned header and not the header.
///
/// It stands beside the scroll view, so that what hides, fades, clips or covers
/// that does it to the headers, and shows each as the slivers around it do. All
/// else of a header stays where the scroll view has it.
///
/// Measured on the iOS 27.3 simulator. NEAR: a header on its way to the line
/// under a soft band, which reaches past it, is not measured.
@internal
class const PinnedHeadersOver({
  required final PinnedHeaders headers,
  super.key,
}) extends LeafRenderObjectWidget {
  /// Draws what [headers] has near the band.
  this;

  @override
  RenderBox createRenderObject(BuildContext context) =>
      _RenderHeadersOver(headers);

  @override
  void updateRenderObject(BuildContext context, RenderBox renderObject) =>
      (renderObject as _RenderHeadersOver).headers = headers;
}

class _RenderHeadersOver(var PinnedHeaders _headers)
    extends RenderBox
    with MotionResolveHost {
  // How opaque it drew each header.
  final _drawn = <_RenderPinnedHeader, double>{};

  PinnedHeaders get headers => _headers;
  set headers(PinnedHeaders value) {
    if (identical(value, _headers)) return;
    if (attached) {
      _headers._drawOver(null);
      value._drawOver(this);
    }
    _headers = value;
    markNeedsPaint();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _headers._drawOver(this);
  }

  @override
  void detach() {
    _headers._drawOver(null);
    super.detach();
  }

  // A sliver that fades a section tells its viewport alone.
  @override
  bool get resolvesEveryFrame =>
      _drawn.entries.any((drawn) => _shownOf(drawn.key) != drawn.value);

  @override
  void resolve() => markNeedsPaint();

  // How much of [header] the slivers around it show.
  static double _shownOf(_RenderPinnedHeader header) {
    var shown = header.opacity;
    RenderObject child = header;
    while (shown > 0) {
      final parent = child.parent;
      if (parent is! RenderSliver) break;
      shown = switch (parent) {
        RenderSliverOpacity(:final opacity) => shown * opacity,
        RenderSliverAnimatedOpacity(:final opacity) => shown * opacity.value,
        _ => parent.paintsChild(child) ? shown : 0,
      };
      child = parent;
    }
    return shown;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _drawn.clear();
    for (final header in _headers._heights.keys) {
      final shown = _drawn[header] = _shownOf(header);
      void draw(PaintingContext context, Offset offset) =>
          header.paintHeader(context, offset, opacity: shown);
      final at = transformBetween(header, this);
      if (MatrixUtils.getAsTranslation(at) case final by?) {
        draw(context, offset + by);
      } else {
        context.pushTransform(true, offset, at, draw);
      }
    }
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
        collapse: scope?.collapse ?? const TopBarCollapse(),
        headers: scope?.headers,
      )..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSliverSingleBoxAdapter renderObject,
  ) => (renderObject as _RenderPinnedHeader)
    ..top = scope?.top ?? 0
    ..collapse = scope?.collapse ?? const TopBarCollapse()
    ..headers = scope?.headers
    ..following = followsMotion(context);
}

class _RenderPinnedHeader({
  required var double _top,
  required var TopBarCollapse _collapse,
  required var PinnedHeaders? _headers,
}) extends RenderSliverSingleBoxAdapter with RenderMotionFollowMixin {
  this {
    _hearRow();
  }

  final _fade = LayerHandle<OpacityLayer>();

  /// Those of its scroll view it is one of, or null.
  PinnedHeaders? get headers => _headers;
  set headers(PinnedHeaders? value) {
    if (identical(value, _headers)) return;
    if (attached) {
      _headers?._count--;
      value?._count++;
    }
    _headers = value;
  }

  /// The line's distance from the viewport's top with the content at rest.
  double get top => _top;
  set top(double value) {
    if (value == _top) return;
    _top = value;
    markNeedsLayout();
  }

  /// How far the line rises as the content scrolls.
  TopBarCollapse get collapse => _collapse;
  set collapse(TopBarCollapse value) {
    if (value == _collapse) return;
    _collapse = value;
    _hearRow();
    markNeedsLayout();
  }

  void _hearRow() => motionFollow.hear([
    if (_collapse.rowAway case final away?) (away, markNeedsLayout),
  ]);

  /// Where the header pins at the last layout, from the viewport's top.
  double line = 0;

  /// Where it pins as the scroll view stands now.
  double get lineNow {
    final viewport = RenderAbstractViewport.maybeOf(this);
    final scrolled = viewport is RenderViewportBase
        ? viewport.offset.pixels
        : 0.0;
    return _top - _collapse.riseAt(scrolled);
  }

  /// Where the header's place in the list stands at the last layout, from
  /// the viewport's top.
  double natural = 0;

  /// Whether the header stood pinned at the last layout: its place had
  /// passed the line.
  bool get pinned => natural < line;

  /// What has the header drawn over the band it is near, or null.
  PinnedHeaders? get nearBand => _nearBand;
  PinnedHeaders? _nearBand;
  set nearBand(PinnedHeaders? value) {
    if (identical(value, _nearBand)) return;
    _nearBand?._over?.markNeedsPaint();
    _nearBand = value;
    if (attached) markNeedsPaint();
  }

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
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _headers?._count++;
  }

  @override
  void detach() {
    _headers?._count--;
    nearBand?._forget(this);
    super.detach();
  }

  @override
  void markNeedsPaint() {
    super.markNeedsPaint();
    nearBand?._over?.markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (nearBand?._over != null) return;
    paintHeader(context, offset, opacity: _opacity);
  }

  /// Draws the header at [opacity], whoever draws it.
  void paintHeader(
    PaintingContext context,
    Offset offset, {
    required double opacity,
  }) {
    final child = this.child;
    if (child == null || !geometry!.visible || opacity <= 0) {
      _fade.layer = null;
      return;
    }
    if (opacity >= 1) {
      _fade.layer = null;
      context.paintChild(child, offset);
      return;
    }
    _fade.layer = context.pushOpacity(
      offset,
      Color.getAlphaFromOpacity(opacity),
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
    if (_pinned case final pinned?) _headers?._forget(pinned);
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

  // Null where the scroll view keeps some of it, or [headers] still hears of
  // its header as pinned.
  _Away? get _away {
    final length = geometry?.scrollExtent;
    if (length == null) return null;
    final (scrolled, line) = (constraints.scrollOffset, _pinned?.lineNow);
    if (scrolled > 0) {
      if (scrolled + constraints.cacheOrigin < length) return null;
      final past = scrolled - length - gap;
      return line == null || line + past >= 0 ? _Away.before : null;
    }
    if (constraints.remainingCacheExtent > precisionErrorTolerance) return null;
    return line == null || constraints.viewportMainAxisExtent >= line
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
            !(_left == _Away.after && SliverJumpList.landsEndIn(this))) {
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
    final holds = pinned.pinned && end > pinned.line;
    // A soft band reaches past the line.
    final isNear =
        holds ||
        !pinned.pinned &&
            pinned.natural - pinned.line < GlassScrollEdgeBand.softReach;
    if (isNear) {
      _headers?._report(pinned, holds ? height : 0);
    } else {
      _headers?._forget(pinned);
    }
  }
}
