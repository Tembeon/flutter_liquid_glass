/// Motion and input bound to the widget tree.
///
/// For the app developer, who animates layout and transitions without
/// rebuilding widgets (`MotionLayout`, `SliverMotionList`,
/// `MotionTransition`, `MotionDriven`, `MotionMeasure`, `MotionScroll`,
/// `ScrollHandoffRegion`, `ScrollHandoffController`), and for the author of a
/// control, whose input goes through one widget, `InputRegion` for a box or
/// `InputZones` for the many moving parts one render object paints, and whose
/// states live in one controller, `ControlStates` (`InputZonesController` for
/// zones), and whose focus in one node, `ControlFocus`. A touch where no region
/// lies yet reaches a control through `InputCapture`, and `ScrollThrough` lays
/// a control over a scroll view that scrolls on under it. `MotionScope` keeps a
/// motion on the clock while it is in the tree, `InputCommands` gives a part of
/// the screen its keys and commands,
/// `MotionTraitsOverride` gives a subtree its motion preferences,
/// `MotionClockScope` its clock, and `FrameCadenceScope` the app its frame
/// rate. `MotionSource` names what a presentation grows out of: a box
/// (`MotionSourceBox`) or a zone. `Matched` gives a widget an identity in a
/// `MotionNamespace` that its geometry keeps across the tree: a new
/// participant takes it and flies from where the last was presented.
///
/// Beside them: `MotionPosed`, which moves a child to the look a build gives
/// it, and `MotionValueBuilder`, which does so with a value of any type;
/// `MotionReaction`, which plays a movement and a haptic when a value changes;
/// `showMotionFlight`, which sends one more thing from place to place;
/// `MotionIdle`, which keeps a child moving for as long as something lasts;
/// `MotionScrollPosed`, which gives a child the look of its place in a scroll
/// view; `MotionSize`, whose size travels to its child's, and
/// `MotionItemSize`, whose child takes each size its frame in a layout has;
/// `MotionContentTransition` and its `ContentTransition`
/// looks, which change one child for another; `MotionText`, which draws
/// text in a style that moves, `MotionNumericText` with its
/// `NumericTextTransition`, which rolls a changing number, and
/// `MotionSymbol`, which plays a symbol's effects; `MotionVisibility`,
/// which shows and hides; `VisibleTickerMode`, which stops an endless
/// animation while it is off the screen, `WholePixelScrollPhysics`, which
/// scrolls so that glass moves along as it was drawn, `SnapScrollPhysics`,
/// which rests on an item, `WheelScrollPhysics`, which has a mouse wheel leave
/// it for the next, and
/// `debugWarnWastedFrames`, the hints a debug build prints about frames no one
/// sees; `MotionHitPolicy` and
/// `MotionSemanticsPolicy`, where a moving box takes touches and how it is
/// read; `MotionHaptic` and `MotionHapticScope`, a control's haptics;
/// `ControlledValue`, the state of a control whose parent owns its value;
/// `AdjustRange` and the intents a control's keys send; `MotionFollow` and
/// `RenderMotionFollowMixin`, how a render object follows motion,
/// `MotionResolveHost`, where it places what was just laid out,
/// `RenderLastPresented`, where it was drawn at its last paint,
/// `MotionCarrier`, what takes it to a new place, and `MotionVeil`, what fades
/// it on the way;
/// `MotionPlatformTraits`, the motion preferences of the platform that
/// Flutter does not report; and `InheritedThemeChain`, which carries every
/// nested scope of a kind into a presentation.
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

export '../src/motion/widgets/carrier.dart' show MotionCarrier;
export '../src/motion/widgets/content_transition.dart'
    show
        ContentTransition,
        MotionAnimation,
        MotionContentTransition,
        MotionPose;
export '../src/motion/widgets/control_focus.dart' show ControlFocus;
export '../src/motion/widgets/control_states.dart' show ControlStates;
export '../src/motion/widgets/controlled_value.dart' show ControlledValue;
export '../src/motion/widgets/copy.dart' show MotionCopy;
export '../src/motion/widgets/drag.dart'
    show
        MotionCarried,
        MotionDragLook,
        MotionDragNews,
        MotionDragOperation,
        MotionDragScope,
        MotionDrop,
        MotionDropPhase,
        MotionPickUpIntent;
export '../src/motion/widgets/drag_list.dart'
    show MotionDragLayout, MotionDragRows, SliverMotionDragList;
export '../src/motion/widgets/drag_target.dart'
    show MotionDragSource, MotionDropTarget, MotionSpringLoading;
export '../src/motion/widgets/drawn.dart'
    show MotionHitPolicy, MotionSemanticsPolicy, MotionTransitionLayer;
export '../src/motion/widgets/driven.dart' show MotionDriven;
export '../src/motion/widgets/edge_scroll.dart' show MotionEdgeScroll;
export '../src/motion/widgets/flight.dart' show showMotionFlight;
export '../src/motion/widgets/follow.dart'
    show MotionFollow, RenderMotionFollowMixin, followsMotion;
export '../src/motion/widgets/frame_cadence_scope.dart' show FrameCadenceScope;
export '../src/motion/widgets/haptics.dart'
    show
        FlutterHapticPlayer,
        MotionHaptic,
        MotionHapticPlay,
        MotionHapticPlayer,
        MotionHapticScope;
export '../src/motion/widgets/idle.dart' show MotionIdle;
export '../src/motion/widgets/inherited_theme_chain.dart'
    show InheritedThemeChain;
export '../src/motion/widgets/input_capture.dart'
    show InputCapture, Interaction, InteractionEvent;
export '../src/motion/widgets/input_commands.dart'
    show InputCommands, ScopeCommands;
export '../src/motion/widgets/input_intents.dart'
    show AdjustRange, AdjustValueIntent, ContextMenuIntent, ValueCommand;
export '../src/motion/widgets/input_region.dart'
    show InputPort, InputRegion, PressReach;
export '../src/motion/widgets/input_zone.dart'
    show InputZone, InputZoneArrows, InputZoneFrame, InputZoneStops;
export '../src/motion/widgets/input_zones.dart'
    show InputZones, InputZonesController;
export '../src/motion/widgets/item_size.dart' show MotionItemSize;
export '../src/motion/widgets/keep_touch.dart' show keepTouch;
export '../src/motion/widgets/key_shortcut.dart' show KeyShortcut;
export '../src/motion/widgets/keyboard_use.dart' show KeyboardUse;
export '../src/motion/widgets/last_presented.dart' show RenderLastPresented;
export '../src/motion/widgets/layout.dart'
    show
        LayoutChange,
        LayoutItem,
        LayoutLeave,
        LayoutMotion,
        LayoutPlanner,
        MotionLayout,
        MotionLayoutBuilder;
export '../src/motion/widgets/matched.dart' show Matched, MatchedParticipant;
export '../src/motion/widgets/matched_identity.dart'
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
export '../src/motion/widgets/matched_zoom.dart'
    show MatchedZoom, MatchedZoomPart, MatchedZoomScope;
export '../src/motion/widgets/measure.dart' show MotionMeasure;
export '../src/motion/widgets/motion_numeric_text.dart'
    show MotionNumericText, NumericRollDirection, NumericTextTransition;
export '../src/motion/widgets/motion_symbol.dart'
    show MotionSymbol, SymbolEffectMotion;
export '../src/motion/widgets/motion_text.dart' show MotionText;
export '../src/motion/widgets/posed.dart' show MotionPosed;
export '../src/motion/widgets/reaction.dart'
    show
        AppearSymbolEffect,
        BounceSymbolEffect,
        BreatheSymbolEffect,
        DisappearSymbolEffect,
        DiscreteSymbolEffect,
        KeyframeMode,
        KeyframeStop,
        MotionKeyframes,
        MotionReaction,
        PulseSymbolEffect,
        RotateSymbolEffect,
        ScaleSymbolEffect,
        SymbolEffect,
        WiggleDirection,
        WiggleSymbolEffect;
export '../src/motion/widgets/reader_text_style.dart' show readerTextStyleOf;
export '../src/motion/widgets/resolve.dart' show MotionResolveHost;
export '../src/motion/widgets/scope.dart'
    show
        Motion,
        MotionClockScope,
        MotionPlatformTraits,
        MotionScope,
        MotionTraitsOverride;
export '../src/motion/widgets/scroll.dart'
    show MotionScroll, MotionScrollPhase, revealOffsetOf, scrollOffsetOf;
export '../src/motion/widgets/scroll_handoff.dart'
    show DragInteraction, ScrollHandoff, ScrollHandoffController;
export '../src/motion/widgets/scroll_handoff_region.dart'
    show ScrollHandoffRegion;
export '../src/motion/widgets/scroll_posed.dart'
    show MotionScrollPlace, MotionScrollPosed;
export '../src/motion/widgets/scroll_through.dart' show ScrollThrough;
export '../src/motion/widgets/size.dart' show MotionSize;
export '../src/motion/widgets/sliver_jump_list.dart' show SliverJumpList;
export '../src/motion/widgets/sliver_layout.dart' show SliverMotionList;
export '../src/motion/widgets/snap_scroll_physics.dart'
    show
        MotionSimulation,
        ScrollDeceleration,
        ScrollGlide,
        ScrollStep,
        SnapScrollPhysics;
export '../src/motion/widgets/source.dart'
    show MotionSource, MotionSourceBox, MotionSourceView, PulledOpen;
export '../src/motion/widgets/text_locale.dart' show textLocaleOf;
export '../src/motion/widgets/transformed.dart'
    show RectVelocity, RectVelocityTransform, SourceGeometryTransform;
export '../src/motion/widgets/transition.dart' show MotionTransition;
export '../src/motion/widgets/type_select_focus.dart' show TypeSelectFocus;
export '../src/motion/widgets/value_builder.dart'
    show
        MotionConverter,
        MotionValue,
        MotionValueBuilder,
        MotionValueWidgetBuilder;
export '../src/motion/widgets/veil.dart' show MotionVeil;
export '../src/motion/widgets/visibility.dart' show MotionVisibility;
export '../src/motion/widgets/visible_ticker_mode.dart' show VisibleTickerMode;
export '../src/motion/widgets/wasted_frames.dart' show debugWarnWastedFrames;
export '../src/motion/widgets/wheel_scroll_physics.dart'
    show WheelScrollPhysics;
export '../src/motion/widgets/whole_pixel_scroll_physics.dart'
    show WholePixelScrollPhysics;
