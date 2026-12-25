import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// Lets what scrolls in [child] come to rest where nothing shows it: in a tab
/// not [shown], and on a page another covers.
///
/// Flutter mutes both ([TickerMode]), and a muted scroll keeps its time but
/// moves nothing: a list left in the middle of a glide would show where it was
/// left in the first frame it is seen again, and the glide's end in the next.
///
/// A tab that is no longer [shown] runs until its scrolls have ended, for five
/// seconds at most. A page is muted from above, by the overlay it lies in: its
/// glides go to their ends at once. A scroll an app drives on a covered page
/// (`ScrollController.animateTo`) tells nobody where it ends, and stays as
/// Flutter has it.
@internal
class const UnseenScrolls({
  required final Widget child,

  /// Whether [child] is on the screen as far as its parent knows: its tickers
  /// run then, and past it until its scrolls have ended.
  final bool shown = true,
  super.key,
}) extends StatefulWidget {
  /// Ends the scrolls of [child] unseen.
  this;

  @override
  State<UnseenScrolls> createState() => _UnseenScrollsState();
}

class _UnseenScrollsState() extends State<UnseenScrolls> {
  // Longer than any glide of UIKit's or Android's physics.
  static const double _longest = 5;

  final _scrolling = <ScrollableState, _Course>{};
  VoidCallback? _cancelOutlast;
  bool _followed = true;

  bool get _outlasts => _cancelOutlast != null;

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

  @override
  void didUpdateWidget(UnseenScrolls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shown == widget.shown) return;
    _cancelOutlast?.call();
    _cancelOutlast = null;
    _scrolling.removeWhere((scrollable, _) => !scrollable.mounted);
    if (widget.shown || _scrolling.isEmpty) return;
    final clock = MotionClockScope.of(context);
    _cancelOutlast = clock.schedule(clock.now + _longest, (_) => _mute());
  }

  @override
  void dispose() {
    _cancelOutlast?.call();
    super.dispose();
  }

  void _mute() {
    if (!mounted || !_outlasts) return;
    _cancelOutlast?.call();
    setState(() => _cancelOutlast = null);
  }

  void _endGlides() {
    if (!mounted || _followed) return;
    for (final MapEntry(key: scrollable, value: course)
        in _scrolling.entries.toList()) {
      if (!scrollable.mounted) continue;
      final position = scrollable.position;
      final speed = course.speed;
      // Only what a user set going and holds no more: an app's own scroll
      // ends where the app says, which nothing here hears.
      if (speed == null ||
          position.userScrollDirection == ScrollDirection.idle) {
        continue;
      }
      final glide = position.physics.createBallisticSimulation(position, speed);
      position.jumpTo(
        (glide?.x(60) ?? position.pixels).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
    }
    _scrolling.clear();
  }

  bool _heard(ScrollNotification notification) {
    final scrollable = notification.context
        ?.findAncestorStateOfType<ScrollableState>();
    if (scrollable == null) return false;
    if (notification is ScrollStartNotification) {
      _scrolling[scrollable] = _Course();
    } else if (notification is ScrollUpdateNotification) {
      _scrolling[scrollable]?.goesOn(notification);
    } else if (notification is ScrollEndNotification &&
        _scrolling.remove(scrollable) != null &&
        _outlasts &&
        _scrolling.isEmpty) {
      // After the frame: a scroll may end in a layout, where nothing builds.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrolling.isEmpty) _mute();
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: _heard,
        child: TickerMode(
          enabled: widget.shown || _outlasts,
          child: widget.child,
        ),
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
    final at =
        scheduler.currentFrameTimeStamp.inMicroseconds /
        Duration.microsecondsPerSecond;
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
}
