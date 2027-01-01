import 'package:meta/meta.dart';

/// Whether a zoom on its way back into a source goes along with that or flies
/// to it.
///
/// It goes along with the source in the frame of its move and by all of it,
/// whatever moves it: a scroll, its list as that places its rows anew, at once
/// or by an animation, or the page below as that comes back to its size. So the
/// zoom is always as far from its source as on one that stays. To a size the
/// source is laid out at anew the zoom's springs take it.
///
/// They take it as well to a source that is elsewhere without a move: where the
/// frame it sets off in lays it out, in which an app may change its list too,
/// where another thing shows it from then on, and where it shows again after
/// nothing did.
///
/// Measured on iOS: a list that scrolls, or places its rows anew at once or by
/// an animation, and the page below. NEAR, ours: where the zoom flies.
@internal
final class SourceRide() {
  bool _shows = false;
  Object? _look;
  double _leftAt = double.infinity;
  double _rideFrom = double.infinity;

  /// The zoom sets off back at [t].
  void setOff(double t) {
    _leftAt = t;
    _rideFrom = double.infinity;
  }

  /// The zoom's motion has come to [t]: the frame it sets off in is the first
  /// one after that.
  void advanced(double t) {
    if (_rideFrom.isInfinite && t >= _leftAt) _rideFrom = t;
  }

  /// Whether [look], which shows the source now, is another than the last time
  /// the zoom was told where that is.
  bool isAnother(Object? look) => look != _look;

  /// Whether the zoom goes along with its source at [t] to where that [shows]
  /// [look] now, one for as long as it is the same, or flies there.
  bool goesAlong(double t, {required bool shows, required Object? look}) {
    final along = t > _rideFrom && shows && _shows && look == _look;
    _shows = shows;
    _look = look;
    return along;
  }
}
