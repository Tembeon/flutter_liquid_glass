/// Motion and input bound to the widget tree.
///
/// For the app developer, who animates layout and transitions without
/// rebuilding widgets (`MotionLayout`, `SliverMotionList`,
/// `MotionTransition`, `MotionDriven`, `MotionMeasure`, `MotionScroll`),
/// and for the author of a control, whose input goes through one widget,
/// `InputRegion` for a box or `InputZones` for the many moving parts one
/// render object paints, and whose states live in one controller,
/// `ControlStates` (`InputZonesController` for zones). A touch where no
/// region lies yet reaches a control through `InputCapture`. `MotionScope`
/// keeps a motion on the clock while it is in the tree, `InputCommands`
/// gives a part of the screen its keys and commands,
/// `MotionTraitsOverride` gives a subtree its motion preferences,
/// `MotionClockScope` its clock, and `FrameCadenceScope` the app its frame
/// rate. `MotionSource` names what a presentation grows out of: a box
/// (`MotionSourceBox`) or a zone. `Matched` gives a widget an identity in a
/// `MotionNamespace` that its geometry keeps across the tree: a new
/// participant takes it and flies from where the last was presented.
///
/// Beside them: `MotionContentTransition` and its `ContentTransition`
/// looks, which change one child for another; `MotionText`, which draws
/// text in a style that moves, `MotionNumericText` with its
/// `NumericTextTransition`, which rolls a changing number, and
/// `MotionSymbol`, which plays a symbol's effects; `MotionVisibility`,
/// which shows and hides; `MotionHitPolicy` and `MotionSemanticsPolicy`,
/// where a moving box takes touches and how it is read; `MotionHaptic` and
/// `MotionHapticScope`, a control's haptics; `ControlledValue`, the state
/// of a control whose parent owns its value; `AdjustRange` and the intents
/// a control's keys send; `MotionFollow` and `RenderMotionFollowMixin`, how
/// a render object follows motion, `MotionResolveHost`, where it places
/// what was just laid out, and `RenderLastPresented`, where it was drawn at
/// its last paint; `MotionPlatformTraits`, the motion preferences of the
/// platform that Flutter does not report; and `InheritedThemeChain`, which
/// carries every nested scope of a kind into a presentation.
///
/// It promises that `InputRegion` gives an interactive widget touch, mouse,
/// focus, keyboard activation and the semantics of a press in one place,
/// and that `InputZones` gives each zone of a control the same, with the
/// zones hit, focused and described where the motion paints them in each
/// frame; that a frame of motion rebuilds no widget; and that motion
/// reaches the screen one way.
///
/// It never knows a look or a control.
library;

export '../src/kinesis/widgets/content_transition.dart'
    show
        ContentTransition,
        MotionAnimation,
        MotionContentTransition,
        MotionPose;
export '../src/kinesis/widgets/control_states.dart' show ControlStates;
export '../src/kinesis/widgets/controlled_value.dart' show ControlledValue;
export '../src/kinesis/widgets/drawn.dart'
    show MotionHitPolicy, MotionSemanticsPolicy, MotionTransitionLayer;
export '../src/kinesis/widgets/driven.dart' show MotionDriven;
export '../src/kinesis/widgets/follow.dart'
    show MotionFollow, RenderMotionFollowMixin, followsMotion;
export '../src/kinesis/widgets/frame_cadence_scope.dart' show FrameCadenceScope;
export '../src/kinesis/widgets/haptics.dart'
    show
        FlutterHapticPlayer,
        MotionHaptic,
        MotionHapticPlay,
        MotionHapticPlayer,
        MotionHapticScope;
export '../src/kinesis/widgets/inherited_theme_chain.dart'
    show InheritedThemeChain;
export '../src/kinesis/widgets/input_capture.dart'
    show InputCapture, Interaction, InteractionEvent;
export '../src/kinesis/widgets/input_commands.dart'
    show InputCommands, ScopeCommands;
export '../src/kinesis/widgets/input_intents.dart'
    show AdjustRange, AdjustValueIntent, ContextMenuIntent, ValueCommand;
export '../src/kinesis/widgets/input_region.dart'
    show InputPort, InputRegion, PressReach;
export '../src/kinesis/widgets/input_zone.dart'
    show InputZone, InputZoneArrows, InputZoneFrame, InputZoneStops;
export '../src/kinesis/widgets/input_zones.dart'
    show InputZones, InputZonesController;
export '../src/kinesis/widgets/keyboard_use.dart' show KeyboardUse;
export '../src/kinesis/widgets/last_presented.dart' show RenderLastPresented;
export '../src/kinesis/widgets/layout.dart'
    show
        LayoutChange,
        LayoutItem,
        LayoutMotion,
        LayoutPlanner,
        MotionLayout,
        MotionLayoutBuilder;
export '../src/kinesis/widgets/matched.dart' show Matched, MatchedParticipant;
export '../src/kinesis/widgets/matched_identity.dart'
    show
        MatchMembership,
        MatchParticipant,
        MatchPolicy,
        MatchRole,
        MotionClock,
        MotionNamespace,
        MotionNamespaceScope,
        MotionTraits,
        RectAnimation,
        SourceGeometry;
export '../src/kinesis/widgets/measure.dart' show MotionMeasure;
export '../src/kinesis/widgets/motion_numeric_text.dart'
    show MotionNumericText, NumericRollDirection, NumericTextTransition;
export '../src/kinesis/widgets/motion_symbol.dart'
    show MotionSymbol, SymbolEffectMotion;
export '../src/kinesis/widgets/motion_text.dart' show MotionText;
export '../src/kinesis/widgets/resolve.dart' show MotionResolveHost;
export '../src/kinesis/widgets/scope.dart'
    show
        Motion,
        MotionClockScope,
        MotionPlatformTraits,
        MotionScope,
        MotionTraitsOverride;
export '../src/kinesis/widgets/scroll.dart'
    show MotionScroll, MotionScrollPhase, scrollOffsetOf;
export '../src/kinesis/widgets/sliver_layout.dart' show SliverMotionList;
export '../src/kinesis/widgets/source.dart'
    show MotionSource, MotionSourceBox, MotionSourceView;
export '../src/kinesis/widgets/transformed.dart'
    show RectVelocity, RectVelocityTransform, SourceGeometryTransform;
export '../src/kinesis/widgets/transition.dart' show MotionTransition;
export '../src/kinesis/widgets/visibility.dart' show MotionVisibility;
