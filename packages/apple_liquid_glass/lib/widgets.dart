/// The finished iOS widgets: controls, bars and presentations.
///
/// Controls: `GlassButton` (glass, and plain without glass), `GlassSwitch`,
/// `GlassSlider`, `GlassStepper`, `GlassSegmentedControl`, `GlassPageControl`,
/// `GlassPicker`, `GlassDatePicker`, `GlassTimePicker`,
/// `GlassCountDownPicker`, `GlassMonthYearPicker`, `GlassProgressView`,
/// `GlassActivityIndicator` and `GlassBadge`.
///
/// Text: `GlassTextField`, `GlassTextView` and `GlassSearchField` with its
/// glyphs `GlassSearchIcon` and `GlassCloseIcon`, and the loupe they raise
/// (`GlassTextLoupe`).
///
/// Lists: `GlassListRow` and its sections, `GlassListBackground`,
/// `GlassSectionIndex`, `GlassListContextMenu`, `GlassSwipeActions` and
/// `GlassSliverRefreshControl`.
///
/// Bars and pages: `GlassNavigationBar`, `GlassToolbar`, `GlassTabBar` with
/// its action circle (`GlassTabBarAction`), `GlassTabScaffold` with its
/// `GlassTabSidebar`, which `GlassFloatingTabBar` takes apart for an app that
/// keeps its tabs' pages, `GlassPageScaffold` with what scrolls under the
/// bars (large titles, scroll edge effects, `GlassPinnedSection`), the bars
/// of an app's own (`GlassSafeAreaBar`, `GlassKeyboardBar`), `GlassPageRoute`
/// with its zoom transition, `GlassPageView`, `GlassSplitView`, a sidebar
/// beside its content, with its `GlassSplitViewController`, `GlassArrangement`,
/// and the bar items the bars hold (`GlassBarItem`: `GlassBarButton`, plain
/// or prominent, `GlassBarCustomItem`, `GlassBarSearchItem`; `GlassBarSpacer`).
///
/// Presentations: `GlassMenuAnchor`, which grows a menu out of any control,
/// `GlassPopUpButton` and `GlassContextMenu`, with their entries;
/// `showGlassAlert`, `showGlassActionSheet`, `showGlassSheet`,
/// `showGlassPopover`, `showGlassFullScreen`, `GlassCompactDatePicker`,
/// `GlassEditMenu`, `GlassTooltip`, a mouse's hint, `GlassLargeContentViewer`,
/// which shows a held control large at the accessibility text sizes, and
/// `showGlassToast`, which shows a `GlassToast` on a `GlassToaster`.
///
/// For the app developer: put one in and it works. A widget with a look of its
/// own has a `*Style` beside it, shaped like Flutter's `ButtonStyle`, and
/// looks a field up in its own style, then in the theme's style of that type,
/// then in its defaults (`GlassTheme.resolveStyle`). A theme keeps one style
/// per widget class: every kind of `GlassButton` reads the theme's
/// `GlassButtonStyle` and keeps its own defaults under it.
///
/// It promises that every widget moves by the measured laws of `motion_laws`
/// and works with every renderer: no widget asks which renderer draws it.
library;

export 'src/widgets/controls/activity_indicator.dart'
    show
        GlassActivityIndicator,
        GlassActivityIndicatorBuilder,
        GlassActivityIndicatorDetails,
        GlassActivityIndicatorSize,
        GlassActivityIndicatorSpokes,
        GlassActivityIndicatorStyle,
        GlassStyle;
export 'src/widgets/controls/badge.dart' show GlassBadge, GlassBadgeStyle;
export 'src/widgets/controls/button.dart'
    show
        GlassButton,
        GlassButtonFill,
        GlassButtonLabel,
        GlassButtonRole,
        GlassControlSize,
        GlassTextRole,
        LiquidOval,
        LiquidPathShape,
        LiquidRoundedRectangle,
        LiquidRoundedSuperellipse,
        LiquidShape;
export 'src/widgets/controls/button_style.dart'
    show GlassButtonDetails, GlassButtonStyle;
export 'src/widgets/controls/clear_button.dart' show GlassClearButton;
export 'src/widgets/controls/date_picker.dart'
    show
        GlassCountDownPicker,
        GlassDatePicker,
        GlassDatePickerArrowChevron,
        GlassDatePickerArrowDetails,
        GlassDatePickerDayCell,
        GlassDatePickerDayDetails,
        GlassDatePickerTitleDetails,
        GlassDatePickerTitleLabel,
        GlassHighlightLook,
        GlassMonthYearPicker,
        GlassTextScale,
        GlassTimePicker;
export 'src/widgets/controls/date_picker_style.dart'
    show
        GlassDateBounds,
        GlassDatePickerLabelBuilder,
        GlassDatePickerLabelDetails,
        GlassDatePickerMonthYearDetails,
        GlassDatePickerStyle,
        GlassDatePickerWeekdayDetails;
export 'src/widgets/controls/list.dart'
    show
        GlassListAccessory,
        GlassListAccessoryDisplay,
        GlassListBackground,
        GlassListContextMenu,
        GlassListDrag,
        GlassListEditing,
        GlassListEditingDetails,
        GlassListLayout,
        GlassListRow,
        GlassListRowAnimation,
        GlassListRowBody,
        GlassListRowMark,
        GlassListSection,
        GlassListSelection,
        GlassListSelectionController,
        GlassSliverListSection,
        GlassSwitchRow,
        GlassTextFieldRow;
export 'src/widgets/controls/list_section_index.dart'
    show
        GlassSectionIndex,
        GlassSectionIndexBuilder,
        GlassSectionIndexDetails,
        GlassSectionIndexStyle,
        GlassSectionIndexTarget,
        GlassSectionIndexTitleBuilder,
        GlassSectionIndexTitleDetails;
export 'src/widgets/controls/list_style.dart'
    show GlassListRowBodyBuilder, GlassListRowBodyDetails, GlassListStyle;
export 'src/widgets/controls/loupe.dart' show GlassLoupe;
export 'src/widgets/controls/page_control.dart'
    show
        GlassDynamicColor,
        GlassPageControl,
        GlassPageControlBackground,
        GlassPageControlDetails,
        GlassPageControlIndicators,
        GlassPageControlPose,
        GlassPageControlStyle,
        GlassPageControlTimer;
export 'src/widgets/controls/picker.dart'
    show
        GlassPicker,
        GlassPickerBandBuilder,
        GlassPickerBandDetails,
        GlassPickerColumn,
        GlassPickerStyle;
export 'src/widgets/controls/progress_view.dart'
    show
        GlassProgressBar,
        GlassProgressView,
        GlassProgressViewBuilder,
        GlassProgressViewDetails,
        GlassProgressViewKind,
        GlassProgressViewStyle;
export 'src/widgets/controls/refresh_control.dart'
    show
        GlassRefreshBuilder,
        GlassRefreshControlStyle,
        GlassRefreshController,
        GlassRefreshDetails,
        GlassRefreshSpin,
        GlassSliverRefreshControl;
export 'src/widgets/controls/scroll_indicator.dart'
    show
        GlassScrollIndicator,
        GlassScrollIndicatorShade,
        GlassScrollIndicatorStyle;
export 'src/widgets/controls/search_field.dart'
    show GlassSearchField, GlassSearchFieldDetails, GlassSearchFieldStyle;
export 'src/widgets/controls/search_glyphs.dart'
    show GlassCloseIcon, GlassSearchIcon;
export 'src/widgets/controls/segmented_control.dart'
    show
        GlassSegment,
        GlassSegmentedControl,
        GlassSegmentedControlMetrics,
        GlassSegmentedControlStyle,
        GlassSelectorDetails;
export 'src/widgets/controls/selector_glass.dart'
    show GlassRole, GlassSelectorBody, GlassSelectorLens;
export 'src/widgets/controls/slider.dart'
    show
        GlassSlider,
        GlassSliderDetails,
        GlassSliderMetrics,
        GlassSliderStyle,
        GlassSliderThumb,
        GlassSliderTrack;
export 'src/widgets/controls/stepper.dart'
    show
        GlassStepper,
        GlassStepperDetails,
        GlassStepperHalf,
        GlassStepperMetrics,
        GlassStepperPlatter,
        GlassStepperSign,
        GlassStepperStyle;
export 'src/widgets/controls/swipe_actions.dart'
    show
        GlassSwipeAction,
        GlassSwipeActionButton,
        GlassSwipeActionDetails,
        GlassSwipeActions,
        GlassSwipeActionsController,
        GlassSwipeActionsMotionStyle,
        GlassSwipeActionsStyle,
        GlassSwipeSide;
export 'src/widgets/controls/switch.dart'
    show
        GlassSwitch,
        GlassSwitchDetails,
        GlassSwitchLabels,
        GlassSwitchMetrics,
        GlassSwitchStyle,
        GlassSwitchThumb,
        GlassSwitchTrack;
export 'src/widgets/controls/text_field.dart'
    show
        GlassClearButtonMode,
        GlassTextField,
        GlassTextFieldBorderStyle,
        GlassTextFieldDetails,
        GlassTextFieldStyle;
export 'src/widgets/controls/text_loupe.dart'
    show GlassTextLoupe, GlassTextLoupeDetails;
export 'src/widgets/controls/text_view.dart'
    show GlassTextView, GlassTextViewStyle, revealGlassText;
export 'src/widgets/controls/wheel_frame.dart'
    show GlassWheelFade, GlassWheelFadeStop, GlassWheelFrame;
export 'src/widgets/navigation/arrangement.dart'
    show
        GlassArrangement,
        GlassArrangementLayout,
        GlassArrangementPlacement,
        GlassArrangementState,
        GlassDimension,
        GlassDimensionRange,
        GlassOverlayArrangement,
        GlassSplitArrangement,
        GlassSplitProperties;
export 'src/widgets/navigation/bar.dart'
    show GlassBackChevron, debugGlassBarItemOf;
export 'src/widgets/navigation/bar_entry.dart'
    show
        GlassBackButtonDisplayMode,
        GlassBarButton,
        GlassBarCustomItem,
        GlassBarEntry,
        GlassBarItem,
        GlassBarItemBuilder,
        GlassBarItemDetails,
        GlassBarItemPriority,
        GlassBarItemStyle,
        GlassBarSearchItem,
        GlassBarSpacer,
        GlassSearchController,
        GlassTitleItemWidth,
        KeyShortcut;
export 'src/widgets/navigation/bar_parts.dart'
    show
        GlassBarBackground,
        GlassBarBackgroundBuilder,
        GlassBarBackgroundDetails,
        GlassBarCapsule,
        GlassBarCapsuleBuilder,
        GlassBarCapsuleDetails;
export 'src/widgets/navigation/chrome.dart'
    show
        GlassBarScrollEdge,
        GlassScaffoldBar,
        GlassScrollEdgeEffect,
        GlassScrollEdgeEffects;
export 'src/widgets/navigation/chrome_content_scroll.dart'
    show GlassContentScroll, GlassKeyboardDismissBehavior, MotionScroll;
export 'src/widgets/navigation/chrome_keyboard_bar.dart' show GlassKeyboardBar;
export 'src/widgets/navigation/chrome_page_scaffold.dart'
    show GlassPageScaffold;
export 'src/widgets/navigation/chrome_safe_area_bar.dart' show GlassSafeAreaBar;
export 'src/widgets/navigation/column_divider.dart'
    show
        AdjustRange,
        GlassColumnDivider,
        GlassColumnDividerBuilder,
        GlassColumnDividerDetails,
        GlassColumnDividerStyle,
        ValueCommand;
export 'src/widgets/navigation/floating_tab_bar.dart' show GlassFloatingTabBar;
export 'src/widgets/navigation/navigation_bar.dart'
    show GlassNavigationBar, GlassNavigationSearchPlacement, MotionNamespace;
export 'src/widgets/navigation/navigation_bar_style.dart'
    show GlassNavigationBarStyle;
export 'src/widgets/navigation/page_route.dart'
    show
        GlassPage,
        GlassPageRoute,
        GlassZoomSource,
        GlassZoomTarget,
        MotionSource,
        PresentationPageRoute;
export 'src/widgets/navigation/page_scroll_physics.dart'
    show GlassPageScrollPhysics, WheelScrollPhysics;
export 'src/widgets/navigation/page_style.dart' show GlassPageStyle;
export 'src/widgets/navigation/page_view.dart'
    show GlassPageIndexDisplay, GlassPageView;
export 'src/widgets/navigation/pane.dart' show GlassPane;
export 'src/widgets/navigation/pinned_headers.dart' show GlassPinnedSection;
export 'src/widgets/navigation/split_view.dart'
    show
        GlassSidebarButtonBuilder,
        GlassSidebarButtonDetails,
        GlassSplitView,
        GlassSplitViewColumn,
        GlassSplitViewController,
        GlassSplitViewMode,
        GlassSplitViewState,
        GlassSplitViewStyle,
        GlassToggleSidebarIntent,
        GlassWidthRange;
export 'src/widgets/navigation/tab_bar.dart'
    show
        GlassContainerSlot,
        GlassTabAccessoryPlacement,
        GlassTabBar,
        GlassTabBarAccessory,
        GlassTabBarAccessoryBuilder,
        GlassTabBarAccessoryDetails,
        GlassTabBarAction,
        GlassTabBarCustomTrailing,
        GlassTabBarItem,
        GlassTabBarItemBuilder,
        GlassTabBarItemDetails,
        GlassTabBarMetrics,
        GlassTabBarMinimizeBehavior,
        GlassTabBarSearch,
        GlassTabBarStyle,
        GlassTabBarTrailing,
        GlassTabBarTrailingBuilder,
        GlassTabBarTrailingDetails,
        GlassTabDestination,
        GlassTabDrop,
        GlassTabGroup,
        MotionDrop;
export 'src/widgets/navigation/tab_layout.dart'
    show
        GlassTabLayout,
        GlassTabLayoutPolicy,
        GlassTabLayoutState,
        GlassTabPlacement,
        GlassTabSidebarPanel;
export 'src/widgets/navigation/tab_scaffold.dart'
    show
        GlassSelectTabIntent,
        GlassTab,
        GlassTabController,
        GlassTabScaffold,
        GlassTabSidebar,
        GlassTabSidebarRow,
        GlassTabSidebarRowBuilder,
        GlassTabSidebarRowDetails,
        GlassTabSidebarStyle,
        GlassTabStack,
        GlassTabs;
export 'src/widgets/navigation/toolbar.dart'
    show Glass, GlassBarMetrics, GlassToolbar, GlassToolbarStyle;
export 'src/widgets/presentations/alert.dart'
    show
        GlassAlert,
        GlassAlertAction,
        GlassAlertActionBuilder,
        GlassAlertActionButton,
        GlassAlertActionDetails,
        GlassAlertActions,
        GlassAlertBackground,
        GlassAlertBackgroundBuilder,
        GlassAlertBackgroundDetails,
        GlassAlertBuilder,
        GlassAlertCancel,
        GlassAlertCommand,
        GlassAlertDetails,
        GlassAlertFields,
        GlassAlertForm,
        GlassAlertMetrics,
        GlassAlertStyle,
        GlassAlertTextField,
        GlassAnchor,
        GlassPopoverArrowDirection,
        MotionSelection,
        PopoverShape,
        PresentationLevel,
        PresentationRoute,
        glassActionSheetRoute,
        glassAlertRoute,
        showGlassActionSheet,
        showGlassAlert,
        showGlassConfirmation;
export 'src/widgets/presentations/context_menu.dart' show GlassContextMenu;
export 'src/widgets/presentations/date_picker.dart'
    show GlassCompactDatePicker, GlassDatePickerMode;
export 'src/widgets/presentations/edit_menu.dart' show GlassEditMenu;
export 'src/widgets/presentations/full_screen.dart'
    show
        FullScreenMotion,
        GlassFullScreenTransition,
        MotionAnimation,
        glassFullScreenRoute,
        showGlassFullScreen;
export 'src/widgets/presentations/large_content.dart'
    show GlassLargeContentViewer;
export 'src/widgets/presentations/menu_anchor.dart'
    show
        GlassMenuAccessoryAlignment,
        GlassMenuAnchor,
        GlassMenuAnchorChildBuilder,
        GlassMenuController,
        GlassMenuDeferred,
        GlassMenuDivider,
        GlassMenuElementSize,
        GlassMenuEntry,
        GlassMenuItem,
        GlassMenuItemState,
        GlassMenuOrder,
        GlassMenuSection,
        GlassMenuSelection,
        GlassMenuWidget,
        GlassPopUpItem,
        GlassSubmenu,
        KeyShortcut,
        MenuSource;
export 'src/widgets/presentations/menu_parts.dart'
    show
        GlassMenuBackground,
        GlassMenuBackgroundBuilder,
        GlassMenuBackgroundDetails,
        GlassMenuCheckmark,
        GlassMenuHeaderBuilder,
        GlassMenuHeaderDetails,
        GlassMenuHighlight,
        GlassMenuHighlightBuilder,
        GlassMenuHighlightDetails,
        GlassMenuMetrics,
        GlassMenuRow,
        GlassMenuRowBuilder,
        GlassMenuRowDetails,
        GlassMenuSectionHeader,
        GlassMenuSubmenuHeaderBuilder,
        GlassMenuSubmenuHeaderDetails,
        GlassMenuSubmenuHeaderFrame,
        MenuPlaced,
        RawGlassMenuBackgroundDetails,
        RawGlassMenuElementDetails,
        RawGlassMenuHeaderDetails,
        RawGlassMenuHighlightDetails,
        RawGlassMenuRowDetails,
        RawGlassMenuSubmenuHeaderDetails;
export 'src/widgets/presentations/menu_style.dart'
    show GlassMenuMotionStyle, GlassMenuStyle, Spring;
export 'src/widgets/presentations/menu_submenu_header.dart'
    show GlassMenuSubmenuHeader;
export 'src/widgets/presentations/motion_style.dart'
    show
        ContentTransition,
        GlassPresentationMotionStyle,
        MotionAnimation,
        MotionPose,
        Spring,
        TimingCurve;
export 'src/widgets/presentations/pop_up_button.dart'
    show
        GlassPopUpButton,
        GlassPopUpButtonBuilder,
        GlassPopUpButtonChevrons,
        GlassPopUpButtonDetails,
        GlassPopUpButtonStyle;
export 'src/widgets/presentations/popover.dart'
    show
        GlassEnvironment,
        GlassPopoverAdaptation,
        GlassPopoverAdaptsTo,
        GlassPopoverBackground,
        GlassPopoverBackgroundBuilder,
        GlassPopoverDetails,
        GlassPopoverStyle,
        PopoverShape,
        glassPopoverRoute,
        showGlassPopover;
export 'src/widgets/presentations/sheet.dart'
    show
        EdgeAttachedSheetStance,
        FloatingSheetStance,
        FormSheetStance,
        FullScreenSheetStance,
        GlassFrame,
        GlassSheet,
        GlassSheetBackground,
        GlassSheetBackgroundBuilder,
        GlassSheetBackgroundDetails,
        GlassSheetCapsule,
        GlassSheetController,
        GlassSheetDetent,
        GlassSheetDragHandle,
        GlassSheetDragHandleBuilder,
        GlassSheetDragHandleDetails,
        GlassSheetMotionStyle,
        GlassSheetPlacement,
        GlassSheetSizing,
        GlassSheetStyle,
        InsetSheetStance,
        Projection,
        RawGlassSheetBackgroundDetails,
        RawGlassSheetDragHandleDetails,
        SheetStance,
        glassSheetRoute,
        showGlassSheet;
export 'src/widgets/presentations/toast.dart'
    show
        GlassToast,
        GlassToastAction,
        GlassToastBackground,
        GlassToastBuilder,
        GlassToastContent,
        GlassToastDetails,
        GlassToastEntry,
        GlassToastMetrics,
        GlassToastStyle,
        GlassToaster,
        showGlassToast;
export 'src/widgets/presentations/tooltip.dart'
    show
        GlassTooltip,
        GlassTooltipBuilder,
        GlassTooltipConfiguration,
        GlassTooltipDetails,
        GlassTooltipMetrics,
        GlassTooltipPanel,
        GlassTooltipStyle,
        RawGlassTooltipDetails;
