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
/// `GlassEditMenu`, `GlassTooltip`, a mouse's hint, and `showGlassToast`,
/// which shows a `GlassToast` on a `GlassToaster`.
///
/// For the app developer: put one in and it works. A widget with a look of its
/// own has a `*Style` beside it, shaped like Flutter's `ButtonStyle`, and
/// looks a field up in its own style, then in the theme's style of that type,
/// then in its defaults (`GlassTheme.resolveStyle`). A theme keeps one style
/// per widget class: every kind of `GlassButton` reads the theme's
/// `GlassButtonStyle` and keeps its own defaults under it.
///
/// It promises that every widget moves by the measured laws of `motions`
/// and works with every renderer: no widget asks which renderer draws it.
library;

export 'src/widgets/controls/activity_indicator.dart'
    show
        GlassActivityIndicator,
        GlassActivityIndicatorBuilder,
        GlassActivityIndicatorDetails,
        GlassActivityIndicatorSize,
        GlassActivityIndicatorSpokes,
        GlassActivityIndicatorStyle;
export 'src/widgets/controls/badge.dart' show GlassBadge, GlassBadgeStyle;
export 'src/widgets/controls/button.dart'
    show GlassButton, GlassButtonFill, GlassButtonLabel, GlassControlSize;
export 'src/widgets/controls/button_style.dart' show GlassButtonStyle;
export 'src/widgets/controls/clear_button.dart' show GlassClearButton;
export 'src/widgets/controls/date_picker.dart'
    show
        GlassCountDownPicker,
        GlassDatePicker,
        GlassDatePickerArrowChevron,
        GlassDatePickerDayCell,
        GlassDatePickerTitleLabel,
        GlassMonthYearPicker,
        GlassTimePicker;
export 'src/widgets/controls/date_picker_style.dart' show GlassDatePickerStyle;
export 'src/widgets/controls/list.dart'
    show
        GlassListAccessory,
        GlassListAccessoryDisplay,
        GlassListBackground,
        GlassListContextMenu,
        GlassListEditing,
        GlassListEditingDetails,
        GlassListLayout,
        GlassListRow,
        GlassListRowBody,
        GlassListRowMark,
        GlassListSection,
        GlassListSelectionController,
        GlassSliverListSection,
        GlassTextFieldRow;
export 'src/widgets/controls/list_section_index.dart'
    show GlassSectionIndex, GlassSectionIndexStyle;
export 'src/widgets/controls/list_style.dart'
    show GlassListRowBodyBuilder, GlassListRowBodyDetails, GlassListStyle;
export 'src/widgets/controls/page_control.dart'
    show GlassPageControl, GlassPageControlIndicators, GlassPageControlStyle;
export 'src/widgets/controls/picker.dart'
    show GlassPicker, GlassPickerColumn, GlassPickerStyle;
export 'src/widgets/controls/progress_view.dart'
    show
        GlassProgressBar,
        GlassProgressView,
        GlassProgressViewBuilder,
        GlassProgressViewDetails,
        GlassProgressViewKind,
        GlassProgressViewStyle;
export 'src/widgets/controls/refresh_control.dart'
    show GlassRefreshControlStyle, GlassSliverRefreshControl;
export 'src/widgets/controls/scroll_indicator.dart'
    show GlassScrollIndicator, RenderGlassScrollIndicator;
export 'src/widgets/controls/search_field.dart'
    show GlassSearchField, GlassSearchFieldStyle;
export 'src/widgets/controls/search_glyphs.dart'
    show GlassCloseIcon, GlassSearchIcon;
export 'src/widgets/controls/segmented_control.dart'
    show GlassSegment, GlassSegmentedControl, GlassSegmentedStyle;
export 'src/widgets/controls/selector_glass.dart'
    show GlassSelectorBody, GlassSelectorLens;
export 'src/widgets/controls/slider.dart'
    show GlassSlider, GlassSliderStyle, GlassSliderThumb, GlassSliderTrack;
export 'src/widgets/controls/stepper.dart'
    show GlassStepper, GlassStepperPlatter, GlassStepperSign, GlassStepperStyle;
export 'src/widgets/controls/swipe_actions.dart'
    show GlassSwipeActionButton, GlassSwipeActions, GlassSwipeActionsStyle;
export 'src/widgets/controls/switch.dart'
    show
        GlassSwitch,
        GlassSwitchKnob,
        GlassSwitchLabels,
        GlassSwitchStyle,
        GlassSwitchTrack;
export 'src/widgets/controls/text_field.dart'
    show
        GlassClearButtonMode,
        GlassTextField,
        GlassTextFieldBorderStyle,
        GlassTextFieldStyle;
export 'src/widgets/controls/text_loupe.dart' show GlassTextLoupe;
export 'src/widgets/controls/text_view.dart'
    show GlassTextView, GlassTextViewStyle;
export 'src/widgets/controls/wheel_frame.dart'
    show GlassWheelFade, GlassWheelFrame;
export 'src/widgets/navigation/arrangement.dart' show GlassArrangement;
export 'src/widgets/navigation/bar.dart'
    show GlassBackChevron, debugIsGlassBackButton, debugIsGlassBarItem;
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
        GlassBarSpacer;
export 'src/widgets/navigation/chrome.dart'
    show
        GlassBarEdge,
        GlassScaffoldBar,
        GlassScrollEdgeEffect,
        GlassScrollEdgeEffects;
export 'src/widgets/navigation/chrome_content_scroll.dart'
    show GlassContentScroll;
export 'src/widgets/navigation/chrome_keyboard_bar.dart' show GlassKeyboardBar;
export 'src/widgets/navigation/chrome_page_scaffold.dart'
    show GlassPageScaffold;
export 'src/widgets/navigation/chrome_safe_area_bar.dart' show GlassSafeAreaBar;
export 'src/widgets/navigation/column_divider.dart' show GlassColumnDivider;
export 'src/widgets/navigation/floating_tab_bar.dart' show GlassFloatingTabBar;
export 'src/widgets/navigation/keyboard_guide.dart' show GlassKeyboardGuide;
export 'src/widgets/navigation/navigation_bar.dart' show GlassNavigationBar;
export 'src/widgets/navigation/navigation_bar_style.dart'
    show GlassNavigationBarStyle;
export 'src/widgets/navigation/page_route.dart'
    show GlassPage, GlassPageRoute, GlassZoomSource;
export 'src/widgets/navigation/page_scroll_physics.dart'
    show GlassPageScrollPhysics;
export 'src/widgets/navigation/page_view.dart'
    show GlassPageIndexDisplay, GlassPageView;
export 'src/widgets/navigation/pane.dart' show GlassPane;
export 'src/widgets/navigation/pinned_headers.dart' show GlassPinnedSection;
export 'src/widgets/navigation/split_view.dart'
    show
        GlassSplitView,
        GlassSplitViewColumn,
        GlassSplitViewController,
        GlassToggleSidebarIntent;
export 'src/widgets/navigation/tab_bar.dart'
    show
        GlassTabAccessoryPlacement,
        GlassTabBar,
        GlassTabBarAccessoryBuilder,
        GlassTabBarAccessoryDetails,
        GlassTabBarAction,
        GlassTabBarStyle,
        GlassTabBarTrailingBuilder,
        GlassTabBarTrailingDetails,
        GlassTabDestination;
export 'src/widgets/navigation/tab_layout.dart'
    show
        GlassTabLayout,
        GlassTabLayoutPolicy,
        GlassTabLayoutState,
        GlassTabListMode,
        GlassTabListState,
        GlassTabPlacement,
        GlassTabSidebarPanel,
        GlassWidthRange;
export 'src/widgets/navigation/tab_scaffold.dart'
    show
        GlassSelectTabIntent,
        GlassTab,
        GlassTabController,
        GlassTabPage,
        GlassTabScaffold,
        GlassTabSidebar,
        GlassTabSidebarRow,
        GlassTabSidebarRowBuilder,
        GlassTabSidebarRowDetails,
        GlassTabSidebarStyle,
        GlassTabStack;
export 'src/widgets/navigation/toolbar.dart'
    show GlassToolbar, GlassToolbarStyle;
export 'src/widgets/presentations/alert.dart'
    show
        GlassAlert,
        GlassAlertAction,
        GlassAlertActions,
        GlassAlertBuilder,
        GlassAlertDetails,
        GlassAlertFields,
        GlassAlertForm,
        GlassAlertStyle,
        GlassAlertTextField,
        glassActionSheetRoute,
        glassAlertRoute,
        showGlassActionSheet,
        showGlassAlert;
export 'src/widgets/presentations/date_picker.dart'
    show GlassCompactDatePicker, GlassDatePickerMode;
export 'src/widgets/presentations/edit_menu.dart' show GlassEditMenu;
export 'src/widgets/presentations/full_screen.dart'
    show GlassFullScreenTransition, glassFullScreenRoute, showGlassFullScreen;
export 'src/widgets/presentations/menu_anchor.dart'
    show
        GlassContextMenu,
        GlassMenuAnchor,
        GlassMenuAnchorChildBuilder,
        GlassMenuController;
export 'src/widgets/presentations/menu_entries.dart'
    show
        GlassMenuDeferred,
        GlassMenuDivider,
        GlassMenuElementSize,
        GlassMenuEntry,
        GlassMenuIconVisibility,
        GlassMenuItem,
        GlassMenuItemState,
        GlassMenuOrder,
        GlassMenuSection,
        GlassMenuSelection,
        GlassMenuWidget,
        GlassPopUpItem,
        GlassSubmenu;
export 'src/widgets/presentations/menu_parts.dart'
    show
        GlassMenuCheckmark,
        GlassMenuHeaderBuilder,
        GlassMenuHeaderDetails,
        GlassMenuHighlight,
        GlassMenuHighlightBuilder,
        GlassMenuHighlightDetails,
        GlassMenuRow,
        GlassMenuRowBuilder,
        GlassMenuRowDetails,
        GlassMenuSectionHeader;
export 'src/widgets/presentations/menu_style.dart'
    show GlassMenuMotionStyle, GlassMenuStyle;
export 'src/widgets/presentations/pop_up_button.dart'
    show GlassPopUpButton, GlassPopUpButtonBuilder, GlassPopUpButtonDetails;
export 'src/widgets/presentations/popover.dart'
    show
        GlassPopoverAdaptation,
        GlassPopoverAdaptsTo,
        GlassPopoverStyle,
        glassPopoverRoute,
        showGlassPopover;
export 'src/widgets/presentations/sheet.dart'
    show
        GlassSheet,
        GlassSheetBackground,
        GlassSheetBackgroundBuilder,
        GlassSheetBackgroundDetails,
        GlassSheetCapsule,
        GlassSheetController,
        GlassSheetGrabber,
        GlassSheetGrabberBuilder,
        GlassSheetGrabberDetails,
        GlassSheetMotionStyle,
        GlassSheetPlacement,
        GlassSheetSizing,
        GlassSheetStyle,
        glassSheetRoute,
        showGlassSheet;
export 'src/widgets/presentations/toast.dart'
    show
        GlassToast,
        GlassToastAction,
        GlassToastBuilder,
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
        GlassTooltipStyle;
