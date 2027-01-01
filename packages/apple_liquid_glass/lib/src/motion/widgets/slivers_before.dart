import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/widgets/scroll_back.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

typedef _Slivers =
    ContainerRenderObjectMixin<
      RenderSliver,
      ContainerParentDataMixin<RenderSliver>
    >;

/// The slivers of a scroll view, or of a [RenderSliverMainAxisGroup] in one, as
/// the last frame left them.
///
/// Whole slivers that come or go before what shows leave it where it is, and
/// the scroll goes along, as it does where rows of a list come and go there.
/// The framework leaves the offset, and the page jumps. At the start of the
/// page nothing is held, and what comes there shows. A sliver of the framework
/// does not ask: what shows stays where a list of this package comes after the
/// change.
///
/// Measured on the iOS 27.3 simulator (lists passport, "Sections and rows that
/// come or go out of view, and last rows that go"): what shows stays to the
/// point, at rest, under a finger and in a fling, and the offset takes the
/// height in one step.
@internal
final class SliversBefore._(final _Slivers _around) {
  static final _all = Expando<SliversBefore>();

  List<_Place> _places = [];

  // The [_places] by their slivers, in a frame that found others here.
  Map<RenderSliver, _Place>? _known;

  // Those others.
  final Map<RenderSliver, _Place> _came = Map.identity();

  bool _isOpen = false;

  // Of a scroll view: where the last frame left the scroll, and how far this
  // one has taken it along.
  double _scrolled = 0;
  double _taken = 0;

  /// How far the scroll has to go for [sliver] to stay where it is in the view,
  /// now that the slivers before it are laid out.
  static double takeAlong(RenderSliver sliver) {
    final view = RenderAbstractViewport.maybeOf(sliver);
    if (view is! RenderViewport ||
        sliver.constraints.growthDirection != GrowthDirection.forward) {
      return 0;
    }
    final scroll = _all[view] ??= SliversBefore._(view);
    final scrolled = math.min(
      scroll._scrolled,
      _scrollOf(view) - scroll._taken,
    );
    var by = 0.0;
    var within = sliver;
    for (;;) {
      final above = within.parent;
      if (above is _Slivers &&
          (above is RenderViewport || above is RenderSliverMainAxisGroup)) {
        final slivers = (_all[above] ??= SliversBefore._(above)).._open();
        if (scrolled > 0) by += slivers._moved(within, scrolled);
      }
      if (above is! RenderSliver) break;
      within = above;
    }
    if (by == 0) return 0;
    scroll._taken += by;
    ScrollBack.along(view, by);
    return by;
  }

  static double _scrollOf(RenderViewport view) =>
      view.offset.pixels -
      view.anchor *
          switch (view.axis) {
            Axis.vertical => view.size.height,
            Axis.horizontal => view.size.width,
          };

  RenderSliver? get _first => switch (_around) {
    RenderViewport(:final center) => center,
    _Slivers(:final firstChild) => firstChild,
  };

  void _open() {
    if (_isOpen) return;
    _isOpen = true;
    // After the frame: what it left behind is noted for the next one.
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => _close(),
      debugLabel: 'SliversBefore.close',
    );
    var at = 0;
    var sliver = _first;
    while (sliver != null &&
        at < _places.length &&
        identical(sliver, _places[at].sliver)) {
      sliver = _around.childAfter(sliver);
      at++;
    }
    if (at == _places.length) return;
    _known = Map.identity()
      ..addEntries(_places.map((place) => MapEntry(place.sliver, place)));
  }

  void _close() {
    _isOpen = false;
    _known = null;
    _came.clear();
    _taken = 0;
    if (!_around.attached) {
      _places = [];
      return;
    }
    var start = 0.0;
    switch (_around) {
      case final RenderViewport view:
        _scrolled = _scrollOf(view);
      case final RenderSliver group:
        start = group.constraints.precedingScrollExtent;
    }
    var at = 0;
    for (
      var sliver = _first;
      sliver != null;
      sliver = _around.childAfter(sliver)
    ) {
      if (at == _places.length) {
        _places.add(_Place(sliver));
      } else if (!identical(sliver, _places[at].sliver)) {
        _places[at] = _Place(sliver);
      }
      _places[at]
        ..start = start
        ..now = start
        ..length = _lengthOf(sliver)
        ..taken = 0;
      start += _places[at++].length;
    }
    _places.length = at;
  }

  static double _lengthOf(RenderSliver sliver) =>
      sliver.geometry?.scrollExtent ?? 0;

  // How much further than the scroll has gone along with them those that came
  // and went before [within] have moved what shows, which was [scrolled] on.
  double _moved(RenderSliver within, double scrolled) {
    final to = _known?[within];
    if (to == null) return 0;
    var by = 0.0;
    var grown = 0.0;
    for (final place in _places) {
      place.now = place.start + grown;
      if (identical(place, to)) break;
      if (identical(place.sliver.parent, _around)) {
        grown += _lengthOf(place.sliver) - place.length;
      } else {
        final before = clampDouble(scrolled - place.now, 0, place.length);
        by += place.take(-before);
      }
    }
    final came = <_Place>[];
    for (var sliver = _first!; ; sliver = _around.childAfter(sliver)!) {
      final was = _known![sliver];
      if (was == null) {
        came.add(
          (_came[sliver] ??= _Place(sliver))..length = _lengthOf(sliver),
        );
        continue;
      }
      final isBefore = was.now <= scrolled;
      for (final place in came) {
        by += place.take(isBefore ? place.length : 0);
      }
      came.clear();
      if (identical(sliver, within)) return by;
    }
  }
}

class _Place(final RenderSliver sliver) {
  /// Where it started in the scroll view, and how long it was there.
  double start = 0;
  double length = 0;

  /// Where it would start by now, had none come or gone before it.
  double now = 0;

  /// How far the scroll has gone along with it in this frame.
  double taken = 0;

  /// What is left to go until that is [to].
  double take(double to) {
    final by = to - taken;
    taken = to;
    return by;
  }
}
