/// iOS 27 Liquid Glass controls, bars and presentations for Flutter, with
/// UIKit's measured motion.
///
/// This library is the one import for an app, as Flutter's `material.dart`
/// is: the widgets with their styles, and what an app themes, places and moves
/// them with. What it takes to build a control, a renderer or a gesture of your
/// own stays in the library of its layer, below, and the documentation of the
/// type you stand on names it: `GlassSwitch` its core `RawGlassSwitch`, in
/// `raw.dart`.
///
/// ## Where to start
///
/// A `GlassApp` is the app, and the widgets go into its pages:
///
/// ```dart
/// void main() => runApp(const GlassApp(home: HomePage()));
/// ```
///
/// It puts a `GlassScope` above the app's pages. An app that stays a
/// `CupertinoApp` or a `MaterialApp` puts one into its `builder` itself:
///
/// ```dart
/// CupertinoApp(
///   builder: (context, child) => GlassScope(child: child!),
///   home: const HomePage(),
/// )
/// ```
///
/// The scope holds the theme and the renderer, which by default draws liquid
/// glass where the device draws it well and fake glass elsewhere and on the
/// web. A `GlassRendererScope` picks another one: `LiquidGlassRenderer`,
/// `FakeGlassRenderer`, `FlatGlassRenderer`, `AdaptiveGlassRenderer` or the
/// app's own. Without a scope, controls draw flat.
///
/// A page is a `GlassPageScaffold` with its bars, an app of tabs a
/// `GlassTabScaffold`, and a sheet, an alert or a popover comes from its
/// `showGlass*` function.
///
/// The scope's `GlassThemeData` themes the app: the accent, the font, a
/// text style per text role, the label colors and each control's style.
/// Light and dark are traits a `GlassTraitsOverride` sets, not theme.
///
/// The words the widgets say to assistive technology are
/// `GlassLocalizations`, in English unless the app lists a
/// `LocalizationsDelegate<GlassLocalizations>` of its own in
/// `localizationsDelegates`, as it lists Flutter's.
///
/// ## The libraries
///
/// Lowest first: none depends on one listed after it. A package that builds
/// on one layer imports that layer's library alone, and an app that needs more
/// of one imports it beside this one.
///
///  * `motion.dart`, with its parts under `motion/`: the motion, input and
///    overlays every widget moves by, on Flutter alone. This library shows
///    the app's part: springs and curves, `MotionValue` and `withSpring`, the
///    widgets that move what a page shows, such as `MotionPosed`,
///    `MotionLayout`, `MotionNumericText` and `Matched`, `VisibleTickerMode`,
///    the presentation routes and `MotionHapticScope`. Gestures
///    (`InputRegion`), motions of several parts and overlays are imported from
///    it.
///  * `foundation.dart`: the iOS design language as values: colours, type,
///    the theme, the traits and the environment, the values that describe a
///    body of glass, and the values an app hands the controls (a sheet's
///    detents, the controls' metrics). This library leaves out what the glass
///    is drawn and the keyboard is followed with, such as `GlassOutline` and
///    `GlassKeyboardReading`.
///  * `motion_laws.dart`: the measured laws of iOS motion as pure classes, for
///    the author of a component that moves as iOS does and for tests. This
///    library leaves it out.
///  * `surfaces.dart`: `GlassSurface`, a body of glass of your own, and
///    `GlassRenderer`, the seam a renderer implements, whose details, such as
///    `GlassSurfaceDetails`, this library leaves out.
///  * `liquid.dart`: the glass renderers and `GlassScope`, the only layer
///    that draws with `liquid_glass_renderer`. This library leaves out the
///    laws of its lenses and the report of a frame
///    (`debugPrintLiquidGlassFrameReports`).
///  * `raw.dart`: the behaviour of the controls with no look, for a design
///    system of your own. This library leaves it out.
///  * `widgets.dart`: the finished iOS controls, bars and presentations.
///  * `app.dart`: `GlassApp`, which puts the scope and what else stands above
///    an app's pages together.
///
/// An app's tests take `WidgetTester` actions on these widgets from the
/// `apple_liquid_glass_test` package.
library;

export 'app.dart';
export 'foundation.dart'
    show
        DefaultGlassLocalizations,
        Glass,
        GlassAlertMetrics,
        GlassBarColumn,
        GlassBarColumnBehavior,
        GlassBarColumnSide,
        GlassBarMetrics,
        GlassColorScheme,
        GlassColors,
        GlassDefaultTextStyle,
        GlassDynamicColor,
        GlassEnvironment,
        GlassEnvironmentOverride,
        GlassFormFactor,
        GlassFrame,
        GlassInsets,
        GlassInterfaceLevel,
        GlassKeyboard,
        GlassKeyboardDismissBehavior,
        GlassKeyboardPhase,
        GlassLens,
        GlassLensKind,
        GlassListRowAnimation,
        GlassLocalizations,
        GlassMenuMetrics,
        GlassPathBorder,
        GlassPopoverArrowDirection,
        GlassResolvedColorScheme,
        GlassRole,
        GlassScrollIndicatorShade,
        GlassSegmentedControlMetrics,
        GlassSheetDetent,
        GlassSheetDetentContext,
        GlassSizeClass,
        GlassSliderMetrics,
        GlassStyle,
        GlassSwitchMetrics,
        GlassTabBarMinimizeBehavior,
        GlassTextMeasure,
        GlassTextRole,
        GlassTextScale,
        GlassTextTheme,
        GlassTheme,
        GlassThemeData,
        GlassTintAdjustment,
        GlassTintAdjustmentMode,
        GlassTouchGlow,
        GlassTraits,
        GlassTraitsOverride,
        GlassTraitsOverrideData,
        GlassWindowControls,
        LiquidOval,
        LiquidPathShape,
        LiquidRoundedRectangle,
        LiquidRoundedSuperellipse,
        LiquidShape,
        PresenceStatus;
export 'liquid.dart'
    show
        AdaptiveGlassRenderer,
        FakeGlassRenderer,
        GlassScope,
        LiquidGlassAvailableSupport,
        LiquidGlassDeviceClass,
        LiquidGlassPendingSupport,
        LiquidGlassRenderer,
        LiquidGlassSupport,
        LiquidGlassUnavailableSupport,
        precacheGlass;
export 'motion.dart'
    show
        AdjustRange,
        BounceSymbolEffect,
        DiscreteSymbolEffect,
        KeyframeMode,
        KeyframeStop,
        LayoutPlanner,
        MatchPolicy,
        MatchRole,
        Matched,
        MotionAnimation,
        MotionClock,
        MotionClockScope,
        MotionContentTransition,
        MotionDragLayout,
        MotionDragOperation,
        MotionDragSource,
        MotionDriven,
        MotionDrop,
        MotionDropPhase,
        MotionDropTarget,
        MotionHaptic,
        MotionHapticPlayer,
        MotionHapticScope,
        MotionHitPolicy,
        MotionIdle,
        MotionItemSize,
        MotionKeyframes,
        MotionLayout,
        MotionNamespace,
        MotionNumericText,
        MotionPose,
        MotionPosed,
        MotionReaction,
        MotionScroll,
        MotionScrollPhase,
        MotionScrollPlace,
        MotionScrollPosed,
        MotionSelect,
        MotionSelection,
        MotionSemanticsPolicy,
        MotionSize,
        MotionSource,
        MotionSourceBox,
        MotionSpringLoading,
        MotionText,
        MotionTraitsOverride,
        MotionTransition,
        MotionValue,
        MotionValueAnimation,
        MotionValueBuilder,
        MotionValueWidgetBuilder,
        MotionVisibility,
        NumericRollDirection,
        NumericTextTransition,
        PresenceStatus,
        PresentationLevel,
        PresentationPageRoute,
        PresentationRoute,
        Projection,
        RectAnimation,
        RenderListening,
        RotateSymbolEffect,
        SliverMotionDragList,
        SliverMotionList,
        Spring,
        SymbolEffect,
        SymbolEffectDirection,
        TimingCurve,
        ValueCommand,
        VisibleTickerMode,
        WiggleDirection,
        WiggleSymbolEffect,
        debugWarnWastedFrames,
        showMotionFlight,
        withAnimation,
        withSpring,
        withoutAnimation;
export 'surfaces.dart'
    show
        FlatGlassRenderer,
        GlassBackdropFill,
        GlassClip,
        GlassContainer,
        GlassContainerChange,
        GlassContainerController,
        GlassContainerSlot,
        GlassContainerVariant,
        GlassGroup,
        GlassHighlightLook,
        GlassHighlightPaint,
        GlassIsland,
        GlassIslandController,
        GlassIslandTransition,
        GlassMagnifier,
        GlassMaterialContext,
        GlassMaterialScope,
        GlassMerge,
        GlassRenderer,
        GlassRendererScope,
        GlassSurface,
        GlassVibrancy,
        GlassVibrantFill,
        withGlassContainerAnimation;
export 'widgets.dart' hide debugGlassBarItemOf;
