import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A zone whose states go to a controller an app gives its control: the
/// zone, the controller, and whether the control is enabled.
typedef ZoneStatesFollow<T extends Object> = ({
  T zone,
  WidgetStatesController controller,
  bool enabled,
});

/// Shows the states of zones in the states controllers the apps of their
/// controls give, such as an alert's actions or a menu's rows: pressed,
/// hovered, focused and dragged as each zone's input holds them, or disabled
/// alone while its control is not enabled.
///
/// It writes a controller only when what it shows there changes, and a state
/// the app keeps there, such as selected or error, stays. A controller it no
/// longer follows loses what it showed; none is ever disposed here.
@internal
class ZoneStatesMirror<T extends Object>(final InputZonesController<T> _zones) {
  /// Creates a mirror of the zones of [_zones].
  this;

  final Map<T, _ZoneMirror> _followed = {};

  /// Follows each zone of [follows] into its controller, and stops following
  /// every zone it no longer names.
  void update(Iterable<ZoneStatesFollow<T>> follows) {
    final named = <T>{};
    for (final follow in follows) {
      named.add(follow.zone);
      final mirror = _followed[follow.zone];
      if (mirror != null && identical(mirror.controller, follow.controller)) {
        mirror.enabled = follow.enabled;
        mirror.write();
        continue;
      }
      mirror?.release();
      _followed[follow.zone] = _ZoneMirror(
        _zones.states(follow.zone),
        follow.controller,
        enabled: follow.enabled,
      )..write();
    }
    _followed.removeWhere((zone, mirror) {
      if (named.contains(zone)) return false;
      mirror.release();
      return true;
    });
  }

  /// Stops following every zone without writing a controller, as the host
  /// goes.
  void dispose() {
    for (final mirror in _followed.values) {
      mirror.stop();
    }
    _followed.clear();
  }
}

class _ZoneMirror(
  final ValueListenable<Set<WidgetState>> _source,
  final WidgetStatesController controller, {
  required var bool enabled,
}) {
  this {
    _source.addListener(write);
  }

  Set<WidgetState> _written = const {};

  void write() {
    final shown = enabled
        ? {
            for (final state in _source.value)
              if (state != WidgetState.disabled &&
                  state != WidgetState.selected)
                state,
          }
        : const {WidgetState.disabled};
    _show(shown);
  }

  void _show(Set<WidgetState> shown) {
    final next = {
      for (final state in controller.value)
        if (!_written.contains(state)) state,
      ...shown,
    };
    _written = shown;
    if (!setEquals(next, controller.value)) controller.value = next;
  }

  void release() {
    stop();
    _show(const {});
  }

  void stop() => _source.removeListener(write);
}
