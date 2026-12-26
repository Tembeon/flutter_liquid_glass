import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass/src/motion/widgets/edge_scroll.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Scrolls the scroll views a carried thing is held at an end of, one for each
/// axis.
@internal
final class DragScroller(
  final DragSession _session, {

  // Where the thing was lifted.
  required final BuildContext _from,
}) {
  // How much of a thing, around the finger, comes to an end. Not measured.
  static const double _reachAtEdge = 88;

  final Map<ScrollableState, MotionEdgeScroll> _scrolls = {};

  /// The finger is over what [path] holds, the targets of its hit test.
  void at(Map<Object, int> path) {
    final DragSession(:site, :places, :lead, :finger) = _session;
    final around = <ScrollableState>{};
    final axes = <Axis>{};
    void walk(BuildContext context) {
      var scrollable = context.findAncestorStateOfType<ScrollableState>();
      while (scrollable != null) {
        final axis = axisDirectionToAxis(scrollable.axisDirection);
        final box = scrollable.context.findRenderObject();
        if (path.containsKey(box) &&
            scrollable.position.maxScrollExtent >
                scrollable.position.minScrollExtent &&
            axes.add(axis)) {
          around.add(scrollable);
        }
        scrollable = scrollable.context
            .findAncestorStateOfType<ScrollableState>();
      }
    }

    // The innermost first: that of the place it is over, or of any place whose
    // scroll view it is over.
    if (site != null && site.mounted) walk(site.context);
    for (final site in places.sites) {
      if (_session.answeredBy(site)) walk(site.context);
    }
    if (_from.mounted) walk(_from);
    for (final gone
        in _scrolls.keys.where((s) => !around.contains(s)).toList()) {
      _scrolls.remove(gone)!.dispose();
    }
    // No more of it than a finger's surroundings: a tall card held in the
    // middle of a column scrolls nothing.
    final held = Rect.fromCenter(
      center: finger,
      width: math.min(lead.size.width, _reachAtEdge),
      height: math.min(lead.size.height, _reachAtEdge),
    );
    for (final scrollable in around) {
      (_scrolls[scrollable] ??= MotionEdgeScroll(
        scrollable: scrollable,
        onScrolled: _session.look,
      )).carry(held);
    }
  }

  /// Scrolls nothing any more.
  void stop() {
    for (final scroll in _scrolls.values) {
      scroll.dispose();
    }
    _scrolls.clear();
  }
}
