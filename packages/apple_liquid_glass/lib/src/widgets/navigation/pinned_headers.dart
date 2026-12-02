import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Where the section headers a scroll view pins stand, and what they tell
/// the top edge effect: a `GlassContentScroll` gives it to its scroll view.
///
/// UIKit pins a plain list's section header at the bar's far edge, which
/// rises as a large title collapses, and grows the bar's band by the
/// header's height while a header is pinned (list passport).
@internal
class PinnedHeaderScope extends InheritedWidget {
  /// Pins headers [top] points down the scroll view, rising by up to
  /// [collapse] as the content scrolls, and tells [headers] of them.
  const PinnedHeaderScope({
    required this.top,
    required this.collapse,
    required this.headers,
    required super.child,
    super.key,
  });

  /// The distance from the scroll view's top to the bar's far edge with
  /// the content at rest.
  final double top;

  /// How far the bar's far edge rises as the content scrolls: its large
  /// title and stacked search field going away.
  final double collapse;

  /// Where pinned headers tell the band how far past the bar they reach.
  final PinnedHeaders headers;

  /// Where a header pins with the content scrolled [scrolled] points: at
  /// the bar's far edge.
  double lineAt(double scrolled) => top - scrolled.clamp(0.0, collapse);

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
final class PinnedHeaders extends ValueNotifier<double> {
  /// Creates the registry with no header pinned.
  PinnedHeaders() : super(0);

  final Map<Object, double> _heights = {};

  /// [header] is pinned [height] points tall, or no longer pinned at 0.
  void report(Object header, double height) {
    if (height > 0) {
      _heights[header] = height;
    } else {
      _heights.remove(header);
    }
    value = _heights.values.fold(0, math.max);
  }
}
