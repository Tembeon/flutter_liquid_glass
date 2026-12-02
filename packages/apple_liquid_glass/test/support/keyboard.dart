import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/src/foundation/keyboard.dart';
import 'package:apple_liquid_glass/src/foundation/platform.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A reading of the keyboard's frame at [height].
GlassKeyboardReading keyboardReading(
  double height, {
  double velocity = 0,
  bool moving = false,
  bool interactive = false,
}) => (
  height: height,
  velocity: velocity,
  period: 1 / 60,
  moving: moving,
  interactive: interactive,
);

/// A platform that tracks the keyboard: each frame reads [frames] in turn,
/// the last one staying.
final class TrackingKeyboardReader extends ChangeNotifier
    implements GlassPlatformReader {
  /// A reader that tracks the keyboard where [tracks].
  TrackingKeyboardReader({this.tracks = true});

  /// Whether the platform tracks the keyboard.
  final bool tracks;

  /// The keyboard its notifications report.
  GlassKeyboard? keyboard;

  /// The frames the coming reads give.
  final frames = <GlassKeyboardReading>[keyboardReading(0)];

  /// The frames read so far.
  final reads = <GlassKeyboardReading>[];

  /// The touch points told to the platform, call by call.
  final armed = <List<Offset>>[];
  late VoidCallback _moved;

  /// The keyboard moves through [next], as its notifications say
  /// [keyboard].
  void move(List<GlassKeyboardReading> next, {GlassKeyboard? keyboard}) {
    frames
      ..clear()
      ..addAll(next);
    if (keyboard != null) this.keyboard = keyboard;
    _moved();
  }

  /// The platform's notifications announce [keyboard]; no finger drags it.
  void announce(GlassKeyboard keyboard) {
    this.keyboard = keyboard;
    _moved();
  }

  @override
  GlassPlatformReport read() => GlassPlatformReport.none;

  @override
  GlassPlatformSettings readSettings() => GlassPlatformSettings.none;

  @override
  void setBarColumnBehavior(GlassBarColumnBehavior behavior) {}

  @override
  GlassKeyboard? readKeyboard() {
    final keyboard = this.keyboard;
    if (keyboard == null) return null;
    return frames.first.interactive
        ? keyboard.inPhase(GlassKeyboardPhase.interactive)
        : keyboard;
  }

  @override
  bool trackKeyboard(VoidCallback moved) {
    _moved = moved;
    return tracks;
  }

  @override
  GlassKeyboardReading readKeyboardFrame() {
    final frame = frames.length > 1 ? frames.removeAt(0) : frames.first;
    reads.add(frame);
    return frame;
  }

  @override
  void setKeyboardDismissPoints(List<Offset> points) => armed.add(points);
}

/// Makes the outermost `GlassPlatformScope` read a [TrackingKeyboardReader]
/// for the rest of the test.
TrackingKeyboardReader installTrackingReader({bool tracks = true}) {
  final reader = TrackingKeyboardReader(tracks: tracks);
  debugGlassPlatformReader = () => reader;
  addTearDown(() => debugGlassPlatformReader = null);
  return reader;
}
