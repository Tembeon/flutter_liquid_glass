/// The motion kernel: animations, values that move on them, the clock they
/// move by, and motions written as pure classes.
///
/// For the author of motion: a control's law, a presentation's or any
/// other is a `Motion` (a tree of parts such as `MotionLoop`, `MotionRect`,
/// `Presence` and `LayoutMotion`, which laws such as `Ramp`, `RubberBand`
/// and `Projection` compute with) that replays a recorded gesture exactly,
/// without a widget tree. A `MotionAnimation` is a `Spring`, which takes
/// both UIKit forms and knows when it comes to rest, a `TimingCurve` or a
/// `MotionSimulation` around an app's own `Simulation`; `MotionValue`
/// moves on any of them. `withAnimation` says how the changes made inside
/// it move, with `withSpring` and `withoutAnimation` for its two common
/// cases, and `withTransaction` what else they carry to layout;
/// `MotionSelection` derives values; the clock says when frames happen.
///
/// It promises that motion is a function of its time-stamped inputs: every
/// command takes the time it happens at and every read answers at the
/// motion's time. A retarget on a spring keeps position and velocity, so an
/// interruption never jumps. At rest it asks for no frames. Reduce Motion
/// reaches every motion through one channel, `Motion.traits`; a value no
/// motion owns reads `MotionTraits.platform`, and `MotionAnimator` the
/// `traits` its holder sets, else the platform's.
/// `MotionAnimator` mirrors UIKit's property animator, so its commands take
/// their time as an optional `at:`.
///
/// It never imports widgets or rendering, and never decides what is drawn.
library;

export '../src/kinesis/motion/animation.dart'
    show MotionAnimation, MotionSimulation, Spring, TimingCurve;
export '../src/kinesis/motion/animator.dart'
    show MotionAnimator, MotionAnimatorPosition, MotionAnimatorState;
export '../src/kinesis/motion/caret_blink.dart' show CaretBlinkMotion;
export '../src/kinesis/motion/clock.dart' show MotionClock;
export '../src/kinesis/motion/converter.dart'
    show MotionConverter, TextStyleMotionConverter;
export '../src/kinesis/motion/keyframes.dart'
    show KeyframeMode, KeyframeStop, KeyframeValue, MotionKeyframes;
export '../src/kinesis/motion/layout.dart'
    show
        LayoutChange,
        LayoutEntering,
        LayoutEntry,
        LayoutItem,
        LayoutLeaving,
        LayoutMotion,
        LayoutPlan,
        LayoutPlanner,
        LayoutStaying;
export '../src/kinesis/motion/listen.dart'
    show RenderListenable, RenderListening;
export '../src/kinesis/motion/loop.dart' show MotionLoop;
export '../src/kinesis/motion/match.dart' show MatchPolicy;
export '../src/kinesis/motion/motion.dart' show Motion, MotionSelect;
export '../src/kinesis/motion/numeric_text.dart' show NumericRollDirection;
export '../src/kinesis/motion/part.dart' show MotionPart;
export '../src/kinesis/motion/pose.dart' show MotionPose;
export '../src/kinesis/motion/presence.dart' show Presence, PresenceStatus;
export '../src/kinesis/motion/presented.dart'
    show PredictiveBack, Presented, PresentedProgress;
export '../src/kinesis/motion/projection.dart'
    show Projection, ProjectionDirection, ProjectionExit;
export '../src/kinesis/motion/ramp.dart' show Ramp;
export '../src/kinesis/motion/rect.dart'
    show MotionRect, RectAnimation, RectVelocity;
export '../src/kinesis/motion/rest.dart' show MotionRest;
export '../src/kinesis/motion/rubber_band.dart' show RubberBand;
export '../src/kinesis/motion/scroll_physics.dart'
    show PagingPhysics, ScrollDeceleration, ScrollStep, ScrollToTopCurve;
export '../src/kinesis/motion/selection.dart' show MotionSelection;
export '../src/kinesis/motion/signal.dart' show MotionSignal;
export '../src/kinesis/motion/source_geometry.dart'
    show SourceGeometry, Sourced;
export '../src/kinesis/motion/symbol_effect.dart'
    show
        AppearSymbolEffect,
        BounceSymbolEffect,
        BreatheSymbolEffect,
        DisappearSymbolEffect,
        PulseSymbolEffect,
        RotateSymbolEffect,
        ScaleSymbolEffect,
        SymbolEffect,
        SymbolEffectDirection,
        SymbolEffectMotion,
        SymbolEffectOptions,
        SymbolEffectRepeat,
        WiggleSymbolEffect;
export '../src/kinesis/motion/traits.dart' show MotionTraits;
export '../src/kinesis/motion/transaction.dart'
    show
        MotionTransaction,
        MotionTransactionKey,
        withAnimation,
        withSpring,
        withTransaction,
        withoutAnimation;
export '../src/kinesis/motion/value.dart' show MotionValue;
export '../src/kinesis/motion/value_animation.dart' show MotionValueAnimation;
