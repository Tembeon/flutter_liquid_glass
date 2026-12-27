import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/clock_seconds.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// Ends the glides of what scrolls in [child] where nothing shows it any more:
/// in a tab out of sight, and on a page another covers.
///
/// Flutter mutes both ([TickerMode]), and a muted scroll keeps its time but
/// moves nothing: a list left in the middle of a glide would show where it was
/// left in the first frame it is seen again, and the glide's end in the next.
/// Its glide goes to its end at once instead, as soon as it is muted.
///
/// A scroll an app drives (`ScrollController.animateTo`) tells nobody where it
/// ends, and stays as Flutter has it, as does a list a finger still holds.
@internal
class const UnseenScrolls({
  required final Widget child,
  super.key,
}) extends StatefulWidget {
  /// Ends the glides of [child] unseen.
  this;

  @override
  State<UnseenScrolls> createState() => _UnseenScrollsState();
}

class _UnseenScrollsState() extends State<UnseenScrolls> {
  // What scrolls now.
  final _scrolling = <ScrollableState, _Course>{};
  bool _followed = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final follows = followsMotion(context);
    if (_followed && !follows && _scrolling.isNotEmpty) {
      // After the frame: a list that moves tells its listeners, which build.
      WidgetsBinding.instance.addPostFrameCallback((_) => _endGlides());
    }
    _followed = follows;
  }

  void _endGlides() {
    if (!mounted || _followed) return;
    final scrolling = _scrolling.entries.toList();
    _scrolling.clear();
    for (final MapEntry(key: scrollable, value: course) in scrolling) {
      if (!scrollable.mounted) continue;
      final position = scrollable.position;
      if (!course.glides(position)) continue;
      final glide = position.physics.createBallisticSimulation(
        position,
        course.speed!,
      );
      position.jumpTo(
        (glide?.x(60) ?? position.pixels).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
    }
  }

  bool _heard(ScrollNotification notification) {
    final scrollable = notification.context
        ?.findAncestorStateOfType<ScrollableState>();
    if (scrollable == null) return false;
    switch (notification) {
      case ScrollStartNotification():
        // One that goes in the middle of a scroll tells no end of it.
        _scrolling.removeWhere((each, _) => !each.mounted);
        _scrolling[scrollable] = _Course();
      case ScrollUpdateNotification():
        _scrolling[scrollable]?.goesOn(notification);
      case ScrollEndNotification():
        _scrolling.remove(scrollable);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: _heard,
        child: widget.child,
      );
}

// How fast a scroll glides, by what its frames move it: Flutter tells its
// notifications a speed only where a finger lets go.
class _Course() {
  double _at = 0;
  double _pixels = 0;
  bool _glides = false;
  // The speeds between its last three frames, the later one last.
  double? _before;
  double? _speed;

  void goesOn(ScrollUpdateNotification notification) {
    final scheduler = SchedulerBinding.instance;
    final glided = _glides;
    _glides =
        notification.dragDetails == null &&
        scheduler.schedulerPhase == SchedulerPhase.transientCallbacks;
    if (!_glides) {
      _before = _speed = null;
      return;
    }
    final at = scheduler.currentFrameTimeStamp.inClockSeconds;
    final pixels = notification.metrics.pixels;
    if (glided && at > _at) {
      _before = _speed;
      _speed = (pixels - _pixels) / (at - _at);
    }
    _at = at;
    _pixels = pixels;
  }

  /// In logical pixels a second at its last frame, half a frame past the last
  /// it was measured over; null under a finger, and before it shows.
  double? get speed => switch ((_before, _speed)) {
    (final before?, final speed?) => speed + (speed - before) / 2,
    (_, final speed) => speed,
  };

  /// Whether it is a glide a user set [position] going on, and holds no more:
  /// on the way they went, or where the physics draws it, back from past an
  /// edge or to a page. One an app drives the other way is not.
  bool glides(ScrollPosition position) {
    final speed = this.speed;
    if (speed == null || speed == 0) return false;
    return switch (position.userScrollDirection) {
      ScrollDirection.idle => false,
      ScrollDirection.reverse when speed > 0 => true,
      ScrollDirection.forward when speed < 0 => true,
      _ => position.physics.createBallisticSimulation(position, 0) != null,
    };
  }
}
