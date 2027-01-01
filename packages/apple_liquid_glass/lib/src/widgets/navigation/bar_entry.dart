import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart' show ContentTransition;
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_entries.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/widgets.dart'
    show ContentTransition, KeyShortcut;

export 'package:apple_liquid_glass/raw.dart' show GlassSearchController;

part 'package:apple_liquid_glass/src/widgets/navigation/bar_entry.style.g.dart';

/// The text of a bar's labels at [context]: the theme's body style, 17 pt,
/// in weight 500 and height 1.2.
///
/// Measured (bars passport, "Metrics").
TextStyle barLabelStyleOf(BuildContext context) =>
    GlassTheme.textStyleOf(context, GlassTextRole.body).merge(_barLabel);

const _barLabel = TextStyle(fontWeight: FontWeight.w500, height: 1.2);

/// The look of a bar's items; a null field leaves it to the default.
///
/// A bar's style holds it (`GlassNavigationBarStyle.itemStyle`,
/// `GlassToolbarStyle.itemStyle`), on the bar or in the theme. The pages of
/// a navigator share its bars: the items take the look of the page the bar
/// changes to as the change starts.
///
/// See also:
///
///  * [GlassBarItem], whose look it sets.
///  * `GlassNavigationBarStyle` and `GlassToolbarStyle`, which hold it.
@immutable
final class const GlassBarItemStyle({
  /// The glyphs and labels of items, resolved against [WidgetState.disabled]
  /// for an item without an action.
  ///
  /// By default the label's color and, disabled, a faint black in light and
  /// white in dark: 0x55000000 (dark 0x3CFFFFFF) on an icon, and the far dimmer
  /// 0x19000000 (dark 0x12FFFFFF) on a label.
  ///
  /// Measured on an iPhone 16 Pro (bars passport, "Disabled items").
  final WidgetStateProperty<Color?>? foregroundColor,

  /// The capsule of a prominent item; the theme's primary color, then 0x0088FF,
  /// by default.
  ///
  /// Without an action the capsule turns [GlassColors.systemGray4] whatever
  /// this is, as in UIKit.
  ///
  /// Measured on the iOS 27.2 simulator: 0x0088FF is iOS's systemBlue (colors
  /// passport, "The UIColor palette").
  final Color? prominentColor,

  /// The glyph and label of a prominent item; by default the color that
  /// reads on [prominentColor], as a prominent glass button's label
  /// ([GlassThemeData.primaryContrastingColor], not measured on a bar), and
  /// white on the gray capsule of an item without an action.
  final Color? prominentForegroundColor,

  /// The labels, over 17 points, medium (semibold when prominent).
  ///
  /// Its color does nothing: [foregroundColor] colors the label, and
  /// [prominentForegroundColor] a prominent one.
  ///
  /// Measured (bars passport, "Metrics").
  final TextStyle? textStyle,

  /// Builds each button's content in place of the glyph or label the bar draws,
  /// the back button's too ([GlassBarItemDetails.isBackButton]), which stays
  /// the same button to the bar from page to page. The bar keeps the capsule,
  /// the input, the menu and what screen readers hear; a [GlassBarCustomItem]
  /// does not go through it.
  ///
  /// ```dart
  /// GlassNavigationBar(
  ///   title: const Text('Trip'),
  ///   style: GlassNavigationBar.styleFrom(
  ///     itemBuilder: (context, details) => details.isBackButton
  ///         ? Icon(CupertinoIcons.arrow_left, color: details.foregroundColor)
  ///         : details.child,
  ///   ),
  /// )
  /// ```
  ///
  /// The other fields still color and size the content the builder is given.
  final GlassBarItemBuilder? builder,

  /// How an item comes and goes as the bar's items change, in place of iOS's
  /// growth out of the middle of its capsule through a blur.
  ///
  /// The item wears its pose ([ContentTransition.poseAt]) where it stands, on
  /// the bar's own springs, across the bar as it reads; the capsules, their
  /// glass and the items that stay move as they do without it. Under Reduce
  /// Motion the item wears its opacity alone, and a bar that cross-fades with
  /// its page fades its items with their capsules.
  final ContentTransition? transition,
}) with Diagnosticable, _$GlassBarItemStyle {
  /// Creates a style.
  this;

  /// The style between [a] and [b] at [t].
  static GlassBarItemStyle? lerp(
    GlassBarItemStyle? a,
    GlassBarItemStyle? b,
    double t,
  ) => _$lerpGlassBarItemStyle(a, b, t);
}

/// Which items keep their place when a bar has no room for them all; the
/// others go into the bar's overflow menu.
///
/// A `GlassNavigationBar` goes by it on its trailing side, a `GlassToolbar`
/// within each of the runs its flexible spaces leave: the runs between two of
/// them give up their items first, then the trailing run, then the leading.
///
/// UIKit: `UIBarButtonItem.VisibilityPriority`.
enum GlassBarItemPriority(
  /// UIKit's number for it, higher first.
  final int value,
) {
  /// Goes into the menu before the others.
  low(-250),

  /// The default.
  normal(0),

  /// Keeps its place before the others.
  high(250),
}

/// One entry of a `GlassNavigationBar` side or of a `GlassToolbar`: an item
/// or a spacer.
///
/// UIKit: `UIBarButtonItem`. SwiftUI: `ToolbarItem`. Flutter: an action of
/// `AppBar`.
///
/// Entries describe what the bar shows; they are not widgets, and the bar
/// builds them. Adjacent icons share one glass capsule, as UIKit groups
/// adjacent image items; a button that shows its label and a prominent one
/// each stand in a capsule of their own, and a [GlassBarSpacer] starts a new
/// one.
///
/// Measured on the iOS 27.2 simulator (bars passport, "Overflow, styles, title
/// menu, back modes"; navigation API passport, "Several items and groups").
/// Not measured: a custom item, which shares a capsule as an icon does.
///
/// See also:
///
///  * `GlassNavigationBar` and `GlassToolbar`, the bars that show entries.
///  * [GlassBarItem] and [GlassBarSpacer], the two kinds.
@immutable
sealed class const GlassBarEntry();

/// An item of a bar: a button ([GlassBarButton]), plain or prominent, or
/// custom content ([GlassBarCustomItem]).
///
/// UIKit: `UIBarButtonItem`. SwiftUI: `Button` in a `ToolbarItem`. Flutter:
/// an `IconButton` in `AppBar.actions`.
///
/// Its identity keeps it across changes of the bar, so it travels to its new
/// place instead of leaving and arriving: [key] when given; else, as iOS
/// matches an item by its image and then its title, the icon of a button's icon
/// that is an [Icon], else the text of its label that is a [Text], else its
/// place; items that repeat an identity are told apart by their order. A key,
/// an icon or a label's text crosses a push too: an item the next page also has
/// stays, or travels to its new place. What that page shows in it stands there
/// whole from the first frame, against the leading edge of the capsule, which
/// stretches to it on its spring and cuts it meanwhile; a finger that swipes
/// the page back keeps the look of that page until it lets it go. Where the
/// pages cross-fade, so does the item. Items known only by their place, and
/// custom items without a key, belong to their page.
///
/// Measured on the iOS 27.3 simulator: what becomes of the look of an item two
/// pages share. NEAR: in its first two or three frames iOS leaves a wider look
/// uncut, past the end of the capsule; here the capsule cuts it from the first.
///
/// See also:
///
///  * [GlassBarButton] and [GlassBarCustomItem], its kinds.
///  * [GlassBarItemStyle], the look of the items.
@immutable
sealed class const GlassBarItem._({
  /// The identity of the item across changes of the bar and across pages.
  final LocalKey? key,

  /// Whether the item stands in a glass capsule, shared with the items beside
  /// it; false stands it alone with no glass of its own, splitting the items
  /// around it into capsules of their own, as UIKit's `hidesSharedBackground`
  /// and SwiftUI's `sharedBackgroundVisibility` do.
  ///
  /// A button that shows its label has a capsule of its own, and a prominent
  /// button always has.
  final bool sharesBackground = true,

  /// Whether the item gives up the padding of its own at both of its sides, 4
  /// points in a navigation bar and 5 in a toolbar, as UIKit's
  /// `isPaddingRemoved` and SwiftUI's `contentMarginsRemoved` have it: its
  /// content reaches the ends of its capsule, or comes as much nearer to the
  /// item beside it.
  ///
  /// It is for content with a shape of its own, such as a control that is a
  /// capsule too. The capsule stays at least as wide as it is tall, so a lone
  /// icon stands as it did, and the glass does not cut what reaches its round
  /// ends. A label keeps the space the bar leaves around its text.
  ///
  /// Measured on the iOS 27.3 iPhone 16 Pro simulator. NEAR: a label in a
  /// navigation bar is not captured, and an icon among others, which keeps its
  /// place here, comes 1.2 points nearer to them on iOS.
  final bool removesPadding = false,

  /// Whether the item keeps its place before others when a navigation bar's
  /// trailing side, or a run of a toolbar's items, has no room for them all;
  /// one that does not goes into the bar's overflow menu, as its
  /// [menuRepresentation], else a row of its title (its semantic label, else
  /// its label's text, else its icon's) and its icon.
  ///
  /// A custom item without a [menuRepresentation] shows in no row, and where
  /// nothing else has one a tap on the overflow button opens nothing. A
  /// navigation bar's leading items go together, and this orders their rows.
  final GlassBarItemPriority visibilityPriority = GlassBarItemPriority.normal,

  /// The entry the item is in the bar's overflow menu, in place of the row
  /// made from its title and icon (UIKit `menuRepresentation`).
  final GlassMenuEntry? menuRepresentation,
}) extends GlassBarEntry {
  /// Creates a button showing [icon] or [label].
  const factory GlassBarItem({
    LocalKey? key,
    Widget? icon,
    Widget? label,
    VoidCallback? onPressed,
    String? semanticLabel,
    String? tooltip,
    KeyShortcut? shortcut,
    List<GlassMenuEntry>? menuChildren,
    GlassMenuOrder menuOrder,
    bool isSelected,
    Widget? badge,
    Color? tint,
    MotionSource? zoomSource,
    WidgetStatesController? statesController,
    FocusNode? focusNode,
    bool sharesBackground,
    bool removesPadding,
    GlassBarItemPriority visibilityPriority,
    GlassMenuEntry? menuRepresentation,
  }) = GlassBarButton;

  /// Creates a button in a capsule of its own, tinted with the theme's
  /// primary color, its label semibold (UIKit `.prominent`).
  const factory GlassBarItem.prominent({
    LocalKey? key,
    Widget? icon,
    Widget? label,
    VoidCallback? onPressed,
    String? semanticLabel,
    String? tooltip,
    KeyShortcut? shortcut,
    List<GlassMenuEntry>? menuChildren,
    GlassMenuOrder menuOrder,
    bool isSelected,
    Widget? badge,
    Color? tint,
    MotionSource? zoomSource,
    WidgetStatesController? statesController,
    FocusNode? focusNode,
    GlassBarItemPriority visibilityPriority,
    GlassMenuEntry? menuRepresentation,
  }) = GlassBarButton.prominent;

  /// Creates a toolbar's search field, iOS 27's bottom search bar, whose
  /// query and open state are [controller]'s; see [GlassBarSearchItem].
  const factory GlassBarItem.search({
    required GlassSearchController controller,
    Widget? field,
    LocalKey? key,
  }) = GlassBarSearchItem;

  /// Creates an item of custom content in the capsule, such as a segmented
  /// control (UIKit `customView`); [child] handles its own input.
  const factory GlassBarItem.custom({
    required Widget child,
    LocalKey? key,
    bool sharesBackground,
    bool removesPadding,
    GlassBarItemPriority visibilityPriority,
    GlassMenuEntry? menuRepresentation,
  }) = GlassBarCustomItem;

  /// An item style from plain values: [foregroundColor] for items with an
  /// action and [disabledForegroundColor] for items without one.
  static GlassBarItemStyle styleFrom({
    Color? foregroundColor,
    Color? disabledForegroundColor,
    Color? prominentColor,
    Color? prominentForegroundColor,
    TextStyle? textStyle,
    GlassBarItemBuilder? builder,
    ContentTransition? transition,
  }) => GlassBarItemStyle(
    foregroundColor: GlassStyle.enabledOrDisabled(
      foregroundColor,
      disabledForegroundColor,
    ),
    prominentColor: prominentColor,
    prominentForegroundColor: prominentForegroundColor,
    textStyle: textStyle,
    builder: builder,
    transition: transition,
  );
}

/// Builds the content of a bar button from [details]: what the bar draws
/// in the button's place in its capsule.
typedef GlassBarItemBuilder = Widget Function(
  BuildContext context,
  GlassBarItemDetails details,
);

/// What a bar's item builder builds a button's content from.
///
/// The bar keeps the capsule, the input, the menu, the hint and what screen
/// readers hear; the builder draws what stands in the capsule. A `GlassTooltip`
/// in there would hang from the content, over the capsule's edge: the hint is
/// the item's [GlassBarButton.tooltip], and for the back button
/// `GlassNavigationBar.backButtonTooltip`.
///
/// See also:
///
///  * [GlassBarItemStyle.builder], which gets it.
@immutable
final class const GlassBarItemDetails({
  /// The button; for the back button ([isBackButton]) one the bar makes of it:
  /// a `GlassBackChevron` and, where the bar has room for one, the title it
  /// shows.
  required final GlassBarButton item,

  /// The button's states: pressed, hovered and focused as the bar hears
  /// them, disabled without an action or a menu, and selected.
  required final Set<WidgetState> states,

  /// The color the bar draws the button's glyph and label in.
  required final Color foregroundColor,

  /// The content the bar draws by default: the glyph or label, with the
  /// selection and the badge.
  required final Widget child,

  /// Whether this is a navigation bar's back button.
  final bool isBackButton = false,
}) {
  /// Creates the details of [item].
  this;
}

/// A button of a bar: an icon or a label, an action and maybe a menu. An icon
/// shares a glass capsule with the icons beside it, a label stands in one of
/// its own, a prominent button ([GlassBarButton.prominent]) in a tinted one.
///
/// See also:
///
///  * `GlassButton`, a button outside a bar.
///  * [GlassBarItemStyle], the look of the items.
final class GlassBarButton extends GlassBarItem {
  /// Creates a button showing [icon] or [label].
  const GlassBarButton({
    super.key,
    this.icon,
    this.label,
    this.onPressed,
    this.semanticLabel,
    this.tooltip,
    this.shortcut,
    this.menuChildren,
    this.menuOrder = GlassMenuOrder.automatic,
    this.isSelected = false,
    this.badge,
    this.tint,
    this.zoomSource,
    this.statesController,
    this.focusNode,
    super.sharesBackground,
    super.removesPadding,
    super.visibilityPriority,
    super.menuRepresentation,
  }) : prominent = false,
       assert(
         icon != null || label != null,
         'A GlassBarItem needs an icon or a label.',
       ),
       super._();

  /// Creates a button in a capsule of its own, tinted with [tint], else
  /// [GlassBarItemStyle.prominentColor], its label semibold (UIKit
  /// `.prominent`).
  const GlassBarButton.prominent({
    super.key,
    this.icon,
    this.label,
    this.onPressed,
    this.semanticLabel,
    this.tooltip,
    this.shortcut,
    this.menuChildren,
    this.menuOrder = GlassMenuOrder.automatic,
    this.isSelected = false,
    this.badge,
    this.tint,
    this.zoomSource,
    this.statesController,
    this.focusNode,
    super.visibilityPriority,
    super.menuRepresentation,
  }) : prominent = true,
       assert(
         icon != null || label != null,
         'A GlassBarItem needs an icon or a label.',
       ),
       super._();

  /// The icon, drawn at the bar's icon size and color.
  final Widget? icon;

  /// The label, drawn in the bar's text style; shown when there is no
  /// [icon].
  final Widget? label;

  /// Called on a tap; null disables the button.
  final VoidCallback? onPressed;

  /// What screen readers announce; the label's text by default, else
  /// [tooltip].
  final String? semanticLabel;

  /// What the hint under the button says while a mouse rests on it, as a
  /// `GlassTooltip`'s, which can't stand around an item; null for no hint,
  /// but with a [shortcut], whose hint says the button's title.
  final String? tooltip;

  /// The keys that press the button, or null for none.
  ///
  /// They answer while the focus is in the page of the bar, as
  /// `ScopeCommands` answer, and not while the button is disabled. The hint
  /// under the button shows them, and so does its row in the overflow menu, as
  /// [GlassMenuItem.shortcut]. They run [onPressed]: a button that only opens a
  /// menu has none, and the items of the menu have keys of their own.
  final KeyShortcut? shortcut;

  /// The menu of this button: a tap opens it, or a hold when [onPressed] takes
  /// the tap.
  ///
  /// The whole capsule this button stands in morphs, whatever else shares it:
  /// its glyphs ride the shrinking shape and blur out, and the menu grows from
  /// this button and lands with its top on the capsule's top. Where it lands
  /// does not depend on which button of the capsule opened it. NEAR: the
  /// pressed glyph's dimming is left out, and a custom view in the capsule
  /// hides without riding the shape.
  ///
  /// Measured on an iPhone 16 Pro (menu button passport, "Bar item menu as
  /// primary action").
  final List<GlassMenuEntry>? menuChildren;

  /// How [menuChildren] order when the menu opens upward, as from a
  /// toolbar (UIKit `preferredMenuElementOrder`).
  final GlassMenuOrder menuOrder;

  /// Whether the button shows selected (UIKit `isSelected`): its glyph in
  /// white, or the color that reads on the tint, on a capsule of the tint 7
  /// points past the glyph at each side and 35.33 tall. Screen readers hear
  /// it.
  ///
  /// Measured on the iOS 27.2 simulator (bars passport, "Title menu glyph,
  /// selected item, badge, bare item").
  final bool isSelected;

  /// A badge on the button, usually a `GlassBadge` (UIKit
  /// `UIBarButtonItem.badge`): centered 2.83 points past the glyph's trailing
  /// edge and 2.5 above its top, over the capsule's rim.
  ///
  /// Screen readers hear a `GlassBadge`'s count or text as the button's
  /// value; another widget says nothing.
  ///
  /// Measured on the iOS 27.2 simulator (bars passport, "Title menu glyph,
  /// selected item, badge, bare item").
  final Widget? badge;

  /// The color of the button's glyph or label, and of its capsule while
  /// [isSelected], as UIKit's `tintColor` on an item and SwiftUI's `tint` on a
  /// toolbar button; null for the bar's.
  ///
  /// A [prominent] button's capsule takes it, and its glyph the color that
  /// reads on it. A disabled button keeps the disabled color.
  final Color? tint;

  /// The source a `GlassPageRoute` or a sheet zooms out of and back into:
  /// the button's capsule, glass and glyphs, as UIKit's
  /// `.zoom(sourceBarButtonItemProvider:)` zooms from a bar button; null
  /// for none.
  ///
  /// The bar hides the capsule while the presentation holds the source,
  /// and the presentation draws the capsule in its place, so the page lands
  /// in a capsule that looks as the bar's, as a menu of the button does.
  final MotionSource? zoomSource;

  /// Whether the button stands in a capsule of its own, tinted, its glyph in
  /// the color that reads on the tint and its label semibold (UIKit
  /// `.prominent`); [GlassBarButton.prominent] makes one.
  final bool prominent;

  /// The button's states as it shows, for the app to follow: pressed while a
  /// finger holds it, hovered, focused while focus shows, disabled without an
  /// action or a menu, and selected while [isSelected]; in a navigation bar's
  /// overflow menu, pressed while its row is highlighted.
  ///
  /// The bar writes it only when they change, leaves the states of the app's
  /// own there, such as error, and never disposes it.
  final WidgetStatesController? statesController;

  /// The node the button takes focus with; null for one of the bar's own.
  ///
  /// The bar never disposes it.
  final FocusNode? focusNode;
}

/// Custom content in a bar's capsule, such as a segmented control (UIKit
/// `customView`); its child handles its own input and speaks for itself.
///
/// The [child]'s State lives as long as its page has the item, while another
/// page covers it too, as the State of the page itself does. Items that two
/// pages know by one [key] share it where both show the same kind of widget,
/// and each keep their own where they do not.
///
/// See also:
///
///  * [GlassBarButton], a button the bar draws.
///  * `GlassSearchField`, which a toolbar holds as iOS's bottom search bar.
final class const GlassBarCustomItem({
  /// The content.
  required final Widget child,
  super.key,
  super.sharesBackground,
  super.removesPadding,
  super.visibilityPriority,
  super.menuRepresentation,
}) extends GlassBarItem {
  /// Creates an item showing [child]; [child] handles its own input.
  this : super._();
}

/// A toolbar's search field: iOS 27's bottom search bar, the field filling
/// the room between the items before and after it.
///
/// UIKit: a `UISearchController` in the toolbar
/// (`navigationItem.searchBarPlacementBarButtonItem`). SwiftUI: `searchable`
/// with the toolbar placement.
///
/// Focusing the field opens the search ([GlassSearchController.isOpen]);
/// its close button, Escape and [GlassSearchController.closeView] end it,
/// clearing the query. [GlassSearchController.openView] opens it without
/// the focus. `GlassToolbar` describes the motion.
///
/// A navigation bar takes no search item: its search is
/// `GlassNavigationBar.searchField`.
///
/// See also:
///
///  * [GlassSearchController], the query and the open state.
///  * `GlassSearchField`, the field.
final class const GlassBarSearchItem({
  /// The search's query and open state.
  required final GlassSearchController controller,

  /// The field; null for a `GlassSearchField` of [controller]. A
  /// `GlassSearchField` given here takes [controller] as its own, and
  /// stands on the bar's capsule, whose glass it wears instead of its own.
  final Widget? field,
  super.key,
}) extends GlassBarItem {
  /// Creates a search field item of [controller].
  this : super._();
}

/// A break between capsules.
///
/// UIKit: `UIBarButtonItem.fixedSpace(_:)` and `flexibleSpace()`. SwiftUI:
/// `ToolbarSpacer`. Flutter: [Spacer].
///
/// See also:
///
///  * [GlassBarItem], the items it sets apart.
///  * `GlassToolbar`, which spreads its items by flexible spacers.
final class GlassBarSpacer extends GlassBarEntry {
  /// Creates a break between capsules.
  const GlassBarSpacer() : flexible = false, width = 0;

  /// Creates a break that takes a toolbar's free room: the capsules before the
  /// first flexible spacer stand at the leading side, those after the last at
  /// the trailing side, and those between share the room left in equal parts,
  /// each centered in its own.
  ///
  /// A navigation bar takes it as a plain break.
  const GlassBarSpacer.flexible() : flexible = true, width = 0;

  /// Creates a break that leaves [width] points between the capsules
  /// beside it on top of the bar's gap, as UIKit's
  /// `UIBarButtonItem.fixedSpace(_:)` does.
  const GlassBarSpacer.fixed(this.width) : flexible = false;

  /// Whether the spacer takes a toolbar's free room.
  final bool flexible;

  /// The room a fixed spacer leaves on top of the bar's gap; 0 for the
  /// others.
  final double width;
}

/// How wide a `GlassNavigationBar.titleItem` stands in the room the bar's other
/// capsules leave it.
///
/// The room comes first: it ends [GlassBarMetrics.groupGap] short of the
/// leading and of the trailing capsules, and no title item is wider. A narrower
/// one stands as near the middle of the bar as they let it, as the inline title
/// does.
///
/// ```dart
/// GlassNavigationBar(
///   title: const Text('Chat'),
///   titleItem: GlassBarItem.custom(
///     key: const ValueKey('person'),
///     child: const Text('Ines', maxLines: 1, overflow: TextOverflow.ellipsis),
///   ),
///   titleItemWidth: const GlassTitleItemWidth.fitted(max: 240),
/// )
/// ```
///
/// Fidelity. This package's: UIKit's `titleView` sizes itself, and its glass is
/// the app's.
@immutable
final class GlassTitleItemWidth {
  /// As wide as the room, up to [max] points.
  const GlassTitleItemWidth.fill({this.max = double.infinity})
    : isFitted = false,
      assert(max > 0, 'A title item has a width');

  /// As wide as its content, up to [max] points: the content is laid out in the
  /// room and takes of it what it needs, so one that expands, as a field does,
  /// stands [max] points wide or fills the room.
  ///
  /// The capsule follows its content at once, as the capsule of a button does
  /// whose label changes; a content that animates its own size takes the
  /// capsule along. Meanwhile the content keeps its own width and stands where
  /// it comes to rest, as far as the capsule reaches there. One that expands
  /// does better with [GlassTitleItemWidth.fill], which keeps what stands at an
  /// end of it at that end. The bar's buttons go into the overflow menu as they
  /// do around one that fills its room, whatever the content's width.
  const GlassTitleItemWidth.fitted({this.max = double.infinity})
    : isFitted = true,
      assert(max > 0, 'A title item has a width');

  /// The widest the capsule stands, its [GlassBarMetrics.capsulePadding] at
  /// both sides included; it is never narrower than it is tall.
  final double max;

  /// Whether it is as wide as its content, else as the room.
  final bool isFitted;

  @override
  bool operator ==(Object other) =>
      other is GlassTitleItemWidth &&
      other.max == max &&
      other.isFitted == isFitted;

  @override
  int get hashCode => Object.hash(max, isFitted);

  @override
  String toString() =>
      'GlassTitleItemWidth.${isFitted ? 'fitted' : 'fill'}'
      '(${max.isFinite ? 'max: $max' : ''})';
}

/// How a back button names the page below.
///
/// On an iPhone UIKit 27.2 draws a 44 point circle with the chevron alone in
/// every mode, whatever the page below is called; only a short previous page
/// title the page gives showed beside it, on iOS 27.0. Here a given title
/// shows up to 250 points wide.
///
/// UIKit: `UINavigationItem.BackButtonDisplayMode`.
///
/// Measured on the iOS simulator (bars passport, "Overflow, styles, title menu,
/// back modes" and "Long titles next to the back capsule").
enum GlassBackButtonDisplayMode() {
  /// The chevron and the previous page title the page gives, else, or where
  /// that title is wider than 250 points, the chevron alone; assistive
  /// technology reads that title, else the page below's.
  title,

  /// The chevron alone, read as "Back", as UIKit 27.2 draws it on an
  /// iPhone in this mode and in its `generic`; a given previous page title does
  /// not show.
  minimal,
}
