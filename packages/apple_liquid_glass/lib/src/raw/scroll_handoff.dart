import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// A container a finger moves through the scroll view inside it, as a sheet
/// or a zoomed page moves: what that scroll view's drags ask of it.
///
/// A delta is the scroll's user offset: positive where the finger moves
/// toward the content's start, down on a list that starts at its top.
@internal
abstract interface class ScrollHandoff() {
  /// Whether a drag of the scroll view at [position] that the container
  /// does not hold yet moves the container by [delta] in place of the
  /// content; [begins] for the drag's first move.
  bool takes(ScrollPosition position, double delta, {required bool begins});

  /// Whether the container goes on holding a drag it holds as the finger
  /// moves by [delta]; once it lets go, the content scrolls by [delta].
  bool keeps(double delta);

  /// Moves the container by [delta] of a drag it holds; false once the
  /// container no longer follows the drag.
  bool dragBy(double delta);

  /// The drag the container held ended at [velocity], the scroll's, in
  /// pixels a second: 0 when it was cancelled or handed back to the content.
  void release(double velocity);

  /// The drag the container held is gone while its finger may still be down:
  /// the app scrolled the scroll view under it, or took it away. No finger let
  /// go, so the container does nothing a release decides, such as closing.
  void cancel();

  /// Whether a scroll view whose content fits still takes drags, to hand
  /// them on.
  bool get takesShortContent;
}

/// The controller of the scroll views inside a [ScrollHandoff]: their
/// drags move the container where it takes them.
@internal
class ScrollHandoffController(final ScrollHandoff handoff)
    extends ScrollController {
  bool _disposed = false;

  // A scroll view that goes under the finger lets the container go.
  void _dropped() {
    // After the frame: the tree is locked while it drops the scroll view, and
    // what hears of the end may rebuild it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) handoff.cancel();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _HandoffPosition(
    controller: this,
    physics:
        physics is NeverScrollableScrollPhysics || !handoff.takesShortContent
        ? physics
        : physics.applyTo(const AlwaysScrollableScrollPhysics()),
    context: context,
    oldPosition: oldPosition,
  );
}

class _HandoffPosition({
  required final ScrollHandoffController controller,
  required super.physics,
  required super.context,
  super.oldPosition,
}) extends ScrollPositionWithSingleContext {
  ScrollHandoff get handoff => controller.handoff;

  // Whether the container follows this position's drag.
  bool _holds = false;
  bool _begins = false;

  // A scroll view makes its position anew when its physics or its scroll
  // behavior change, and the drag goes on in the new one.
  @override
  void absorb(ScrollPosition other) {
    super.absorb(other);
    if (other is! _HandoffPosition || other.controller != controller) return;
    _holds = other._holds;
    _begins = other._begins;
    other._holds = false;
  }

  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    _begins = true;
    return super.drag(details, dragCancelCallback);
  }

  @override
  void applyUserOffset(double delta) {
    final begins = _begins;
    if (delta != 0) _begins = false;
    if (_holds && !handoff.keeps(delta)) {
      _letGo(0);
      super.applyUserOffset(delta);
      return;
    }
    if (_holds || handoff.takes(this, delta, begins: begins)) {
      _holds = handoff.dragBy(delta);
      return;
    }
    super.applyUserOffset(delta);
  }

  @override
  void goBallistic(double velocity) {
    if (_holds) {
      _letGo(velocity);
      super.goBallistic(0);
      return;
    }
    super.goBallistic(velocity);
  }

  // A scroll the app starts under the finger ends the drag without
  // [goBallistic].
  @override
  void beginActivity(ScrollActivity? newActivity) {
    if (_holds) {
      _holds = false;
      handoff.cancel();
    }
    super.beginActivity(newActivity);
  }

  void _letGo(double velocity) {
    if (!_holds) return;
    _holds = false;
    handoff.release(velocity);
  }

  @override
  void dispose() {
    if (_holds) controller._dropped();
    super.dispose();
  }
}
