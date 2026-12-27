import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/media.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion_laws/split_view_motion.dart'
    show SplitViewMotionInternal;
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_entry.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_navigators.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_page_scaffold.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/column_divider.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_supplements.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_background.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_route.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/pane.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/reading_parts.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/sidebar_glyph.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/navigation/split_view.style.g.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/split_view_layout.dart';

/// Shows or hides the sidebar closest to the focus: the primary column of
/// a [GlassSplitView], or the tab sidebar of a `GlassTabScaffold`.
///
/// UIKit: the `toggleSidebar:` action, Toggle Sidebar in the View menu
/// (control-command-S). Flutter: an [Intent] that [Shortcuts] map keys to.
///
/// A split view handles it side by side while its sidebar button shows, as
/// the button does. A tab scaffold handles it for the list column of the
/// selected tab first, then for its tab sidebar where the layout lets the
/// sidebar hide or fold. Where neither can, the intent goes on to the
/// handlers above. Both bind the platform's keys ([defaultShortcutsFor])
/// unless given other shortcuts, so an app maps other keys to the intent or
/// binds none.
///
/// See also:
///
///  * [GlassSplitView] and `GlassTabScaffold`, which handle it.
///  * `GlassSelectTabIntent`, which selects a tab.
final class const GlassToggleSidebarIntent() extends Intent {
  /// Creates the intent.
  this;

  static const Map<ShortcutActivator, Intent> _controlCommandS = {
    SingleActivator(
      LogicalKeyboardKey.keyS,
      control: true,
      meta: true,
      includeRepeats: false,
    ): GlassToggleSidebarIntent(),
  };

  /// The keys that toggle a sidebar on [platform]: control-command-S on iOS
  /// and macOS, as UIKit's View menu binds Toggle Sidebar, and none
  /// elsewhere, where no platform binds Toggle Sidebar and control-S
  /// saves.
  ///
  /// Flutter: `DefaultTextEditingShortcuts`, which binds by
  /// `defaultTargetPlatform`.
  static Map<ShortcutActivator, Intent> defaultShortcutsFor(
    TargetPlatform platform,
  ) => switch (platform) {
    TargetPlatform.iOS || TargetPlatform.macOS => _controlCommandS,
    TargetPlatform.android ||
    TargetPlatform.fuchsia ||
    TargetPlatform.linux ||
    TargetPlatform.windows => const {},
  };
}

/// The look of a [GlassSplitView]; a null field leaves it to the theme's
/// style, then the default.
///
/// See also:
///
///  * [GlassSplitView], which wears it.
///  * [GlassColumnDividerStyle], the look of its divider.
@immutable
final class const GlassSplitViewStyle({
  /// The background of the primary column's pages; by default a blue gray,
  /// 0xEAEFF2 in light and 0x181D20 in dark, on which a grouped list draws
  /// its cells 0xDBE0E3 and 0x272C2F.
  final Color? primaryBackgroundColor,

  /// The look of the sidebar button over the bar's items' style: its glyph
  /// takes [GlassBarItemStyle.foregroundColor] (the button always has an
  /// action); null leaves it to the bar's.
  ///
  /// The button shows a glyph alone and is never prominent, so the other
  /// fields draw nothing on it. A [GlassSplitView.sidebarButtonBuilder]'s
  /// button draws itself.
  final GlassBarItemStyle? sidebarButtonStyle,

  /// The look of the divider between the columns over the theme's
  /// [GlassColumnDividerStyle].
  final GlassColumnDividerStyle? dividerStyle,
}) extends GlassStyle<GlassSplitViewStyle> with _$GlassSplitViewStyle {
  /// Creates a style.
  this;
}

/// What a [GlassSplitView.sidebarButtonBuilder] builds the sidebar button
/// from.
///
/// See also:
///
///  * [GlassSidebarButtonBuilder], which gets them.
///  * [GlassSplitView], which fills them in.
@immutable
final class const GlassSidebarButtonDetails({
  /// Whether the primary column shows side by side, so the button hides it.
  required final bool shown,

  /// Shows the primary column where it is hidden and hides it where it
  /// shows, as the default button does.
  required final VoidCallback toggle,

  /// What a screen reader reads for the button: Hide Sidebar while the
  /// primary column shows, Show Sidebar while it is hidden, from the app's
  /// `GlassLocalizations`.
  required final String semanticLabel,
}) {
  /// Describes the sidebar button of a view whose primary column [shown]
  /// says, which [toggle] shows or hides.
  this;
}

/// Builds the sidebar button of a [GlassSplitView] from [details].
typedef GlassSidebarButtonBuilder = Widget Function(
  BuildContext context,
  GlassSidebarButtonDetails details,
);

/// A column of a [GlassSplitView].
///
/// UIKit: `UISplitViewController.Column`.
enum GlassSplitViewColumn() {
  /// The sidebar at the leading side.
  primary,

  /// The content beside the sidebar.
  secondary,
}

/// How a [GlassSplitView] shows its columns until a hand or code shows or
/// hides the primary column.
///
/// UIKit: `UISplitViewController.DisplayMode`'s `secondaryOnly` and
/// `oneBesideSecondary`, and `isCollapsed`. SwiftUI:
/// `NavigationSplitViewVisibility`. Flutter: none.
///
/// See also:
///
///  * [GlassSplitView.mode], the mode a view is asked for.
///  * [GlassSplitViewController.mode], the mode of a view's last layout.
enum GlassSplitViewMode() {
  /// One stack of glass pages: the primary column at the bottom and the
  /// secondary pushed on it.
  stacked,

  /// Side by side, the primary column hidden until the sidebar button shows
  /// it.
  secondaryOnly,

  /// Side by side, the primary column showing.
  beside;

  /// UIKit's mode for a view [width] wide in [environment]: [stacked] where
  /// the window is compact across, [beside] where the primary column keeps
  /// [primaryWidth]'s minimum beside [minSecondaryWidth], and
  /// [secondaryOnly] between.
  ///
  /// Measured on the iOS 27.2 simulator: an iPad window stands the primary
  /// column beside the secondary once it keeps the primary's minimum of 280
  /// beside the secondary's 448 (iPad window passport, "Thresholds by window
  /// width").
  static GlassSplitViewMode automatic(
    GlassEnvironment environment,
    double width, {
    GlassWidthRange primaryWidth = GlassSplitView.defaultPrimaryWidth,
    double minSecondaryWidth = GlassSplitView.defaultMinSecondaryWidth,
  }) => !environment.isRegularWidth
      ? stacked
      : width - minSecondaryWidth >= primaryWidth.min
      ? beside
      : secondaryOnly;
}

/// The mode a split view asked for [mode] shows its columns in, and whether
/// its primary column shows side by side: as a hand or code chose
/// ([showsPrimary]), else in any mode but
/// [GlassSplitViewMode.secondaryOnly], which without a sidebar button shows
/// the primary column beside, as nothing could show it.
@internal
(GlassSplitViewMode, bool) glassSplitShown(
  GlassSplitViewMode mode, {
  required bool? showsPrimary,
  required bool showsSidebarButton,
}) {
  final shown = mode == GlassSplitViewMode.secondaryOnly && !showsSidebarButton
      ? GlassSplitViewMode.beside
      : mode;
  return (shown, showsPrimary ?? shown != GlassSplitViewMode.secondaryOnly);
}

/// A width a hand drags between [min] and [max], starting at a
/// preferred width in points or at a fraction of what holds it until it
/// does ([preferredIn]).
///
/// UIKit: `UISplitViewController`'s `minimumPrimaryColumnWidth`,
/// `maximumPrimaryColumnWidth`, `preferredPrimaryColumnWidth` and
/// `preferredPrimaryColumnWidthFraction`. Flutter: none.
///
/// See also:
///
///  * [GlassSplitView.primaryWidth], `GlassTabLayout.sidebarWidth` and
///    `GlassTabLayout.listWidth`, the widths given as ranges.
@immutable
final class GlassWidthRange {
  /// Creates a range from [min] to [max] that starts at
  /// [preferred].
  const GlassWidthRange({
    required this.min,
    required double preferred,
    required this.max,
  }) : _value = preferred,
       _fractional = false,
       assert(
         min <= preferred && preferred <= max,
         'GlassWidthRange: preferred, $preferred, lies between min, '
         '$min, and max, $max.',
       );

  /// Creates a range from [min] to [max] that starts at the
  /// [fraction] of the width that holds it.
  const GlassWidthRange.fraction(
    double fraction, {
    required this.min,
    required this.max,
  }) : _value = fraction,
       _fractional = true,
       assert(
         fraction >= 0 && fraction <= 1,
         'GlassWidthRange.fraction takes a part of the width, from 0 to 1, '
         'not $fraction: for points use GlassWidthRange(preferred: '
         '$fraction).',
       ),
       assert(
         min <= max,
         'GlassWidthRange.fraction: min, $min, must not be above max, $max.',
       );

  /// The narrowest a hand makes it.
  final double min;

  final double _value;
  final bool _fractional;

  /// The widest a hand makes it.
  final double max;

  /// The width until a hand gives it another, in something [width] wide,
  /// within [min] and [max].
  double preferredIn(double width) =>
      (_fractional ? _value * width : _value).clamp(min, max);

  @override
  bool operator ==(Object other) =>
      other is GlassWidthRange &&
      other.min == min &&
      other._value == _value &&
      other._fractional == _fractional &&
      other.max == max;

  @override
  int get hashCode => Object.hash(min, _value, _fractional, max);

  @override
  String toString() => _fractional
      ? 'GlassWidthRange.fraction($_value, $min, $max)'
      : 'GlassWidthRange($min, $_value, $max)';
}

/// Which columns of a [GlassSplitView] show and how wide its primary column
/// is.
///
/// UIKit: `UISplitViewController`'s `show(_:)`, `hide(_:)`, `isShowing(_:)`,
/// `displayMode`, `isCollapsed` and `preferredPrimaryColumnWidth`. Flutter: a
/// controller as `TabController` is one.
///
/// The view is the controller's only reader: a change from code moves the
/// view on a spring ([SplitViewMotion]) or pushes and pops its collapsed
/// stack, and a hand that drags the divider, taps the sidebar button or
/// goes back in the collapsed stack writes here, so an app that keeps what
/// the hand chose listens to the controller.
///
/// See also:
///
///  * [GlassSplitView], which reads it.
///  * [GlassToggleSidebarIntent], which shows and hides the primary column from
///    the keys.
base class GlassSplitViewController({
  var double? _primaryWidth,
  var bool? _showsPrimary,
}) extends ChangeNotifier {
  /// Creates a controller whose primary column is `primaryWidth` wide, or
  /// the view's preferred width when it is null, and shows side by side
  /// when `showsPrimary`, or as the view's mode says when it is null.
  this;

  GlassSplitViewMode? _mode;
  bool _secondaryOnTop = true;
  // Takes the pages of a view in page form off its stack, or null for a view
  // whose secondary column is one widget.
  VoidCallback? _popPages;

  /// The width a hand or code gave the primary column, or null for the
  /// view's preferred width.
  ///
  /// The view keeps the column within its limits whatever this asks; a
  /// drag of the divider writes where the hand let go, already within
  /// them.
  double? get primaryWidth => _primaryWidth;
  set primaryWidth(double? value) {
    if (value == _primaryWidth) return;
    _primaryWidth = value;
    notifyListeners();
  }

  /// Forgets the width a hand gave the primary column: the column returns
  /// to the view's preferred width on a spring.
  void resetPrimaryWidth() => primaryWidth = null;

  /// Whether a hand or code showed the primary column side by side, or
  /// null for the view's mode: it shows [GlassSplitViewMode.beside] and not
  /// [GlassSplitViewMode.secondaryOnly].
  ///
  /// [show] and [hide] write here side by side; null gives the column back
  /// to the view, as an app restoring what the user chose does.
  bool? get showsPrimary => _showsPrimary;
  set showsPrimary(bool? value) {
    if (value == _showsPrimary) return;
    _showsPrimary = value;
    notifyListeners();
  }

  /// What a hand or code chose of the primary column, to keep across
  /// launches: [primaryWidth] and [showsPrimary].
  ///
  /// ```dart
  /// controller.state = GlassSplitViewState.fromJson(saved);
  /// controller.addListener(() => store(controller.state.toJson()));
  /// ```
  ///
  /// Setting it replaces both and tells the listeners once.
  GlassSplitViewState get state => GlassSplitViewState(
    primaryWidth: _primaryWidth,
    showsPrimary: _showsPrimary,
  );
  set state(GlassSplitViewState value) {
    if (value == state) return;
    _primaryWidth = value.primaryWidth;
    _showsPrimary = value.showsPrimary;
    notifyListeners();
  }

  /// How the view showed its columns in its last layout, or null before
  /// its first; the listeners hear a change after the frame it happened in.
  GlassSplitViewMode? get mode => _mode;

  /// Whether [column] shows: side by side the secondary always does, and
  /// the primary as [showsPrimary] or the mode says, shown before the
  /// view's first layout; stacked, the column on top of the stack does,
  /// which is the secondary in a view with [GlassSplitView.secondaryPages]
  /// while it has any.
  bool isShowing(GlassSplitViewColumn column) => switch (column) {
    GlassSplitViewColumn.primary =>
      _mode == GlassSplitViewMode.stacked
          ? !_secondaryOnTop
          : glassSplitShown(
              _mode ?? GlassSplitViewMode.beside,
              showsPrimary: _showsPrimary,
              showsSidebarButton: true,
            ).$2,
    GlassSplitViewColumn.secondary =>
      _mode != GlassSplitViewMode.stacked || _secondaryOnTop,
  };

  /// Shows [column]: side by side, the primary column slides in at the
  /// leading side; stacked, the stack pops to the primary column or pushes
  /// the secondary.
  ///
  /// An app shows the secondary column when its primary column chooses
  /// what the secondary shows: stacked, that pushes it; side by side it
  /// already shows. A view with [GlassSplitView.secondaryPages] pushes
  /// nothing: the app adds a page, which shows the column. Its pop to the
  /// primary column takes off every page, top first, through
  /// [GlassSplitView.onDidRemoveSecondaryPage].
  void show(GlassSplitViewColumn column) {
    if (_mode == GlassSplitViewMode.stacked) {
      _setTop(secondary: column == GlassSplitViewColumn.secondary);
    } else if (column == GlassSplitViewColumn.primary) {
      showsPrimary = true;
    }
  }

  /// Hides [column]: side by side, the primary column slides out and the
  /// secondary takes the whole width, and the secondary does not hide;
  /// stacked, the stack shows the other column.
  void hide(GlassSplitViewColumn column) {
    if (_mode == GlassSplitViewMode.stacked) {
      _setTop(secondary: column == GlassSplitViewColumn.primary);
    } else if (column == GlassSplitViewColumn.primary) {
      showsPrimary = false;
    }
  }

  void _modeChanged() => notifyListeners();

  void _setTop({required bool secondary}) {
    if (_popPages case final pop?) {
      if (!secondary) pop();
      return;
    }
    if (secondary == _secondaryOnTop) return;
    _secondaryOnTop = secondary;
    notifyListeners();
  }
}

/// What a hand or code chose of a [GlassSplitView]'s primary column, as
/// [GlassSplitViewController.state] keeps it across launches.
///
/// See also:
///
///  * [GlassSplitViewController.state], which reads and sets it.
///  * `GlassTabLayoutState.lists`, which holds one for each list tab of a
///    tab scaffold.
@immutable
final class const GlassSplitViewState({
  /// See [GlassSplitViewController.primaryWidth].
  final double? primaryWidth,

  /// See [GlassSplitViewController.showsPrimary].
  final bool? showsPrimary,
}) {
  /// Creates a state of the given choices; null leaves a choice to the
  /// view.
  this;

  /// Reads a state [toJson] wrote, leaving out what it does not recognize.
  factory GlassSplitViewState.fromJson(Map<String, Object?> json) =>
      GlassSplitViewState(
        primaryWidth: switch (json['primaryWidth']) {
          final num width when width.isFinite && width >= 0 => width.toDouble(),
          _ => null,
        },
        showsPrimary: switch (json['showsPrimary']) {
          final bool shows => shows,
          _ => null,
        },
      );

  /// Whether the state leaves both choices to the view.
  bool get isEmpty => primaryWidth == null && showsPrimary == null;

  /// The state as JSON values, under the names of its fields.
  Map<String, Object?> toJson() => {
    if (primaryWidth case final width?) 'primaryWidth': width,
    if (showsPrimary case final shows?) 'showsPrimary': shows,
  };

  @override
  bool operator ==(Object other) =>
      other is GlassSplitViewState &&
      other.primaryWidth == primaryWidth &&
      other.showsPrimary == showsPrimary;

  @override
  int get hashCode => Object.hash(primaryWidth, showsPrimary);

  @override
  String toString() =>
      'GlassSplitViewState(primaryWidth: $primaryWidth, '
      'showsPrimary: $showsPrimary)';
}

/// Two columns side by side: a sidebar, the primary column, at the leading
/// side, and the content it opens, the secondary column, beside it.
///
/// UIKit: `UISplitViewController(style: .doubleColumn)`. SwiftUI:
/// `NavigationSplitView`. Flutter: none.
///
/// ```dart
/// GlassSplitView(
///   primary: GlassPageScaffold(
///     navigationBar: const GlassNavigationBar(title: Text('Mailboxes')),
///     child: mailboxes,
///   ),
///   secondary: GlassPageScaffold(
///     navigationBar: const GlassNavigationBar(title: Text('Inbox')),
///     child: inbox,
///   ),
/// )
/// ```
///
/// Each column has bars of its own: a [GlassNavigationBar] in a column
/// draws over that column alone, and a `Navigator` in a column gives the
/// pages pushed there the bars they share. The columns get media queries of
/// their own: their own size, and of the safe area the sides they touch.
///
/// Side by side where the window keeps a column for its bars
/// ([GlassEnvironment.barColumn]), the bars of the secondary column stand in it
/// and those of the primary one in rows of their own, as UIKit's do on the
/// iPhone Duo; right to left the primary column runs on under it.
///
/// The primary column starts at [primaryWidth]'s preferred width, by default
/// UIKit's 320 points between 280 and 400 ([defaultPrimaryWidth]), stays
/// within that range, and leaves the secondary at least
/// [minSecondaryWidth], by default [defaultMinSecondaryWidth]. A
/// view too narrow for both minimums shares its width between the columns
/// as their minimums do. A [GlassPageScaffold] in the primary column takes
/// the sidebar's tint as its background.
///
/// [mode] says how the view shows its columns, by default as UIKit's does
/// at the view's width past [leadingInset] ([GlassSplitViewMode.automatic]):
/// one stack where the window is compact across, the primary column hidden
/// until the sidebar button shows it where it would not keep its minimum
/// beside the secondary's, and both columns beside each other wider. A
/// change of mode moves the columns at once, as UIKit's do on a rotation;
/// the [controller] reports the mode of the last layout.
///
/// A sidebar button, a glass bar button with the sidebar glyph, shows and
/// hides the primary column: it stands at the trailing end of the
/// navigation bar of the primary column's first page while the column
/// shows, and at the leading end of the bar of every page of the secondary
/// column while it is hidden, before a page's back button, as UIKit's
/// stands at every depth (split view passport). [showsSidebarButton] false
/// leaves it out, and [sidebarButtonBuilder] builds one of the app's in its
/// place. A [controller] shows and hides the primary column from code, and
/// [GlassToggleSidebarIntent] from the keys, control-command-S on iOS and
/// macOS by default ([shortcuts]), while the focus is in the view.
///
/// While [resizable], a divider between the columns follows a finger or a
/// mouse, its cursor the column resize one; it is a Tab stop whose arrow
/// keys, like a screen reader's increment and decrement, step the primary
/// column by a twentieth of the view in whole points. A mouse over it
/// shows a grabber, and focus from the keyboard rings the grabber. Where
/// the hand lets go is written to the [controller], which keeps it, and a
/// double tap forgets it. At [primaryWidth]'s minimum the divider stops while
/// the hand goes on, and [ColumnFold.defaultDistance] further the primary
/// column hides, as the sidebar button hides it; the same drag brings it
/// back, at the width it had, and a step down from the minimum hides it
/// too. Without the sidebar button the divider stops at the minimum, as
/// nothing would show the column again. A touch cannot hide a column whose
/// minimum lies closer than that distance to the screen's leading edge.
///
/// Stacked ([GlassSplitViewMode.stacked]), the view shows its columns as one
/// stack of glass pages: the primary column at the bottom and, as
/// [topColumnWhenCollapsed] says, the secondary pushed on it, with a back
/// button to the primary. Back, the back button and an
/// edge swipe pop it, and the [controller] hears it; showing the secondary
/// column from code pushes it again. Collapsed, the columns share one bar, the
/// sidebar has no tint and there is no sidebar button. Each column keeps its
/// state across a collapse and an expansion. The first page of a `Navigator`
/// the secondary column holds has a back button to the primary column, which
/// stands beside the page's own leading items: a page written for two columns
/// has no way of its own back to the other. Side by side, a back button the
/// view's own page would get, as a tab scaffold pushed as a page gives, goes to
/// the column at the leading side, or to the secondary one where that has no
/// navigation bar. Each column then reads the size class of its own width:
/// regular from [GlassEnvironment.regularWidthFrom], so a view nested in a
/// column collapses alike on every platform.
///
/// Given [secondaryPages], the secondary column is a stack of the app's own
/// pages, as a list's details are: side by side they stack in the secondary
/// column, [secondary] showing while there are none, and the first page shown
/// replaces the one before in place, as UIKit replaces its secondary column;
/// stacked they stand on the primary column in one stack, as UIKit's collapsed
/// split merges its columns' stacks, and the first has a back button to the
/// primary column. Each page the user or the [controller] takes off reaches
/// [onDidRemoveSecondaryPage], top first, and the app removes it from its list.
/// The primary column and each page keep their state from one mode to the
/// other: a page by its key, a keyless page by its place.
///
/// Side by side on a hinge, or a fold half open, that splits the view from top
/// to bottom with room on both sides of what [leadingInset] covers, the columns
/// meet on the band's center line, as UIKit's split does on the iPhone Duo at
/// 99 degrees, in the frame the band comes or goes. Each column gets its half
/// of the band as the safe area of the side where they meet, its bars standing
/// past it, and no hand moves the border. A band at the view's edge, past the
/// inset, or across the view, as in the laptop posture, splits nothing. The
/// display features of `MediaQuery` are taken in the view's own coordinates, as
/// `DisplayFeatureSubScreen` takes them, so a view placed elsewhere gets them
/// from a `MediaQuery` of its own; each column gets those it overlaps in its
/// own coordinates, without the band it was split at.
///
/// Fidelity. Measured on the iOS 27.2 simulator, on the iPhone Duo unfolded and
/// the 11 inch iPad: the default widths, the 448 points the secondary keeps,
/// the sidebar tint and the sidebar button's ends (split view passport,
/// "Columns", "Look" and "Sidebar toggle button"; iPad window passport, "Split
/// view in a window"). Measured on the iPhone Duo at 99 degrees: the columns
/// meeting on the crease (fold passport, "Presentations and the crease"). NEAR:
/// UIKit runs the secondary column under the sidebar; here the columns tile,
/// which looks the same at rest because the sidebar is opaque. Each column's
/// navigation bars are the window's, whatever the column's width: on the iPad
/// their items stand 10 points in, on iPhone Duo the 58 point bar's 48 point
/// capsules 20 in. Not measured: the sidebar's slide, the divider and their
/// springs, which are the package's own. Measured on the iOS 27.2 simulator,
/// a split made regular on the iPhone 16 Pro rather than in an iPad window:
/// UIKit gives the primary column a compact size class and the secondary the
/// split's regular one (split view passport, "Collapsed and expanded
/// content"); here each column side by side reads its own width's, so a
/// secondary narrower than [GlassEnvironment.regularWidthFrom] reads compact.
///
/// See also:
///
///  * [GlassSplitViewController], which shows and sizes its columns.
///  * `GlassTabScaffold`, tabs that stand a list beside its pages.
///  * `GlassArrangement`, two children with no bars or divider.
///  * [GlassColumnDivider], the divider between the columns.
class const GlassSplitView({
  /// The sidebar at the leading side.
  required final Widget primary,

  /// The content beside the sidebar; with [secondaryPages], what the
  /// secondary column shows while there are none, as UIKit's split shows
  /// a placeholder before a list's first selection.
  required final Widget secondary,

  /// The pages of the secondary column, bottom first, which the app owns,
  /// or null for [secondary] alone.
  ///
  /// The view shows them as given and keeps no copy. A page without a key
  /// is matched by its place, as a [Navigator] matches its pages. Give a
  /// page that is a thing of its own a key, and put no page in the list
  /// twice.
  final List<GlassPage<Object?>>? secondaryPages,

  /// Called with each page of [secondaryPages] the user or the [controller]
  /// takes off, top first: back, the back button, an edge swipe, and a pop
  /// to the primary column. The app removes the page from its list. A
  /// change of the list by the app itself calls nothing, as with
  /// [Navigator.onDidRemovePage].
  ///
  /// Given exactly when [secondaryPages] is.
  final ValueChanged<GlassPage<Object?>>? onDidRemoveSecondaryPage,

  /// The restoration scope of the view's navigators, or null to restore
  /// none: stacked the stack's, side by side `<id>:primary` and
  /// `<id>:secondary` for the navigators of a view with [secondaryPages].
  /// The primary column's page restores under `primary`.
  final String? restorationScopeId,

  /// Which columns show and how wide the primary is, or null for the
  /// view's own.
  final GlassSplitViewController? controller,

  /// How the view shows its columns, or null for UIKit's mode at its width
  /// past [leadingInset] ([GlassSplitViewMode.automatic]).
  final GlassSplitViewMode? mode,

  /// The primary column's widths: where it starts while no hand or code
  /// gave it a width, a fixed width or a share of the view past
  /// [leadingInset], and the narrowest and widest a hand makes it.
  final GlassWidthRange primaryWidth = defaultPrimaryWidth,

  /// The width the secondary column keeps however wide the primary is
  /// asked to be.
  final double minSecondaryWidth = defaultMinSecondaryWidth,

  /// Whether a divider between the columns resizes them.
  final bool resizable = true,

  /// Whether the sidebar button shows (UIKit
  /// `displayModeButtonVisibility`).
  final bool showsSidebarButton = true,

  /// The view's look over the theme's ([GlassSplitViewStyle]), or null for
  /// the theme's, then the default.
  final GlassSplitViewStyle? style,

  /// Builds the sidebar button in place of the default one, a glass bar
  /// button with the sidebar glyph; null for the default.
  ///
  /// What it builds stands in the bar as custom content
  /// ([GlassBarCustomItem]): it handles its own input, calling
  /// [GlassSidebarButtonDetails.toggle], and speaks for itself. Keep
  /// [GlassSidebarButtonDetails.semanticLabel] as the label of a semantics
  /// node of its own, as a button's is: screen readers and the test kit's
  /// `toggleGlassSidebar` find the button by it.
  final GlassSidebarButtonBuilder? sidebarButtonBuilder,

  /// What a screen reader reads as the divider's value for the primary
  /// column's share of the view, 0 to 1, or null for a percentage.
  final String Function(double share)? semanticFormatterCallback,

  /// The column on top of the stack each time the view collapses (UIKit
  /// `topColumnForCollapsingToProposedTopColumn`, which proposes the
  /// secondary).
  final GlassSplitViewColumn topColumnWhenCollapsed =
      GlassSplitViewColumn.secondary,

  /// How much of the view's leading side something drawn over it covers,
  /// such as a tab sidebar standing beside the content; 0 by default.
  ///
  /// The primary column runs under it and is that much wider than its width
  /// rule gives, which applies to the rest of the view, and the column at the
  /// leading side, the secondary while the primary is hidden, gets it as its
  /// leading safe area, with its bars starting past it and its titles centered
  /// on the rest. UIKit's split view in a tab beside the tab sidebar reports a
  /// primary column 600 points wide: the sidebar's 280 and its own 320. A
  /// stacked view gives it to its stack as the leading safe area.
  ///
  /// Measured on the iOS 27.2 simulator (iPad window passport, "Tab sidebar in
  /// a window").
  final double leadingInset = 0,

  /// The keys the view binds while the focus is in it, or null for the
  /// platform's ([GlassToggleSidebarIntent.defaultShortcutsFor]
  /// `defaultTargetPlatform`): control-command-S to
  /// [GlassToggleSidebarIntent] on iOS and macOS, none elsewhere.
  ///
  /// An empty map binds none, as a view inside another that binds them passes.
  final Map<ShortcutActivator, Intent>? shortcuts,
  super.key,
}) extends StatefulWidget {
  /// Creates a split view of [primary] beside [secondary], or beside the
  /// stack of [secondaryPages].
  this
    : assert(
        (secondaryPages == null) == (onDidRemoveSecondaryPage == null),
        'A GlassSplitView takes secondaryPages and onDidRemoveSecondaryPage '
        'together, or neither.',
      );

  /// The primary column's widths by default: it starts 320 points wide and a
  /// hand drags it between 280 and 400.
  ///
  /// Measured on the iOS 27.2 simulator: the 320 (split view passport,
  /// "Columns"), the 400 where UIKit's divider stops a hand (iPad window
  /// passport, "Split view in a window"), and the 280 from which UIKit
  /// stands the primary column beside the secondary (iPad window passport,
  /// "Thresholds by window width").
  static const defaultPrimaryWidth = GlassWidthRange(
    min: 280,
    preferred: 320,
    max: 400,
  );

  /// The width the secondary column keeps by default: UIKit clamps the primary
  /// column to the view's width less 448 points.
  ///
  /// Measured on the iOS 27.2 simulator, the Duo 867 and the iPad 834 points
  /// wide (split view passport, "Columns"; iPad window passport, "Thresholds by
  /// window width").
  static const double defaultMinSecondaryWidth = 448;

  /// The tint of the primary column's background, in light and dark.
  ///
  /// Measured on the iOS 27.2 simulator (split view passport, "Look").
  static const _sidebarColor = GlassDynamicColor.withBrightness(
    color: Color(0xFFEAEFF2),
    darkColor: Color(0xFF181D20),
  );

  /// The cells of a grouped list over [_sidebarColor], in light and dark.
  ///
  /// Measured on the iOS 27.2 simulator.
  static const _sidebarCellColor = GlassDynamicColor.withBrightness(
    color: Color(0xFFDBE0E3),
    darkColor: Color(0xFF272C2F),
  );

  static const _defaults = GlassSplitViewStyle(
    primaryBackgroundColor: _sidebarColor,
  );

  /// The column of the nearest split view that [context] stands in, or
  /// null outside one; in a collapsed stack, the column of the page it
  /// stands on.
  static GlassSplitViewColumn? maybeColumnOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SplitColumn>()?.column;

  /// Whether the column [context] stands in shows beside the other one: side by
  /// side with the primary column shown.
  ///
  /// False in a collapsed stack, in the secondary column while the primary is
  /// hidden, and outside a split view: a page of the secondary column leaves
  /// out a way back to a list it stands beside, as UIKit's first detail page
  /// does.
  static bool besideOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SplitColumn>()?.beside ??
      false;

  @override
  State<GlassSplitView> createState() => _GlassSplitViewState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        IterableProperty<GlassPage<Object?>>(
          'secondaryPages',
          secondaryPages,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<ValueChanged<GlassPage<Object?>>>.has(
          'onDidRemoveSecondaryPage',
          onDidRemoveSecondaryPage,
        ),
      )
      ..add(
        StringProperty(
          'restorationScopeId',
          restorationScopeId,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassSplitViewController>(
          'controller',
          controller,
          defaultValue: null,
        ),
      )
      ..add(EnumProperty<GlassSplitViewMode>('mode', mode, defaultValue: null))
      ..add(
        DiagnosticsProperty<GlassWidthRange>(
          'primaryWidth',
          primaryWidth,
          defaultValue: defaultPrimaryWidth,
        ),
      )
      ..add(
        DoubleProperty(
          'minSecondaryWidth',
          minSecondaryWidth,
          defaultValue: defaultMinSecondaryWidth,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>('resizable', resizable, defaultValue: true),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'showsSidebarButton',
          showsSidebarButton,
          defaultValue: true,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassSplitViewStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<GlassSidebarButtonBuilder>.has(
          'sidebarButtonBuilder',
          sidebarButtonBuilder,
        ),
      )
      ..add(
        ObjectFlagProperty<String Function(double share)>.has(
          'semanticFormatterCallback',
          semanticFormatterCallback,
        ),
      )
      ..add(
        EnumProperty<GlassSplitViewColumn>(
          'topColumnWhenCollapsed',
          topColumnWhenCollapsed,
          defaultValue: GlassSplitViewColumn.secondary,
        ),
      )
      ..add(DoubleProperty('leadingInset', leadingInset, defaultValue: 0))
      ..add(
        DiagnosticsProperty<Map<ShortcutActivator, Intent>>(
          'shortcuts',
          shortcuts,
          defaultValue: null,
        ),
      );
  }
}

class const _SplitColumn({
  required final GlassSplitViewColumn column,
  required final bool beside,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_SplitColumn oldWidget) =>
      column != oldWidget.column || beside != oldWidget.beside;
}

/// Gives the first page of a navigator in [child], the secondary column of a
/// collapsed view, the way back of the page the column is.
class const _BackToPrimary({required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final around = GlassBarSupplement.maybeOf(context);
    return GlassBarSupplement(
      beforeBack: around?.beforeBack,
      back: GlassBarGift(GlassWayBack.of(GlassPageBarLink.maybeOf(context)!)),
      backStays: true,
      places: around?.places ?? const [],
      child: child,
    );
  }
}

class _GlassSplitViewState() extends State<GlassSplitView> {
  GlassSplitViewController? _own;
  late final SplitViewMotion _motion;
  late final _reveal = _motion.select((motion) => motion.reveal);
  late final _share = _motion.select((motion) => motion.share);
  final _drag = ValueNotifier<double?>(null);
  ColumnFold? _fold;
  // The width a column the divider folded away leaves at, the one in hand.
  double? _folded;
  double _from = 0;
  late double? _width;
  late bool _shows;
  // The primary column's width in the last layout, within its limits.
  double _laid = 0;
  // The view's width in the last layout.
  double _viewWidth = 0;
  // The primary column's width past the inset where a band the hardware
  // splits the view at holds the border, or null.
  double? _bandWidth;
  final _primaryKey = GlobalKey(debugLabel: 'GlassSplitView.primary');
  final _secondaryKey = GlobalKey(debugLabel: 'GlassSplitView.secondary');

  // The place on the stack that holds the secondary column: a page of an
  // earlier place, still on its way out as the column comes back, has given
  // it up.
  final _secondaryPlace = ValueNotifier<int>(0);
  bool _secondaryLeft = false;
  late final _row = GlassBarRow(
    schedule: (callback) => _motion.clock.schedulePublish(callback),
    onTurned: () {
      if (mounted) setState(() {});
    },
  );
  final _stack = GlobalKey<NavigatorState>(debugLabel: 'GlassSplitView');
  final _primaryStack = GlobalKey<NavigatorState>(
    debugLabel: 'GlassSplitView primary',
  );
  final _secondaryStack = GlobalKey<NavigatorState>(
    debugLabel: 'GlassSplitView secondary',
  );
  // The state of each secondary page, by its key or, for a keyless page, its
  // place, so that a page keeps its state as it moves between the stack and
  // the secondary column.
  final _pageKeys = <Object, GlobalKey>{};
  // The state key of the page of each route.
  final _placed = RoutePlaces<GlobalKey>();
  final _primaryFocus = FocusNode(debugLabel: 'GlassSplitView primary');
  final _secondaryFocus = FocusNode(debugLabel: 'GlassSplitView secondary');
  // The sidebar button in the primary column's bar, and in the secondary's.
  final _hideFocus = FocusNode(debugLabel: 'GlassSplitView hide sidebar');
  final _showFocus = FocusNode(debugLabel: 'GlassSplitView show sidebar');

  GlassSplitViewController get _controller =>
      widget.controller ?? (_own ??= GlassSplitViewController());

  @override
  void initState() {
    super.initState();
    final clock = MotionClockScope.of(context);
    final controller = _controller;
    _width = controller.primaryWidth;
    _shows = controller.isShowing(GlassSplitViewColumn.primary);
    _motion = SplitViewMotion(clock: clock, shown: _shows);
    controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(GlassSplitView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      final old = oldWidget.controller ?? _own;
      if (old?._popPages == _removePages) old?._popPages = null;
      old?.removeListener(_changed);
      if (widget.controller != null) {
        _own?.dispose();
        _own = null;
      }
      _controller.addListener(_changed);
      _follow();
    }
    if ((oldWidget.secondaryPages?.isNotEmpty ?? false) &&
        (widget.secondaryPages?.isEmpty ?? false)) {
      _returnFocus();
    }
  }

  @override
  void dispose() {
    if (_controller._popPages == _removePages) _controller._popPages = null;
    _controller.removeListener(_changed);
    _own?.dispose();
    _drag.dispose();
    _secondaryPlace.dispose();
    _awaitButton(null);
    _primaryFocus.dispose();
    _secondaryFocus.dispose();
    _hideFocus.dispose();
    _showFocus.dispose();
    super.dispose();
  }

  void _changed() => setState(_follow);

  // Moves the focus out of the primary column that hides to the secondary,
  // where the view's keys still reach it, as UIKit moves it to the
  // content. The sidebar button takes it along to the other column's bar.
  void _keepFocus() {
    final shows = _shows;
    final button = (shows ? _showFocus : _hideFocus).hasFocus;
    if (!button && (shows || !_primaryFocus.hasFocus)) return;
    // After the frame: the frame that hides the column takes the focus out
    // of it, and where the focus lies draws nothing.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _shows != shows) return;
      if (button || !_secondaryFocus.hasFocus) _secondaryFocus.requestFocus();
      if (button) _awaitButton(shows ? _hideFocus : _showFocus);
    });
  }

  // The sidebar button that takes the focus from the secondary column once its
  // bar shows it, unless something else has taken it by then.
  FocusNode? _awaited;

  void _awaitButton(FocusNode? button) {
    _awaited?.removeListener(_giveFocus);
    _awaited = button?..addListener(_giveFocus);
    _giveFocus();
  }

  void _giveFocus() {
    final button = _awaited;
    if (button == null || !button.canRequestFocus) return;
    _awaitButton(null);
    if (_secondaryFocus.hasPrimaryFocus) button.requestFocus();
  }

  // The last page beside the primary column gives the focus back to the column,
  // which may never have had it: it left it to the pages.
  void _returnFocus() {
    void give() {
      if (!mounted || !_shows) return;
      if (!FocusScope.of(context, createDependency: false).hasPrimaryFocus) {
        return;
      }
      for (final node in _primaryFocus.descendants) {
        if (node is FocusScopeNode) return node.requestFocus();
      }
    }

    // After the frame: the page that went leaves the tree with it, and the
    // focus manager takes the focus from it in a microtask of its own.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => scheduleMicrotask(give),
    );
  }

  // The primary column's width heads somewhere else, from where the last layout
  // had it: a hand or code gave it another, or the fold it left at is over.
  void _turnWidth() {
    _from = _laid;
    _motion.resize(_motion.clock.now);
  }

  void _follow() {
    final controller = _controller;
    final shows = controller.isShowing(GlassSplitViewColumn.primary);
    if (controller._mode != GlassSplitViewMode.stacked && shows != _shows) {
      _shows = shows;
      final folded = shows ? null : _fold?.forms.last.min;
      if (folded != _folded) {
        _folded = folded;
        _turnWidth();
      }
      _motion.show(_motion.clock.now, shown: shows);
      _keepFocus();
    }
    if (controller.primaryWidth != _width) {
      _width = controller.primaryWidth;
      _turnWidth();
    }
  }

  // The primary column's forms as a hand drags the divider of a view [width]
  // wide: hidden, when the sidebar button brings it back, and its width
  // within its limits.
  List<ColumnForm> _formsIn(double width) {
    final (low, high) = _limits(width);
    return [
      if (widget.showsSidebarButton) const ColumnForm(width: 0),
      ColumnForm(
        width: _settledWidth(width),
        min: low,
        max: math.max(low, high),
      ),
    ];
  }

  void _dragStarted() {
    final forms = _formsIn(_viewWidth);
    // The hand takes the column where it is, also on its way to a width.
    _drag.value = _laid;
    _motion.holdWidth(_motion.clock.now);
    setState(() {
      _fold = ColumnFold(forms, form: forms.length - 1, width: _laid);
    });
  }

  void _dragged(double travel) {
    final fold = _fold;
    if (fold == null) return;
    final folded = fold.update(travel);
    final shows = fold.form == fold.forms.length - 1;
    _drag.value = shows ? fold.width : null;
    if (!folded) return;
    _turnWidth();
    shows
        ? _controller.show(GlassSplitViewColumn.primary)
        : _controller.hide(GlassSplitViewColumn.primary);
  }

  // Writes where the hand let the divider go, unless the column folded away
  // or came back to the width it had, which stays the controller's.
  void _released() {
    if (!mounted) return;
    final dragged = _drag.value;
    final had = _fold?.forms.last.width;
    setState(() => _fold = null);
    if (dragged == null) return;
    _laid = _liveWidth(_viewWidth);
    _drag.value = null;
    if (dragged != had) _controller.primaryWidth = dragged;
  }

  // Where a step of [by] takes the primary column of a view [width] wide.
  ColumnFoldStep _stepped(double width, double by) {
    final forms = _formsIn(width);
    return ColumnFold.step(
      forms,
      form: forms.length - 1,
      width: forms.last.width,
      by: by,
    );
  }

  void _step(ValueCommand command) {
    final forms = _formsIn(_viewWidth);
    final column = forms.last;
    final by = GlassColumnDivider.stepOf(
      command,
      width: _viewWidth,
      from: column.width,
      min: column.min,
      max: column.max,
    );
    if (by == 0) return;
    final ColumnFoldStep(:form, :width) = _stepped(_viewWidth, by);
    if (form < forms.length - 1) {
      _controller.hide(GlassSplitViewColumn.primary);
    } else {
      _controller.primaryWidth = width;
    }
  }

  // The narrowest and widest the primary column gets in a view [width]
  // wide; the widest falls below the narrowest when the view is too narrow
  // for both minimums.
  (double, double) _limits(double width) => (
    widget.primaryWidth.min,
    math.min(widget.primaryWidth.max, width - widget.minSecondaryWidth),
  );

  double _preferred(double width) => widget.primaryWidth.preferredIn(width);

  // The primary column's width in a view [width] wide: [asked] within the
  // limits, or shared as the minimums share a view too narrow for both.
  double _fit(double width, double asked) {
    final (low, high) = _limits(width);
    if (high >= low) return asked.clamp(low, high);
    final minimums = low + widget.minSecondaryWidth;
    return minimums <= 0 ? width / 2 : width * low / minimums;
  }

  double _settledWidth(double width) =>
      _bandWidth ?? _fit(width, _width ?? _preferred(width));

  double _liveWidth(double width) {
    if (_bandWidth case final band?) return band;
    final to = _drag.value ?? _folded ?? _width ?? _preferred(width);
    return _fit(width, lerpDouble(_from, to, _motion.share)!);
  }

  double _laidOut(double width) {
    _viewWidth = width;
    return _laid = _liveWidth(width);
  }

  // How much of the view's leading side the window's column of bars takes from
  // a primary column that stands under it, beside the secondary: 0 for none
  // there. The primary column is that much wider.
  //
  // Measured on the iOS 27.2 simulator (fold passport, "RTL").
  double _columnInset = 0;

  // The part of a view [width] wide the leading inset covers.
  double _leadingInset(double width) => widget.leadingInset.clamp(0, width);

  // The part of it that is no primary column's: the leading inset or the
  // window's column of bars.
  double _inset(double width) =>
      math.max(widget.leadingInset, _columnInset).clamp(0, width);

  // The band in [media] that splits a view [width] wide with room on both
  // sides of the part past [inset].
  static Rect? _bandIn(
    MediaQueryData media,
    double width,
    double inset, {
    required bool ltr,
  }) {
    final band = media.verticalBand;
    if (band == null || band.right >= width) return null;
    return (ltr ? band.left > inset : band.right < width - inset) ? band : null;
  }

  void _toggle() => _shows
      ? _controller.hide(GlassSplitViewColumn.primary)
      : _controller.show(GlassSplitViewColumn.primary);

  late final _toggleAction = CallbackAction<GlassToggleSidebarIntent>(
    onInvoke: (_) {
      _toggle();
      return null;
    },
  );

  // The sidebar button, keyed alike whoever builds it, so it travels
  // between the bars of the two columns.
  GlassBarItem _sidebarButton(
    GlassLocalizations strings,
    GlassSplitViewStyle look,
  ) {
    const key = ValueKey<Object>(GlassSplitView);
    final label = _shows ? strings.hideSidebarLabel : strings.showSidebarLabel;
    if (widget.sidebarButtonBuilder case final builder?) {
      final details = GlassSidebarButtonDetails(
        shown: _shows,
        toggle: _toggle,
        semanticLabel: label,
      );
      return GlassBarCustomItem(
        key: key,
        child: Builder(builder: (context) => builder(context, details)),
      );
    }
    return GlassBarButton(
      key: key,
      icon: const GlassSidebarGlyph(),
      semanticLabel: label,
      tint: look.sidebarButtonStyle?.foregroundColor?.resolve(const {}),
      focusNode: _shows ? _hideFocus : _showFocus,
      onPressed: _toggle,
    );
  }

  // The mode of a layout [width] wide past the leading inset in
  // [environment], told to the controller; its listeners hear a change
  // after the frame, and the first layout's only where it changes which
  // columns show.
  GlassSplitViewMode _modeIn(GlassEnvironment environment, double width) {
    final (mode, _) = glassSplitShown(
      widget.mode ??
          GlassSplitViewMode.automatic(
            environment,
            width,
            primaryWidth: widget.primaryWidth,
            minSecondaryWidth: widget.minSecondaryWidth,
          ),
      showsPrimary: null,
      showsSidebarButton: widget.showsSidebarButton,
    );
    final controller = _controller;
    final was = controller._mode;
    final pages = widget.secondaryPages;
    final top = pages == null
        ? widget.topColumnWhenCollapsed == GlassSplitViewColumn.secondary
        : pages.isNotEmpty;
    final follows =
        pages != null &&
        mode == GlassSplitViewMode.stacked &&
        top != controller._secondaryOnTop;
    if (mode == was && !follows) return mode;
    (bool, bool) showing() => (
      controller.isShowing(GlassSplitViewColumn.primary),
      controller.isShowing(GlassSplitViewColumn.secondary),
    );
    final before = showing();
    controller._mode = mode;
    if (mode == GlassSplitViewMode.stacked) controller._secondaryOnTop = top;
    if (was != null || showing() != before) {
      // A layout cannot notify the controller's listeners.
      tellApp(() {
        if (identical(controller, _controller)) controller._modeChanged();
      });
    }
    return mode;
  }

  Widget _collapsedStack() {
    final controller = _controller;
    final secondaryOnTop = controller._secondaryOnTop;
    if (secondaryOnTop && _secondaryLeft) _secondaryPlace.value++;
    _secondaryLeft = !secondaryOnTop;
    final place = _secondaryPlace.value;
    return GlassNestedNavigator(
      navigator: _stack,
      active: secondaryOnTop,
      restorationScopeId: widget.restorationScopeId,
      pages: [
        GlassPage<void>(
          key: const ValueKey(GlassSplitViewColumn.primary),
          child: _SplitColumn(
            column: GlassSplitViewColumn.primary,
            beside: false,
            child: GlassMovableSubtree(
              key: _primaryKey,
              child: widget.primary,
            ),
          ),
        ),
        if (secondaryOnTop)
          GlassPage<void>(
            key: const GlassTurningPageKey(GlassSplitViewColumn.secondary),
            child: _BackToPrimary(
              child: _SplitColumn(
                column: GlassSplitViewColumn.secondary,
                beside: false,
                child: ListenableBuilder(
                  listenable: _secondaryPlace,
                  builder: (context, secondary) =>
                      _secondaryPlace.value == place
                      ? secondary!
                      : const SizedBox.expand(),
                  child: GlassMovableSubtree(
                    key: _secondaryKey,
                    child: widget.secondary,
                  ),
                ),
              ),
            ),
          ),
      ],
      onDidRemovePage: (page) {
        if (page.key ==
            const GlassTurningPageKey(GlassSplitViewColumn.secondary)) {
          controller.hide(GlassSplitViewColumn.secondary);
        }
      },
    );
  }

  // The primary column as the page at the bottom of a stack of a view in
  // page form.
  // Beside pages it leaves them the focus as it is built: they are what
  // the keys go back from, however the view came to have them.
  GlassPage<void> _primaryPage({
    required bool beside,
    bool leavesFocus = false,
  }) => GlassPage<void>(
    key: const ValueKey<Object>(#glassSplitPrimary),
    restorationId: 'primary',
    requestFocus: leavesFocus ? false : null,
    child: _SplitColumn(
      column: GlassSplitViewColumn.primary,
      beside: beside,
      child: GlassMovableSubtree(key: _primaryKey, child: widget.primary),
    ),
  );

  // The stack of a view in page form: the primary column, then the pages.
  Widget _pagedStack(List<GlassPage<Object?>> pages) => GlassNestedNavigator(
    navigator: _stack,
    restorationScopeId: widget.restorationScopeId,
    pages: [_primaryPage(beside: false), ...pages],
    onDidRemovePage: _removed,
  );

  void _removed(Page<Object?> page) {
    if (widget.secondaryPages case final pages?
        when page is GlassPage<Object?> && pages.contains(page)) {
      // The route on its way out keeps the key: a page given in its place
      // before the next build gets one of its own.
      _pageKeys.remove(page.key ?? pages.indexOf(page) + 1);
      tellApp(() => widget.onDidRemoveSecondaryPage!(page));
    }
  }

  void _removePages() {
    final pages = widget.secondaryPages;
    if (pages == null) return;
    for (final page in pages.reversed.toList()) {
      tellApp(() => widget.onDidRemoveSecondaryPage!(page));
    }
  }

  // Gives the child of a secondary page its state key and column, a route on
  // its way out the key it had; other pages pass as they are.
  Widget _wrapPage(
    BuildContext context,
    GlassPage<Object?> page,
    Widget child, {
    required bool beside,
  }) {
    final key = _placed.of(
      context,
      widget.secondaryPages ?? const [],
      page,
      (at) => _pageKeys[page.key ?? at + 1] ??= GlobalKey(
        debugLabel: 'GlassSplitView page ${at + 1}',
      ),
    );
    if (key == null) return child;
    return _SplitColumn(
      column: GlassSplitViewColumn.secondary,
      beside: beside,
      child: GlassMovableSubtree(key: key, child: child),
    );
  }

  // [child] whose secondary pages get their state keys, inside what an
  // owner of the view's own pages gives them.
  Widget _wrapPages(
    GlassPageWrap? outer,
    Widget child, {
    required bool beside,
  }) => GlassPageWrap(
    wrap: (context, page, child) {
      final placed = _wrapPage(context, page, child, beside: beside);
      return outer?.wrap(context, page, placed) ?? placed;
    },
    child: child,
  );

  // The window's column of bars over both columns, which the secondary gives
  // its items.
  final _column = GlassBarColumnOwner();

  Widget _barColumn(GlassBarColumn column) => Positioned(
    top: 0,
    bottom: 0,
    left: column.side == GlassBarColumnSide.left ? 0 : null,
    right: column.side == GlassBarColumnSide.right ? 0 : null,
    width: column.reservedWidth,
    child: ReadingPart(order: 1, child: GlassColumnBands(owner: _column)),
  );

  @override
  Widget build(BuildContext context) {
    final strings = GlassLocalizations.of(context);
    final direction = Directionality.of(context);
    final media = MediaQuery.of(context);
    final around = GlassBarSupplement.maybeOf(context);
    // The columns have bars of their own, which know nothing of the page
    // under the view's.
    ModalRoute.canPopOf(context);
    final page = GlassPageBarLink.maybeOf(context);
    final pops = page != null && page.hasPageBelow;
    final back = pops ? GlassBarGift(GlassWayBack.of(page)) : around?.back;
    final backStays = !pops && (around?.backStays ?? false);
    final look = GlassTheme.resolveStyle(
      context,
      widget.style,
      GlassSplitView._defaults,
    );
    final background = GlassDynamicColor.resolve(
      look.primaryBackgroundColor!,
      context,
    );
    final shortcuts =
        widget.shortcuts ??
        GlassToggleSidebarIntent.defaultShortcutsFor(defaultTargetPlatform);
    final environment = GlassEnvironment.of(context);
    final pages = widget.secondaryPages;
    final outer = pages == null
        ? null
        : context.dependOnInheritedWidgetOfExactType<GlassPageWrap>();
    if (pages != null) {
      assert(
        pages.toSet().length == pages.length,
        'The secondaryPages of a GlassSplitView hold one page twice: give '
        'each place in the stack a page of its own.',
      );
      final keys = {for (final (at, page) in pages.indexed) page.key ?? at + 1};
      _pageKeys.removeWhere((key, _) => !keys.contains(key));
    }
    _controller._popPages = pages == null ? null : _removePages;
    return MotionScope(
      motion: _motion,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final width = size.width;
          final covered = _leadingInset(width);
          if (_modeIn(environment, width - covered) ==
              GlassSplitViewMode.stacked) {
            final stack = GlassBarSupplement(
              trailing: pops ? null : around?.trailing,
              beforeBack: around?.beforeBack,
              back: back,
              backStays: backStays,
              places: around?.places ?? const [],
              child: pages == null
                  ? _collapsedStack()
                  : _wrapPages(outer, _pagedStack(pages), beside: false),
            );
            return InputCommands(
              shortcuts: shortcuts,
              child: covered > 0
                  ? GlassPane(
                      covered: EdgeInsetsDirectional.only(start: covered),
                      child: stack,
                    )
                  : stack,
            );
          }
          // A change of mode moves the primary column at once, as UIKit's
          // does on a rotation, in the frame of the layout that changed it.
          final shows = _controller.isShowing(GlassSplitViewColumn.primary);
          if (shows != _shows) {
            _shows = shows;
            _folded = null;
            _motion.jump(_motion.clock.now, shown: shows);
            _keepFocus();
          }
          final button = widget.showsSidebarButton
              ? _sidebarButton(strings, look)
              : null;
          final leads = GlassBarPlace(
            _row,
            at: 0,
            alone: false,
            turn: _row.turn,
          );
          final trails = GlassBarPlace(
            _row,
            at: 1,
            alone: !_shows,
            turn: _row.turn,
          );
          final ltr = direction == TextDirection.ltr;
          final columnBox = GlassBarColumnScope.boxOf(context);
          _columnInset = switch (columnBox?.column) {
            GlassBarColumn(:final side, :final reservedWidth)
                when side ==
                    (ltr
                        ? GlassBarColumnSide.left
                        : GlassBarColumnSide.right) =>
              reservedWidth,
            _ => 0,
          };
          final inset = _inset(width);
          final rest = width - inset;
          final band = _bandIn(media, width, inset, ltr: ltr);
          _bandWidth = band == null
              ? null
              : (ltr ? band.left : width - band.right) + band.width / 2 - inset;
          final columnWidth = _settledWidth(rest);
          final primaryWidth = inset + columnWidth;
          String? scope(String column) => switch (widget.restorationScopeId) {
            final id? => '$id:$column',
            null => null,
          };
          final primaryLeft = ltr ? 0.0 : width - primaryWidth;
          final secondaryLeft = _shows && ltr ? primaryWidth : 0.0;
          final secondaryWidth = _shows ? width - primaryWidth : width;
          final secondaryBand = _shows ? band : null;
          double inner(Rect? band, double left, double width) => band == null
              ? 0
              : math.max(
                  0,
                  math.min(band.right, left + width) -
                      math.max(band.left, left),
                );
          final primaryInner = inner(band, primaryLeft, primaryWidth);
          // Beside the primary column, whether it shows yet or not.
          final secondaryInner = inner(
            band,
            ltr ? primaryWidth : 0,
            width - primaryWidth,
          );
          final primary = Focus(
            focusNode: _primaryFocus,
            canRequestFocus: false,
            skipTraversal: true,
            includeSemantics: false,
            descendantsAreFocusable: _shows,
            child: ExcludeSemantics(
              excluding: !_shows,
              child: GlassHiddenSubtree(
                hidden: !_shows,
                child: GlassBandPane(
                  frame: Rect.fromLTWH(
                    primaryLeft,
                    0,
                    primaryWidth,
                    size.height,
                  ),
                  within: size,
                  band: band,
                  covered: EdgeInsetsDirectional.only(
                    start: inset,
                    end: primaryInner,
                  ),
                  underColumn: _columnInset > 0,
                  child: _sizeClassOf(
                    columnWidth,
                    GlassPageBackground(
                      color: background,
                      cellColor:
                          look.primaryBackgroundColor ==
                              GlassSplitView._sidebarColor
                          ? GlassDynamicColor.resolve(
                              GlassSplitView._sidebarCellColor,
                              context,
                            )
                          : null,
                      child: GlassBarSupplement(
                        trailing: _shows && button != null
                            ? GlassBarGift(button)
                            : null,
                        beforeBack: around?.beforeBack?.at(leads),
                        back: _shows ? back?.at(leads) : null,
                        backStays: backStays,
                        places: [...?around?.places, leads],
                        child: GlassOwnBars(
                          child: _SplitColumn(
                            column: GlassSplitViewColumn.primary,
                            beside: _shows,
                            child: RepaintBoundary(
                              child: pages == null
                                  ? GlassMovableSubtree(
                                      key: _primaryKey,
                                      child: widget.primary,
                                    )
                                  : GlassNestedNavigator(
                                      navigator: _primaryStack,
                                      active: pages.isEmpty,
                                      restorationScopeId: scope('primary'),
                                      pages: [
                                        _primaryPage(
                                          beside: _shows,
                                          leavesFocus: pages.isNotEmpty,
                                        ),
                                      ],
                                      onDidRemovePage: _removed,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          Widget secondaryBars(Widget child) => columnBox == null
              ? GlassOwnBars(child: child)
              : GlassSharedBars(owner: _column, box: columnBox, child: child);
          final secondary = Focus(
            focusNode: _secondaryFocus,
            skipTraversal: true,
            includeSemantics: false,
            // As the primary column comes over what covers the leading side of
            // the view, this one has less and less of it: a safe area reaches
            // what reads it by a build, as the window's own does.
            child: ListenableBuilder(
              listenable:
                  covered > 0 ||
                      band != null ||
                      GlassBandPane.leadsAnything(context)
                  ? _reveal
                  : const AlwaysStoppedAnimation<double>(0),
              builder: (context, child) {
                final reveal = _motion.reveal.clamp(0.0, 1.0);
                return GlassBandPane(
                  frame: Rect.fromLTWH(
                    secondaryLeft,
                    0,
                    secondaryWidth,
                    size.height,
                  ),
                  within: size,
                  band: secondaryBand,
                  leading: 1 - reveal,
                  covered: EdgeInsetsDirectional.only(
                    start: lerpDouble(covered, secondaryInner, reveal)!,
                  ),
                  child: child!,
                );
              },
              child: _sizeClassOf(
                width - covered - (_shows ? columnWidth : 0),
                GlassBarSupplement(
                  trailing: pops ? null : around?.trailing?.at(trails),
                  beforeBack: _shows || button == null
                      ? around?.beforeBack?.at(trails)
                      : GlassBarGift(button),
                  back: back?.at(trails),
                  backStays: backStays,
                  places: [...?around?.places, trails],
                  child: secondaryBars(
                    _SplitColumn(
                      column: GlassSplitViewColumn.secondary,
                      beside: _shows,
                      child: GlassColumnsBeside(
                        columns: [
                          _primaryFocus,
                          ...GlassColumnsBeside.of(context),
                        ],
                        child: RepaintBoundary(
                          child: GlassMovableSubtree(
                            key: _secondaryKey,
                            child: pages == null || pages.isEmpty
                                ? widget.secondary
                                : GlassNestedNavigator(
                                    navigator: _secondaryStack,
                                    restorationScopeId: scope('secondary'),
                                    pages: pages,
                                    transitionDelegate:
                                        const _SecondaryTransitions(),
                                    onDidRemovePage: _removed,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          final (low, high) = _limits(rest);
          String value(double width) {
            final share = rest > 0 ? width / rest : 0.0;
            return widget.semanticFormatterCallback?.call(share) ??
                strings.percentValue(share);
          }

          final step = GlassColumnDivider.keyStepOf(rest);
          final divider =
              widget.resizable && band == null && (_shows || _fold != null)
              // Its own picture: what repaints in a column leaves it as it is.
              ? RepaintBoundary(
                  child: GlassColumnDivider(
                    range: AdjustRange.of(
                      columnWidth,
                      min: widget.showsSidebarButton ? 0 : low,
                      max: high,
                    ),
                    value: value(columnWidth),
                    increasedValue: value(_stepped(rest, step).width),
                    decreasedValue: value(_stepped(rest, -step).width),
                    onDragStart: _dragStarted,
                    onDragUpdate: _dragged,
                    onDragEnd: _released,
                    onStep: _step,
                    onReset: _controller.resetPrimaryWidth,
                    style: look.dividerStyle,
                  ),
                )
              : null;
          Widget columns = ClipRect(
            child: _SplitLayout(
              state: this,
              direction: direction,
              clipsSecondary: background.a == 1,
              children: [
                ReadingPart(child: secondary),
                ReadingPart(child: primary),
                ?divider,
              ],
            ),
          );
          if (columnBox != null) {
            columns = TabbedParts(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ReadingPart(order: 0, child: columns),
                  _barColumn(columnBox.column),
                ],
              ),
            );
          }
          return InputCommands(
            shortcuts: shortcuts,
            actions: {
              if (button != null) GlassToggleSidebarIntent: _toggleAction,
            },
            child: pages == null
                ? columns
                : _wrapPages(outer, columns, beside: _shows),
          );
        },
      ),
    );
  }
}

// The secondary column of a view in page form swaps the page standing first
// in it in place, as UIKit's split view replaces its secondary column; a page
// pushed on that page slides in and goes back as in any stack.
class const _SecondaryTransitions() extends GlassStackTransitions {
  @override
  Iterable<RouteTransitionRecord> resolve({
    required List<RouteTransitionRecord> newPageRouteHistory,
    required Map<RouteTransitionRecord?, RouteTransitionRecord>
    locationToExitingPageRoute,
    required Map<RouteTransitionRecord?, List<RouteTransitionRecord>>
    pageRouteToPagelessRoutes,
  }) {
    final swaps =
        newPageRouteHistory.isEmpty ||
        newPageRouteHistory.first.isWaitingForEnteringDecision;
    if (!swaps) {
      return super.resolve(
        newPageRouteHistory: newPageRouteHistory,
        locationToExitingPageRoute: locationToExitingPageRoute,
        pageRouteToPagelessRoutes: pageRouteToPagelessRoutes,
      );
    }
    final results = <RouteTransitionRecord>[];
    void leave(RouteTransitionRecord? location) {
      final exiting = locationToExitingPageRoute[location];
      if (exiting == null) return;
      if (exiting.isWaitingForExitingDecision) {
        exiting.markForComplete(exiting.route.currentResult);
        for (final pageless
            in pageRouteToPagelessRoutes[exiting] ??
                const <RouteTransitionRecord>[]) {
          if (pageless.isWaitingForExitingDecision) {
            pageless.markForComplete(pageless.route.currentResult);
          }
        }
      }
      results.add(exiting);
      leave(exiting);
    }

    leave(null);
    for (final page in newPageRouteHistory) {
      if (page.isWaitingForEnteringDecision) page.markForAdd();
      results.add(page);
      leave(page);
    }
    return results;
  }
}
