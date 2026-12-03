/// UIKit-grade motion, input and overlays for any Flutter app, in one
/// import.
///
/// Exports the four libraries of kinesis, each of which can also be
/// imported alone: `package:apple_liquid_glass/kinesis/motion.dart` (springs, values, clocks
/// and motions as pure classes), `package:apple_liquid_glass/kinesis/input.dart` (gestures as
/// pure logic), `package:apple_liquid_glass/kinesis/widgets.dart` (motion and input bound to
/// the widget tree) and `package:apple_liquid_glass/kinesis/presentation.dart` (overlays).
/// Test helpers are in `package:apple_liquid_glass/kinesis/testing.dart`.
///
/// ## Why an engine of its own
///
/// A native iOS control is interrupted all the time: a finger catches it in
/// flight, drags it, lets it go at some speed and changes its mind. kinesis
/// is built for that.
///
/// - One clock moves everything. Unless given another, every value and
///   motion runs on `MotionClock.instance`, which advances them together in
///   one ordered step of each frame, before build, so every read in a frame
///   answers at one time. After layout the same frame has a resolve phase,
///   where a `MotionResolveHost` places what was just laid out and the values
///   it changes are drawn in that frame. The clock asks for frames only
///   while something moves or waits.
/// - Motion is a function of its time-stamped inputs. A change made in an
///   input handler can start at the input's own stamp (`MotionClock.input`),
///   often a frame or two before the frame that draws it, and a recorded
///   gesture replays exactly without a widget tree.
/// - A spring can be retargeted in mid-flight. The value continues from
///   where it is, at the velocity it has, plus the spring's retarget
///   impulse where it has one. A timing curve starts from where the value
///   is but not at its velocity; an additive one adds to the curves still
///   running.
/// - The finger's velocity goes into the spring. While a finger drives a
///   value, `withSpring(..., tracking: true)` moves it on the spring's
///   tracking spring. At the lift, input reports the velocity as UIKit's pan
///   recognizer measures it (`PointerUpInput.velocity`), `Projection` says
///   where that speed would carry the value, and a value that takes it as
///   its own (`MotionValue.velocity`) starts its next spring at that speed.
///
/// ## What it honors
///
/// - `timeDilation`: the app's clock counts frames and input in dilated
///   time. A `ManualMotionClock` moves only as it is told.
/// - `TickerMode`: under a muted one the widgets of kinesis stop following
///   their motion, so what they show keeps nothing on the clock, and a
///   `MotionLayout` or `SliverMotionList` change jumps. Motion time does not
///   pause: shown again, a motion reads where it has got to. A listener the
///   app adds to a value is not muted.
/// - Reduce Motion, through `MotionTraits`: a value moves on its spring's or
///   curve's `reduced` alternative where it has one. In `MotionLayout` and
///   `MotionContentTransition` what enters or leaves only fades. A `Matched`
///   identity that changes owner cross-fades under Prefer Cross-Fade
///   Transitions, which follows Reduce Motion unless set, and otherwise
///   flies on its policy's reduced springs or cuts. The widgets give their
///   motions the traits of their place: a `MotionTraitsOverride`, else the
///   platform's with `MediaQuery.disableAnimations`. A value no motion owns,
///   and a `MotionAnimator`, read `MotionTraits.platform`.
///
/// ## `AnimationController` and `Simulation`
///
/// An `AnimationController` runs a progress on a ticker that a `State`
/// provides, and tweens turn the progress into properties. A `MotionValue`
/// holds the property itself, of any type a `MotionConverter` maps to
/// doubles, moves to whatever target it is given next, and needs neither a
/// ticker nor disposal. A `Motion` holds many such parts and the delayed
/// reactions between them on one time cursor. A spring is a Flutter
/// `SpringSimulation` per component, read at the time asked, rather than
/// stepped frame by frame, so it can also say when it will come to rest.
///
/// A `MotionValue` is a `ValueListenable`, not an `Animation`: widgets such
/// as `MotionTransition` and `MotionDriven` draw it without rebuilding. The
/// app's clock runs on the scheduler's frames, after the frame's tickers and
/// before build, so animations of both kinds can share a screen. Where
/// Flutter asks for an `Animation`, as a route does, `PresentationRoute`
/// hands one whose status follows the motion while its value stays 1.
library;

export 'kinesis/input.dart';
export 'kinesis/motion.dart';
export 'kinesis/presentation.dart';
export 'kinesis/widgets.dart';
