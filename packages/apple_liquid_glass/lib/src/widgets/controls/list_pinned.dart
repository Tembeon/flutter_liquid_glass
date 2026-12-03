import 'dart:math' as math;

import 'package:apple_liquid_glass/src/widgets/navigation/pinned_headers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A plain section's header that pins at the bar's far edge while its section
/// scrolls under it, as UIKit's plain table pins it.
///
/// It pins once it would pass the line, and its [PinnedListSection] pushes it
/// out with its last row and fades it.
///
/// Measured on the iOS 27.2 simulator (lists passport, "Recheck: grouped and
/// plain tables").
@internal
class PinnedListHeader extends SingleChildRenderObjectWidget {
  /// Pins [child] where [scope] says.
  const PinnedListHeader({
    required this.scope,
    required super.child,
    super.key,
  });

  /// The line the header pins at, or null for the scroll view's top.
  final PinnedHeaderScope? scope;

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

class _RenderPinnedHeader extends RenderSliverSingleBoxAdapter {
  _RenderPinnedHeader({required this._top, required this._collapse});

  final _fade = LayerHandle<OpacityLayer>();

  /// The line's distance from the viewport's top with the content at rest.
  double get top => _top;
  double _top;
  set top(double value) {
    if (value == _top) return;
    _top = value;
    markNeedsLayout();
  }

  /// How far the line rises as the content scrolls.
  double get collapse => _collapse;
  double _collapse;
  set collapse(double value) {
    if (value == _collapse) return;
    _collapse = value;
    markNeedsLayout();
  }

  /// Where the header pins at the last layout, from the viewport's top.
  double line = 0;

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
    final viewport = RenderAbstractViewport.maybeOf(this);
    final scrolled = viewport is RenderViewportBase
        ? viewport.offset.pixels
        : 0.0;
    line = _top - scrolled.clamp(0.0, _collapse);
    final start =
        constraints.viewportMainAxisExtent - constraints.remainingPaintExtent;
    natural = start - constraints.scrollOffset;
    final origin = math.max(natural, line) - start;
    final paintExtent = clampDouble(
      height,
      0,
      math.max(0, constraints.remainingPaintExtent - origin),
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

/// A plain section whose header pins: after laying its slivers out as a
/// `SliverMainAxisGroup` does, which pushes the pinned header up with the
/// section's end, it fades the header by how far it is pushed past the line,
/// over its height, and tells [headers] the header's height while it is pinned
/// and its section has not passed the line by [gap], the space before the next
/// section's header, as UIKit's band keeps the header's height until the next
/// header reaches the line.
///
/// Measured on the iOS 27.2 simulator (lists passport, "Recheck: grouped and
/// plain tables").
@internal
class PinnedListSection extends SliverMainAxisGroup {
  /// Lays out [slivers] as a section whose header pins.
  const PinnedListSection({
    required this.headers,
    required this.gap,
    required super.slivers,
    super.key,
  });

  /// What hears the height of the pinned header, or null.
  final PinnedHeaders? headers;

  /// The space before the next section's header.
  final double gap;

  @override
  RenderSliverMainAxisGroup createRenderObject(BuildContext context) =>
      _RenderPinnedSection(headers: headers, gap: gap);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSliverMainAxisGroup renderObject,
  ) => (renderObject as _RenderPinnedSection)
    ..headers = headers
    ..gap = gap;
}

class _RenderPinnedSection extends RenderSliverMainAxisGroup {
  _RenderPinnedSection({required this._headers, required this._gap});

  double get gap => _gap;
  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  PinnedHeaders? get headers => _headers;
  PinnedHeaders? _headers;
  set headers(PinnedHeaders? value) {
    if (identical(value, _headers)) return;
    _headers?.report(this, 0);
    _headers = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    super.performLayout();
    _RenderPinnedHeader? header;
    visitChildren(
      (child) => header ??= child is _RenderPinnedHeader ? child : null,
    );
    final pinned = header;
    if (pinned == null) return;
    final start =
        constraints.viewportMainAxisExtent - constraints.remainingPaintExtent;
    final top =
        start + (pinned.parentData! as SliverPhysicalParentData).paintOffset.dy;
    final height = pinned.geometry!.scrollExtent;
    final pushed = pinned.pinned ? math.max(0, pinned.line - top) : 0.0;
    pinned.opacity = height <= 0 ? 1 : clampDouble(1 - pushed / height, 0, 1);
    final end = start + geometry!.scrollExtent - constraints.scrollOffset;
    _headers?.report(
      this,
      pinned.pinned && end + gap > pinned.line ? height : 0,
    );
  }

  @override
  void detach() {
    _headers?.report(this, 0);
    super.detach();
  }
}
