import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/animation/frame_grid.dart';
import 'package:meta/meta.dart';

/// The time the binding's frame clock gives its frames and input events,
/// from the time stamps the scheduler and the input deliver.
///
/// A frame's time is its frame time stamp (so `timeDilation` and test pumps
/// apply), put on the display's frame grid ([FrameGrid]). While the clock
/// dozes or sleeps, the wait counts where the frame time stamps follow the
/// engine clock, as on a device: input stamped and changes made meanwhile
/// get the time an uninterrupted clock would give them, and so does the
/// frame that ends the wait, so a finger held still keeps its time. Under a
/// test's fake frame clock, which the engine clock does not follow, a
/// stopwatch the test fakes too counts a doze and a sleep: a finger that
/// moves a value by hand, which lets the clock sleep between two frames,
/// keeps its speed. The first frame after a change made between two frames
/// still starts where the change was made, as a ticker's does; after an input
/// it counts from the input, as a device's does and a gesture's timer in a
/// test: a finger that rests for a pump of 600 ms has held for 600 ms.
///
/// Input events are stamped at their own time stamp, moved onto the frame
/// clock by the pointer clock offset: UIKit's measured delays count from
/// the touch's time stamp. While the clock runs or dozes, an event's time is
/// the latest frame's time plus the time from that frame's time stamp to
/// the event's, usually a frame or two in the past. Events that arrive
/// before its first frame, or while it sleeps under a fake frame clock,
/// keep their spacing, measured by their own time stamps and slowed by
/// `timeDilation`, and are at least as far apart as the time the test let
/// pass; the first frame after the wake continues from the
/// latest of them, so the clock never runs backwards; where a build held that
/// frame up and they had overtaken it, it is drawn at the latest and time
/// counts from the frame's own stamp. A `timeDilation` set between two events
/// or frames counts from what was told last. An event whose time
/// stamp does not land within [maxEventAge] before the engine clock is
/// taken as happening one frame after its delivery. When the frame time
/// stamps run ahead of the engine clock by more than [maxFrameLead] or behind
/// it by more than [maxFrameDelay] (a test's fake frame clock), an event gets
/// the latest frame's time while the clock runs and the time a change gets
/// while it dozes, and the first frame after a wake continues from the latest
/// stamp itself.
///
/// It reads no scheduler: the stamps arrive as arguments, the engine clock,
/// the pointer clock offset, `timeDilation`, the frame rate and a stopwatch
/// through the functions it is given.
@internal
final class FrameTime({
  required final Duration Function() _engineNow,
  required final Duration Function() _pointerClockOffset,
  required final double Function() _dilation,
  required final double Function() _frameRate,
  required final Stopwatch? Function() _stopwatch,
}) {
  /// Creates the time map of a clock that reads the engine clock with
  /// `engineNow`, the pointer clock offset with `pointerClockOffset`,
  /// `timeDilation` with `dilation` and its frame rate with `frameRate`, and
  /// counts a wait the engine clock does not follow with a `stopwatch`: without
  /// one a doze counts real time and a sleep none.
  this;

  /// How far, in seconds, a frame's time stamp may run ahead of the engine
  /// clock at its callback for the two to count as one.
  static const double maxFrameLead = 0.05;

  /// How far, in seconds, a frame's time stamp may lie behind the engine clock
  /// at its callback for the two to count as one: a build that held the frame
  /// up makes it late, and the finger that moved on meanwhile keeps its speed.
  static const double maxFrameDelay = 1;

  /// The oldest an event's time stamp may be at its delivery, in seconds,
  /// for [stamp] to trust it: those that waited out a long build are.
  static const double maxEventAge = 1;

  late final FrameGrid _grid = FrameGrid(
    displayPeriod: () => 1 / _frameRate(),
  );
  double _base = 0;
  double _time = 0;
  double _tickTime = 0;
  bool _ticking = false;
  Duration? _advanced;
  Duration? _tickStamp;
  bool _stampsAgree = false;
  Duration? _stampFrom;
  double _stampTime = 0;
  Duration? _stampLast;
  Duration? _wakeFrom;
  // Whether the input that woke the clock says itself when it occurred.
  bool _wakeKnown = false;
  double _wakeTime = 0;
  // Whether the latest frame lies before what was told of input that had
  // overtaken it: it is drawn at that, and time counts from where it lies.
  bool _overtaken = false;
  Duration? _dozeStamp;
  Duration? _dozeSystemStamp;
  double _dozeTime = 0;
  Stopwatch? _dozeWatch;
  // The latest time told to a change or an input since the clock dozed, or the
  // latest frame's where that is later, and when that was by the engine clock.
  double _told = 0;
  Duration _toldAt = Duration.zero;
  // Whether that was a change in a frame the clock sat out: what it starts goes
  // on with the next frame, however long that one takes to come.
  bool _toldInFrame = false;
  // The timeDilation the time told last counts by, and whether it changed in
  // this wait.
  late double _slowness = _dilation();
  bool _slowed = false;
  // Under a fake frame clock: what the time was when the clock last woke or
  // heard an input, and the time the test let pass since.
  double _heldTime = 0;
  Stopwatch? _heldWatch;
  // Whether that was an input, from which the next frame counts.
  bool _heard = false;
  bool _asleep = false;
  // The latest frame before the clock fell asleep: what is read or changed
  // later in that frame takes its time.
  Duration? _sleptIn;

  /// The time of the latest frame, or of the latest input stamped while
  /// the clock sleeps, in seconds.
  double get time => _time;

  /// The frames' period in seconds: the display's before steady frames.
  double get period => _grid.period;

  /// How long ago, in seconds by the engine clock, the latest frame's vsync
  /// was, or 0 where the frame time stamps do not follow that clock.
  double get age {
    final tick = _tickStamp;
    if (!_stampsAgree || tick == null) return 0;
    return math.max<double>(0, (_engineNow() - tick).inMicroseconds / 1e6);
  }

  /// The frame stamp the clock's frames count from, or null before its
  /// first frame; a clock that starts inside a frame sets it to that frame's
  /// stamp, so its next frame already moves by a frame.
  Duration? origin;

  /// A frame stamped [frameStamp] by the scheduler and [systemStamp] by the
  /// engine; a second call with the same stamps changes nothing.
  void advance(Duration frameStamp, Duration systemStamp) {
    final start = origin ??= frameStamp;
    // The first frame after a hot reload or a timeDilation set has the
    // scheduler's stamp of the last one before it, and its own of the engine.
    final newEpoch = frameStamp == _advanced;
    if (newEpoch && systemStamp == _tickStamp && _dozeStamp == null) return;
    _followDilation();
    _advanced = frameStamp;
    final seconds = (frameStamp - start).inMicroseconds / 1e6;
    final delay = (_engineNow() - systemStamp).inMicroseconds / 1e6;
    _stampsAgree = delay > -maxFrameLead && delay < maxFrameDelay;
    _tickStamp = systemStamp;
    if (_wakeFrom case final from?) {
      _wakeFrom = null;
      final lag = (systemStamp - from).inMicroseconds / 1e6;
      if (_stampsAgree && lag > -maxFrameDelay && lag < 1) {
        final woken = _wakeTime + lag / _slowness;
        if (lag > 0) {
          if (_base + seconds < woken) _base = woken - seconds;
        } else if (_wakeKnown) {
          _base = woken - seconds;
          _overtaken = true;
        }
      }
    }
    if (_heard) {
      _heard = false;
      if (!_stampsAgree) {
        final passed = _passed;
        if (_base + seconds < passed) _base = passed - seconds;
      }
    }
    if (_dozeStamp case final dozed?) {
      final micros =
          (_dozeTime * 1e6).round() + (frameStamp - dozed).inMicroseconds;
      _base = micros / 1e6 - seconds;
      final told = _toldAt != _dozeSystemStamp;
      if (_slowed || told) {
        final by = _byTold(systemStamp);
        if (_slowed || by > _base + seconds + FrameGrid.reach) {
          _base = by - seconds;
        }
      }
      _dozeStamp = null;
      _dozeSystemStamp = null;
      _dozeWatch = null;
    } else if (newEpoch) {
      final by = _byTold(systemStamp);
      if (by > _base + seconds) _base = by - seconds;
    }
    if (_base + seconds >= _time) _overtaken = false;
    if (!_overtaken && _base + seconds < _time) _base = _time - seconds;
    _tickTime = _base + seconds;
    final snapped = _grid.snap(_tickTime);
    _time = math.max(_time, snapped >= _time ? snapped : _tickTime);
    _ticking = true;
    _stampFrom = null;
    if (_time >= _told) _tell(_time, systemStamp);
  }

  // The time of a frame stamped [systemStamp] by the engine, by what was told
  // last. A hot reload and a timeDilation set begin a new epoch, whose frame
  // stamps leave out the time before it: a change or an input told a time then
  // goes on from there.
  double _byTold(Duration systemStamp) {
    if (!_stampsAgree) return _slowed ? _told : _time;
    if (_toldInFrame) return _told;
    final since = (systemStamp - _toldAt).inMicroseconds / 1e6 / _slowness;
    return since < -maxFrameLead ? _told : _told + since;
  }

  /// The time a change made now gets outside the clock's own frames: in a
  /// frame stamped [frameStamp] that the clock sits out, or between frames
  /// when [frameStamp] is null.
  double read({Duration? frameStamp}) {
    if (_asleep) return _standsIn(frameStamp) ? _time : _passed;
    _followDilation();
    final dozed = _dozeSystemStamp;
    final dozedFrame = _dozeStamp;
    if (dozed != null && dozedFrame != null) {
      // In a frame the clock sits out, a change made now shows in that frame,
      // so it takes that frame's time; the clock's next frame counts on from
      // it. The frame of a hot reload is stamped as the last one the app drew
      // before it: a change in it goes on from what was told in the wait, where
      // the frame is too old to be one that a build held up.
      final now = _engineNow();
      final t = frameStamp == null
          ? _dozeTime +
                (_dozeWatch?.elapsed ?? now - dozed).inMicroseconds /
                    1e6 /
                    _slowness
          : frameStamp > dozedFrame
          ? _dozeTime + (frameStamp - dozedFrame).inMicroseconds / 1e6
          : _told;
      if (t < _told - maxFrameDelay) return _told;
      if (t >= _time) return _tell(t, now, inFrame: frameStamp != null);
    }
    return _time;
  }

  // The time by what the test let pass since [_hold], or the latest frame's.
  double get _passed {
    final watch = _heldWatch;
    if (watch == null) return _time;
    final t = _heldTime + watch.elapsed.inMicroseconds / 1e6 / _dilation();
    return t > _time ? t : _time;
  }

  void _hold(double t, {bool input = false}) {
    _heldTime = t;
    _heldWatch = _stopwatch()?..start();
    _heard = input && _heldWatch != null;
  }

  bool _standsIn(Duration? frameStamp) =>
      frameStamp != null && frameStamp == _sleptIn;

  /// The clock asks for frames again, in the frame stamped [frameStamp] or,
  /// where that is null, between two frames.
  void wake({Duration? frameStamp}) {
    if (!_asleep) return;
    _asleep = false;
    if (_standsIn(frameStamp)) return;
    _time = _base = _passed;
    // What an input wakes, it wakes at its own time.
    _hold(_time, input: _heard && _time == _heldTime);
  }

  // A timeDilation set since the last time was told slows what comes after that
  // one: all that was told stands.
  void _followDilation() {
    final slowness = _dilation();
    if (slowness == _slowness) return;
    _slowness = slowness;
    if (!_ticking) {
      if (_stampFrom != null) {
        _stampFrom = _stampLast;
        _stampTime = _time;
      }
      return;
    }
    _tickTime = _told;
    if (_stampsAgree) _tickStamp = _toldAt;
    if (_dozeStamp == null) return;
    _slowed = true;
    _dozeTime = _told;
    if (_stampsAgree) _dozeSystemStamp = _toldAt;
    if (_dozeWatch != null) _dozeWatch = _startWatch();
  }

  Stopwatch _startWatch() => (_stopwatch() ?? Stopwatch())..start();

  double _tell(double t, Duration at, {bool inFrame = false}) {
    if (t >= _told) {
      _told = t;
      _toldAt = at;
      _toldInFrame = inFrame;
    }
    return t;
  }

  bool _trusts(Duration timeStamp, Duration now) {
    final age = (now - timeStamp - _pointerClockOffset()).inMicroseconds / 1e6;
    return age >= 0 && age < maxEventAge;
  }

  Duration _occurred(Duration timeStamp, Duration now) {
    if (_trusts(timeStamp, now)) return timeStamp + _pointerClockOffset();
    return now + Duration(microseconds: (1e6 / _frameRate()).round());
  }

  /// The time of an input event whose time stamp is [timeStamp].
  double stamp(Duration timeStamp) {
    final now = _engineNow();
    _followDilation();
    if (_ticking) {
      final tick = _tickStamp;
      if (!_stampsAgree || tick == null) {
        final t = read();
        _hold(t, input: true);
        return t;
      }
      final at = _occurred(timeStamp, now);
      final since = (at - tick).inMicroseconds / 1e6;
      if (since < -maxEventAge) return _time;
      return _tell(_tickTime + since / _slowness, at);
    }
    _wakeFrom = _occurred(timeStamp, now);
    _wakeKnown = _trusts(timeStamp, now);
    final from = _stampFrom;
    if (from == null) {
      _time = _passed;
      _stampFrom = timeStamp;
      _stampTime = _time;
    } else {
      final elapsed = (timeStamp - from).inMicroseconds / 1e6;
      final t = _stampTime + elapsed / _slowness;
      final passed = _passed;
      if (t > _time) _time = t;
      if (passed > _time) _time = passed;
    }
    _stampLast = timeStamp;
    if (_heldWatch != null || !_wakeKnown) {
      _hold(_time, input: true);
    }
    _wakeTime = _time;
    return _time;
  }

  /// The clock dozes on a timer after its latest frame.
  void dozed() {
    _wait(_advanced);
    _dozeWatch = _stampsAgree ? null : _startWatch();
  }

  // The clock draws no frame from the one stamped [frameStamp] on.
  void _wait(Duration? frameStamp) {
    _told = _time;
    _toldAt = _tickStamp ?? Duration.zero;
    _toldInFrame = false;
    _slowed = false;
    _dozeStamp = frameStamp;
    _dozeSystemStamp = _tickStamp;
    _dozeTime = _time;
  }

  /// The clock asks for no more frames. Under a fake frame clock the wait
  /// counts for what is read and heard meanwhile, and ends as it wakes.
  void sleep() {
    final frame = _advanced;
    if (!_stampsAgree || !_ticking || (_dozeStamp == null && frame == null)) {
      // One that drew nothing since it woke has only held since then.
      final fake = !_stampsAgree && (_ticking || _heldWatch != null);
      _sleptIn = frame ?? _sleptIn;
      stop();
      if (!fake) return;
      if (_heldWatch == null) _hold(_time);
      _asleep = true;
      return;
    }
    _advanced = null;
    // Sleep counts as a doze without a timer: a finger held still while
    // nothing moves keeps its time.
    if (_dozeStamp == null) _wait(frame);
  }

  /// The clock stops: the wait until its next frame does not count.
  void stop() {
    _advanced = null;
    _dozeStamp = null;
    _dozeSystemStamp = null;
    _dozeWatch = null;
    _base = _time;
    _overtaken = false;
    _ticking = false;
    origin = null;
  }
}
