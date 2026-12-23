import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// A controller an app gives a control, the zone whose states go there, or
/// null for a control that takes no input, and whether the control is
/// enabled.
typedef ZoneStatesFollow<T extends Object> = ({
  WidgetStatesController controller,
  T? zone,
  bool enabled,
});

/// Shows the states of zones in the states controllers the apps of their
/// controls give, such as an alert's actions or a menu's rows: pressed,
/// hovered, focused and dragged as each zone's input holds them, or disabled
/// alone while its control is not enabled.
///
/// It writes a controller only when what it shows there changes, and a state
/// the app keeps there, such as selected or error, stays. A controller whose
/// zone left loses what it showed; one the app swapped out for another on the
/// same zone is left as it was, so the app may dispose it at once. None is
/// ever disposed here.
@internal
class ZoneStatesMirror<T extends Object>(final InputZonesController<T> _zones) {
  /// Creates a mirror of the zones of [_zones].
  this;

  final Map<WidgetStatesController, _ZoneMirror> _followed = Map.identity();

  /// Shows each of [follows] in its controller, and stops following every
  /// controller it no longer names: one whose zone left loses what it showed.
  /// A controller named twice follows its first.
  void update(Iterable<ZoneStatesFollow<T>> follows) {
    final named = Set<WidgetStatesController>.identity();
    final zones = <Object?>{};
    for (final follow in follows) {
      if (!named.add(follow.controller)) continue;
      zones.add(follow.zone);
      final mirror = _followed[follow.controller] ??= _ZoneMirror(
        follow.controller,
      );
      mirror.enabled = follow.enabled;
      if (mirror.zone != follow.zone) {
        mirror.listenTo(
          follow.zone,
          switch (follow.zone) {
            final zone? => _zones.states(zone),
            null => null,
          },
        );
      }
      mirror.write();
    }
    _followed.removeWhere((controller, mirror) {
      if (named.contains(controller)) return false;
      final swapped = zones.contains(mirror.zone);
      mirror.listenTo(null, null);
      if (!swapped) mirror.show(const {});
      return true;
    });
  }

  /// Stops following every zone, as the host goes; a controller that shows a
  /// press loses it ([endPress]).
  void dispose() {
    for (final mirror in _followed.values) {
      mirror.listenTo(null, null);
      endPress(mirror.controller, shown: mirror._written);
    }
    _followed.clear();
  }
}

class _ZoneMirror(final WidgetStatesController controller) {
  bool enabled = true;
  Object? zone;
  ValueListenable<Set<WidgetState>>? _source;
  Set<WidgetState> _written = const {};

  void listenTo(Object? zone, ValueListenable<Set<WidgetState>>? source) {
    _source?.removeListener(write);
    this.zone = zone;
    _source = source?..addListener(write);
  }

  void write() => show(
    enabled
        ? {
            for (final state in _source?.value ?? const <WidgetState>{})
              if (state != WidgetState.disabled &&
                  state != WidgetState.selected)
                state,
          }
        : const {WidgetState.disabled},
  );

  void show(Set<WidgetState> shown) {
    final next = {
      for (final state in controller.value)
        if (!_written.contains(state)) state,
      ...shown,
    };
    _written = shown;
    if (!setEquals(next, controller.value)) controller.value = next;
  }
}

/// Ends the press that [controller] holds of a zone gone with its host, if the
/// host [shown] it there.
///
/// The zone's press ends as it goes, but it says so after the frame, when no
/// one follows it any more. A controller its app disposed with the host is
/// left alone.
@internal
void endPress(
  WidgetStatesController controller, {
  required Set<WidgetState> shown,
}) {
  final press = shown.intersection(const {
    WidgetState.pressed,
    WidgetState.dragged,
  });
  if (press.isEmpty) return;
  // After the frame: the tree is locked while it drops the host, and what
  // hears the controller may rebuild it.
  SchedulerBinding.instance.addPostFrameCallback((_) {
    if (_isDisposed(controller)) return;
    final states = controller.value.difference(press);
    if (!setEquals(states, controller.value)) controller.value = states;
  });
}

// Whether the app disposed [controller], known in debug builds alone: a write
// to one is an error there and unheard in a release build.
bool _isDisposed(WidgetStatesController controller) {
  try {
    return !ChangeNotifier.debugAssertNotDisposed(controller);
  } on Object {
    return true;
  }
}
