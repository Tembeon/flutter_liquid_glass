/// The laws of iOS motion: how the switch, slider, lens, sheet, bars, menus,
/// alert, search, text loupe and page zoom move, as pure classes on
/// kinesis's `Motion`, and the bar and menu layouts as plain math.
///
/// For the authors of components that move as iOS does, as this package's
/// controls do, and for the tests that replay recordings from an iPhone
/// against the same laws. The main import, `apple_liquid_glass.dart`, leaves
/// it out: import it on its own. A host tells a law what happened and reads
/// its values; the springs and tuning classes stay inside.
///
/// It promises that a number that comes from iOS says where it comes from, in
/// its dartdoc or in its class's: "From UIKit's code", read from UIKit or
/// SwiftUI code; "Fitted to" recorded frames; or "Measured" off a capture.
/// The passport and section in parentheses name the page of the package's
/// private measurement notes that records it. A number whose source is not
/// recorded says so.
///
/// It never imports Flutter's widgets or rendering libraries, and never
/// decides what is drawn.
library;

export 'src/motions/activity_motion.dart' show ActivityMotion;
export 'src/motions/alert_motion.dart'
    show AlertMotion, MotionPose, PresentedProgress;
export 'src/motions/arrangement_layout.dart'
    show
        GlassArrangementFrames,
        GlassArrangementLayout,
        GlassArrangementPlacement,
        GlassArrangementState,
        GlassDimension,
        GlassDimensionRange,
        GlassOverlayArrangement,
        GlassSplitArrangement,
        GlassSplitProperties,
        resolveGlassArrangement;
export 'src/motions/bar_frames.dart'
    show GlassBarCapsuleLayout, GlassBarItemLayout;
export 'src/motions/bar_layout.dart'
    show
        GlassBarButtonKind,
        GlassBarButtonSpec,
        GlassBarCapsuleSpec,
        GlassBarItemId,
        GlassBarMetrics,
        GlassBarSegment,
        GlassBarTitleKind,
        GlassNavigationBarOverflow,
        GlassToolbarOverflow,
        glassBarTitleMinWidth,
        glassBarTitleShows,
        layoutGlassBar,
        overflowGlassNavigationBar,
        overflowGlassToolbar;
export 'src/motions/column_fold.dart'
    show ColumnFold, ColumnFoldStep, ColumnForm;
export 'src/motions/date_picker_motion.dart'
    show
        DatePickerCalendarMotion,
        DatePickerLabelMotion,
        DatePickerMotion,
        DatePickerPlacement,
        Motion,
        MotionClock,
        Presented,
        placeDatePicker;
export 'src/motions/flex_interaction.dart' show FlexValues;
export 'src/motions/full_screen_motion.dart'
    show FullScreenMotion, MotionAnimation;
export 'src/motions/glass_press_motion.dart'
    show
        FlexLaw,
        GlassPressContent,
        GlassPressMotion,
        GlassPressing,
        GlassTouchGlow,
        MotionSelection,
        PointerFollower;
export 'src/motions/hold_repeat.dart' show HoldRepeat;
export 'src/motions/island_motion.dart'
    show
        GlassContainerVariant,
        GlassFrame,
        GlassIslandAppearance,
        GlassIslandCut,
        GlassIslandLaw,
        GlassIslandLeaveMotion,
        GlassIslandMatches,
        GlassIslandMaterializes,
        GlassIslandMomentum,
        GlassIslandMotion,
        GlassIslandPlan,
        GlassIslandStays,
        GlassIslandTransition,
        GlassPartnerMotionStyle,
        LiquidOval,
        LiquidRoundedRectangle,
        LiquidRoundedSuperellipse,
        LiquidShape,
        MatchPolicy,
        MotionTraits,
        RectAnimation,
        RectVelocity,
        Spring;
export 'src/motions/large_title_snap.dart' show LargeTitleSnap;
export 'src/motions/lens_motion.dart' show LensMotion;
export 'src/motions/lens_values.dart' show LensEvent, LensSelected, LensSlot;
export 'src/motions/list_highlight.dart' show ListRowHighlightMotion;
export 'src/motions/list_reorder.dart'
    show LayoutMotion, ListReorder, ListReorderPlacement;
export 'src/motions/list_row_animation.dart'
    show
        GlassListRowAnimation,
        LayoutPlanner,
        ListEditMotion,
        ListRowPlanner,
        MotionValue,
        OutlineDisclosureMotion;
export 'src/motions/menu_context_hold.dart' show ContextHoldMotion;
export 'src/motions/menu_event.dart'
    show MenuActivated, MenuEvent, MenuHighlightChanged;
export 'src/motions/menu_layout.dart' show GlassMenuMetrics, MenuLayout;
export 'src/motions/menu_motion.dart' show MenuMotion;
export 'src/motions/menu_placed.dart'
    show MenuPlaced, MenuPlacedKind, MenuTarget, MenuTargetKind;
export 'src/motions/menu_specs.dart'
    show
        MenuDividerSpec,
        MenuLoadingSpec,
        MenuRowSpec,
        MenuSectionSpec,
        MenuSpec,
        MenuSpecSize,
        MenuWidgetSpec;
export 'src/motions/menu_values.dart'
    show
        GlassOutline,
        MenuArea,
        MenuAttachment,
        MenuBlob,
        MenuBody,
        MenuCapsuleSource,
        MenuCard,
        MenuFlexShape,
        MenuPlacement,
        MenuSource;
export 'src/motions/navigation_motion.dart'
    show
        NavigationPopMotion,
        PageFadeOpacity,
        PageMotion,
        PageSlideMotion,
        PredictiveBack;
export 'src/motions/page_control_motion.dart'
    show PageControlEvent, PageControlMotion, PageControlPicked;
export 'src/motions/part_presence.dart' show PartPresence, Presence;
export 'src/motions/picker_cylinder.dart' show GlassPickerCylinder;
export 'src/motions/popover_motion.dart'
    show
        GlassPopoverArrowDirection,
        PopoverMotion,
        PopoverPlacement,
        placePopover;
export 'src/motions/popover_shape.dart' show PopoverShape;
export 'src/motions/progress_motion.dart' show ProgressMotion;
export 'src/motions/refresh_motion.dart' show RefreshMotion;
export 'src/motions/scroll_indicator_motion.dart'
    show GlassScrollIndicatorShade, ScrollIndicatorMotion;
export 'src/motions/search_motion.dart'
    show SearchMotion, SearchTabGeometry, TabBarGroupSpan, searchTabLayout;
export 'src/motions/search_tab_motion.dart' show SearchTabMotion;
export 'src/motions/segment_highlight_motion.dart' show SegmentHighlightMotion;
export 'src/motions/selector_motion.dart'
    show
        GlassSegmentedMetrics,
        SegmentedSelectorLayout,
        SelectorGeometry,
        SelectorLayout,
        TabBarSelectorLayout;
export 'src/motions/sheet_event.dart'
    show SheetDetentChanged, SheetDismissRefused, SheetDismissed, SheetEvent;
export 'src/motions/sheet_layout.dart'
    show
        EdgeAttachedSheetStance,
        FloatingSheetStance,
        FormSheetStance,
        FullScreenSheetStance,
        GlassSheetDetent,
        GlassSizeClass,
        SheetDetentHeights,
        SheetLayout,
        SheetRecede,
        SheetStance;
export 'src/motions/sheet_motion.dart'
    show Projection, SheetMotion, SheetZoom, Sourced;
export 'src/motions/slider_motion.dart'
    show
        GlassSliderMetrics,
        SliderChangeEnded,
        SliderChanged,
        SliderEvent,
        SliderFelt,
        SliderMotion,
        SliderTrackEnds;
export 'src/motions/small_lens_motion.dart' show SmallLensMotion;
export 'src/motions/split_view_motion.dart' show SplitViewMotion;
export 'src/motions/stacked_search_motion.dart' show StackedSearchMotion;
export 'src/motions/swipe_actions_motion.dart'
    show GlassSwipeSide, SwipeActionsMotion, SwipeRelease, SwipeReleaseResult;
export 'src/motions/switch_motion.dart'
    show
        GlassSwitchMetrics,
        SwitchChanged,
        SwitchEvent,
        SwitchMotion,
        SwitchShown;
export 'src/motions/tab_bar_hiding_motion.dart' show TabBarHidingMotion;
export 'src/motions/tab_bar_layout.dart'
    show
        GlassEnvironment,
        GlassTabBarMetrics,
        TabBarButtonSpan,
        TabBarGroupGeometry,
        TabBarHost,
        TabBarLayout,
        tabBarGroupGeometry;
export 'src/motions/tab_circle_motion.dart' show TabCircleMotion;
export 'src/motions/tab_minimize.dart'
    show GlassTabBarMinimizeBehavior, ScrollAway, TabBarMinimizeMotion;
export 'src/motions/tab_sidebar_motion.dart' show TabSidebarMotion;
export 'src/motions/text_loupe_motion.dart' show TextLoupeMotion;
export 'src/motions/toast_motion.dart' show RubberBand, ToastMotion;
export 'src/motions/touch_glow.dart' show TouchGlowMotion;
export 'src/motions/zoom_frame.dart' show ZoomPlacement;
export 'src/motions/zoom_page_motion.dart' show ZoomPageMotion;
