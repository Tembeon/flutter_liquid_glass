import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

/// How a zoom on its way back into a source goes along with that, and how much
/// of a step of it the zoom flies on its own springs.
///
/// It goes along with a scroll in the frame of it, as the row it closes into
/// does. With what layout moves it goes along as [LayoutCarry] says: a source
/// that takes another place or size at once, as by a sort of its list, is flown
/// to, and one that a layout animates there is hardly trailed.
///
/// NEAR, ours: how iOS closes into a source that is placed elsewhere meanwhile
/// is not captured.
@internal
final class SourceRide() {
  SourceGeometry? _at;
  bool _lost = false;
  LayoutCarry _carry = const LayoutCarry();

  /// How much of its step to [geometry] at [t] the source took without the
  /// zoom: none while nothing shows it, which null says, and all of it as it
  /// shows again.
  Offset leftBy(double t, SourceGeometry? geometry) {
    if (geometry == null) {
      _lost = true;
      return Offset.zero;
    }
    final last = _at;
    final lost = _lost;
    _at = geometry;
    _lost = false;
    if (last == null) return Offset.zero;
    final step = geometry.rect.center - last.rect.center;
    if (lost) return step;
    // A scroll view does not take along what it pins, nor what it holds in
    // place as rows above that come and go.
    final laid = step + geometry.scrolled - last.scrolled;
    final moved = laid.distanceSquared < step.distanceSquared ? laid : step;
    final distance = moved.distance;
    if (distance < _none) return Offset.zero;
    final along = _carry.along(distance, t);
    _carry = _carry.went(along, t);
    return moved * (1 - along / distance);
  }

  // What rounding leaves of the scroll in a step that is all scroll.
  static const double _none = 1e-6;
}
