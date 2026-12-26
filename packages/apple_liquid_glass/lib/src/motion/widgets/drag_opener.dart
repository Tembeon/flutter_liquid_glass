import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass/src/motion/widgets/haptics.dart';
import 'package:apple_liquid_glass/src/motion/widgets/input_target.dart';
import 'package:apple_liquid_glass/src/motion/widgets/mouse_target.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Whether what a drag carries opens the controls below.
@internal
class const SpringScope({
  /// Whether these things do.
  required final bool Function(List<Object> items) opens,
  required super.child,
  super.key,
}) extends InheritedWidget {
  // It is read as something is held over a control.
  @override
  bool updateShouldNotify(SpringScope oldWidget) => false;
}

/// Opens what a carried thing is held over: a place that says so
/// ([DropSite.opens]), or a control below a [SpringScope] by a tap of its own.
@internal
final class DragOpener(final DragSession _session) {
  // How long a thing is held over a place until it opens. Not measured.
  static const double _dwell = 0.8;

  // How far a finger goes on a control and still rests. Not measured.
  static const double _rest = 10;

  // What opens once the finger has rested: a place or a control, and where the
  // finger has rested since.
  Object? _opener;
  Offset _rested = Offset.zero;
  VoidCallback? _cancel;

  // The control asked about last, and whether the app lets it open.
  InputTarget? _asked;
  bool _askedOpens = false;

  /// The finger is over [site], with [hits] under it: that place opens once it
  /// has rested, or a control does that a tap opens, where the app lets it. A
  /// list has its own use for a finger that rests.
  void over(DropSite? site, HitTestResult hits) {
    final finger = _session.finger;
    final control = site == null || site.opens == null && !site.keepsPlaces
        ? _controlIn(hits)
        : null;
    final opener = site?.opens != null ? site : control;
    final moved = control != null && (finger - _rested).distance >= _rest;
    if (identical(opener, _opener) && !moved) return;
    stop();
    _opener = opener;
    _rested = finger;
    if (opener == null) return;
    final clock = _session.clock;
    _cancel = clock.schedule(clock.now + _dwell, (_) {
      _cancel = null;
      if (!_session.isHeld) return;
      _session.play(MotionHaptic.lightImpact);
      control != null ? _press() : tellApp(() => site!.opens?.call());
    });
  }

  /// [site] left the tree.
  void gone(DropSite site) {
    if (identical(site, _opener)) stop();
  }

  /// Waits for nothing any more.
  void stop() {
    _opener = null;
    _cancel?.call();
    _cancel = null;
  }

  InputTarget? _controlIn(HitTestResult hits) {
    for (final entry in hits.path) {
      if (entry.target case MouseTarget(:final mouseTarget?)
          when mouseTarget.acts && mouseTarget.enabled) {
        if (!identical(mouseTarget, _asked)) {
          final scope = mouseTarget.context
              .getInheritedWidgetOfExactType<SpringScope>();
          _asked = mouseTarget;
          _askedOpens =
              scope != null &&
              askApp(() => scope.opens(_session.items), otherwise: false);
        }
        return _askedOpens ? mouseTarget : null;
      }
    }
    return null;
  }

  // The ids of the engine's own touches count up from zero.
  static int _pressed = 0x40000000;

  // Taps what lies under the finger, as another finger would, at the times of
  // the frames it is called in.
  void _press() {
    final binding = GestureBinding.instance;
    final scheduler = SchedulerBinding.instance;
    final hits = HitTestResult();
    final (id, at) = (_pressed++, _session.finger);
    final viewId = _session.places.view.viewId;
    final clock = _session.clock;
    binding.hitTestInView(hits, at, viewId);
    binding.dispatchEvent(
      PointerDownEvent(
        viewId: viewId,
        timeStamp: scheduler.currentSystemFrameTimeStamp,
        pointer: id,
        position: at,
      ),
      hits,
    );
    // Long enough to be seen. Not measured.
    clock.schedule(clock.now + 0.12, (_) {
      binding.dispatchEvent(
        PointerUpEvent(
          viewId: viewId,
          timeStamp: scheduler.currentSystemFrameTimeStamp,
          pointer: id,
          position: at,
        ),
        hits,
      );
    });
  }
}
