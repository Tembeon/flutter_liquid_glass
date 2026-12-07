/// What tests of motion need: `ManualMotionClock`, a clock that moves only
/// when told to, so a test steps a motion frame by frame and replays it
/// exactly.
///
/// It does not import `flutter_test`; `apple_liquid_glass_test` re-exports
/// it beside the checks of a widget tree that moves on it.
library;

export '../src/kinesis/motion/clock.dart' show ManualMotionClock;
export '../src/kinesis/widgets/drawn.dart' show debugDrawnClocks;
