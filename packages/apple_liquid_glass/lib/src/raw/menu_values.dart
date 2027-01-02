import 'package:apple_liquid_glass/motion/widgets.dart' show MotionSource;
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/raw/menu_entries.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/foundation.dart'
    show GlassFrame, GlassMenuMetrics;
export 'package:apple_liquid_glass/motion/animation.dart' show MotionSelection;
export 'package:apple_liquid_glass/motion_laws.dart'
    show MenuPlaced, MenuPlacedKind;

/// Builds the line between two groups of a menu, or the row that stands for a
/// group still loading, from [details]; it runs when the menu builds its rows.
typedef RawGlassMenuElementBuilder = Widget Function(
  BuildContext context,
  RawGlassMenuElementDetails details,
);

/// Builds a row or a cell of a menu from [details]; it runs when the menu
/// builds its rows, not as the menu moves or its highlight slides.
typedef RawGlassMenuRowBuilder = Widget Function(
  BuildContext context,
  RawGlassMenuRowDetails details,
);

/// Builds the header of a section of a menu from [details]; it runs when the
/// menu builds its rows.
typedef RawGlassMenuHeaderBuilder = Widget Function(
  BuildContext context,
  RawGlassMenuHeaderDetails details,
);

/// Builds the header of a submenu's card from [details]; it runs when the menu
/// builds the card, not as the card opens.
typedef RawGlassMenuSubmenuHeaderBuilder = Widget Function(
  BuildContext context,
  RawGlassMenuSubmenuHeaderDetails details,
);

/// Builds the highlight of a menu's card from [details]; it runs when the menu
/// builds the card, not as the highlight slides.
typedef RawGlassMenuHighlightBuilder = Widget Function(
  BuildContext context,
  RawGlassMenuHighlightDetails details,
);

/// Builds what a menu or a submenu's card lies on from [details]; it runs when
/// the menu builds its cards, not as they move.
typedef RawGlassMenuBackgroundBuilder = Widget Function(
  BuildContext context,
  RawGlassMenuBackgroundDetails details,
);

/// Builds the glass of the control a menu grows out of, in each [frame] until
/// the menu's background has taken its place.
typedef RawGlassMenuSourceGlassBuilder = Widget Function(
  BuildContext context,
  ValueListenable<GlassFrame> frame,
);

/// Wraps [layer], all that a menu shows on the overlay, in what its parts
/// inherit there.
typedef RawGlassMenuLayerBuilder = Widget Function(
  BuildContext context,
  Widget layer,
);

/// Builds the scroll indicator of a menu's card around its rows from
/// [details]; it runs when the menu builds the card, not as it scrolls.
typedef RawGlassMenuScrollbarBuilder = Widget Function(
  BuildContext context,
  RawGlassMenuScrollbarDetails details,
);

/// What a builder of a `RawGlassMenuAnchor` or a `RawGlassContextMenu` builds
/// an element of a menu from.
///
/// The menu places what the builder returns at [element]'s frame and keeps what
/// the element stands for around it: its semantics, its touch and key target.
///
/// See also:
///
///  * [RawGlassMenuRowDetails], for a row or a cell.
///  * [RawGlassMenuHeaderDetails], for a section's header.
///  * [RawGlassMenuSubmenuHeaderDetails], for the header of a submenu's card.
@immutable
base class const RawGlassMenuElementDetails({
  /// The element as the menu laid it out: its kind, its frame, the title of a
  /// header or of a loading row, and the columns of its mark, glyph and title
  /// from the leading edge.
  required final MenuPlaced element,

  /// The layout of the menu's inside, grown with the text size.
  required final GlassMenuMetrics metrics,

  /// The direction the menu was laid out in; [element]'s columns run from
  /// its leading edge.
  required final TextDirection textDirection,
}) {
  /// Describes an element.
  this;
}

/// What a [RawGlassMenuRowBuilder] builds a menu's row or cell from.
///
/// See also:
///
///  * `RawGlassMenuAnchor.rowBuilder`, which gets them.
///  * `GlassMenuRowDetails`, which adds the look of a glass menu.
@immutable
base class const RawGlassMenuRowDetails({
  /// The entry the row draws: a [GlassMenuItem], which may be an app's own
  /// class of it, or a [GlassSubmenu].
  ///
  /// A `GlassPopUpItem` arrives as the [GlassMenuItem] it draws as: its
  /// title, subtitle, glyph and whether it is enabled, checked where its
  /// value is the selection's; choosing it reports its value, so its
  /// [GlassMenuItem.onPressed] is null.
  required final GlassMenuEntry entry,
  required super.element,

  /// Whether the row can be chosen.
  required final bool enabled,

  /// Whether the highlight shows on the row, as it moves under a finger,
  /// the keyboard or the pointer.
  ///
  /// The menu does not build the row again as it changes, so what follows
  /// it listens to it.
  required final ValueListenable<bool> highlighted,
  required super.metrics,
  required super.textDirection,
}) extends RawGlassMenuElementDetails {
  /// Describes a row.
  this;
}

/// What a [RawGlassMenuHeaderBuilder] builds a menu section's header from.
///
/// See also:
///
///  * `RawGlassMenuAnchor.headerBuilder`, which gets them.
///  * `GlassMenuHeaderDetails`, which adds the look of a glass menu.
@immutable
base class const RawGlassMenuHeaderDetails({
  /// The header's text.
  required final String title,
  required super.element,
  required super.metrics,
  required super.textDirection,
}) extends RawGlassMenuElementDetails {
  /// Describes a header.
  this;
}

/// How far the header of a submenu's card is on its way from the row the card
/// grew out of to a header, in one frame.
///
/// See also:
///
///  * [RawGlassMenuSubmenuHeaderDetails.frame], which publishes them.
@immutable
final class const GlassMenuSubmenuHeaderFrame({
  /// Where the title starts now, from the header's leading edge: on its way
  /// from the row's column to the header's own.
  required final double titleStart,

  /// Where the center of the glyph is now, from the header's leading edge, or
  /// null for a submenu without one.
  final double? imageCenter,

  /// How much of the header's title shows in place of the row's, from 0 to 1:
  /// the title turns bold.
  final double boldness = 1,

  /// How far the chevron has turned from pointing into the submenu to pointing
  /// back out of it, from 0 to 1.
  final double chevronTurn = 1,

  /// How present the separator under the header is, from 0 to 1.
  final double separatorOpacity = 1,
}) {
  /// A frame of an open card's header, unless it says otherwise.
  this;

  @override
  bool operator ==(Object other) =>
      other is GlassMenuSubmenuHeaderFrame &&
      other.titleStart == titleStart &&
      other.imageCenter == imageCenter &&
      other.boldness == boldness &&
      other.chevronTurn == chevronTurn &&
      other.separatorOpacity == separatorOpacity;

  @override
  int get hashCode => Object.hash(
    titleStart,
    imageCenter,
    boldness,
    chevronTurn,
    separatorOpacity,
  );

  @override
  String toString() =>
      'GlassMenuSubmenuHeaderFrame(title: $titleStart, image: $imageCenter, '
      'boldness: $boldness, turn: $chevronTurn, '
      'separator: $separatorOpacity)';
}

/// What a [RawGlassMenuSubmenuHeaderBuilder] builds the header of a submenu's
/// card from.
///
/// A card grows out of the row of its submenu and its header takes the place of
/// that row, so the first frame of [frame] looks like the row and the last
/// like a header. The header is the way back: a tap on it, a screen reader and
/// the keys send the card into its row.
///
/// See also:
///
///  * `RawGlassMenuAnchor.submenuHeaderBuilder`, which gets them.
///  * `GlassMenuSubmenuHeaderDetails`, which adds the look of a glass menu.
@immutable
base class const RawGlassMenuSubmenuHeaderDetails({
  /// The submenu the card shows.
  required final GlassSubmenu entry,

  /// The header as the menu laid it out ([MenuPlacedKind.cardHeader]): its
  /// frame and the columns of its glyph and title from the leading edge.
  required super.element,

  /// The row the card grew out of, as the menu laid it out.
  required final MenuPlaced row,

  /// The header's frames as the card opens and closes.
  ///
  /// The menu does not build the header again as they change, so what follows
  /// them listens to them.
  required final MotionSelection<GlassMenuSubmenuHeaderFrame> frame,
  required super.metrics,
  required super.textDirection,
}) extends RawGlassMenuElementDetails {
  /// Describes a header.
  this;
}

/// What a [RawGlassMenuHighlightBuilder] builds a card's highlight from.
///
/// The builder's widget fills the card's content, under its rows.
///
/// See also:
///
///  * `RawGlassMenuAnchor.highlightBuilder`, which gets them.
///  * `GlassMenuLayoutDelegate.highlightOf`, which says where it stands.
@immutable
base class const RawGlassMenuHighlightDetails({
  /// Where the highlight shows in the card's content, with its corners, or
  /// null while it shows on no row: on each where the menu's layout says
  /// (`GlassMenuLayoutDelegate.highlightOf`). It slides from row to row on the
  /// menu's highlight spring.
  ///
  /// The menu does not build the highlight again as it moves, so what
  /// follows it listens to it.
  required final ValueListenable<RRect?> rrect,
}) {
  /// Describes a highlight.
  this;
}

/// What a [RawGlassMenuBackgroundBuilder] builds the background of a menu or of
/// a submenu's card from.
///
/// What the builder returns is laid out in a box as large as the menu's layer
/// for the menu itself, as large as the card for a submenu's, under the rows,
/// and takes no touches. The menu clips its rows to the body of [frame], so a
/// background is that body: `GlassClip.live` cuts a widget to it, and a painter
/// draws the path `GlassBody.of` gives.
///
/// See also:
///
///  * `RawGlassMenuAnchor.backgroundBuilder`, which gets them.
///  * `GlassMenuBackgroundDetails`, which adds the look of a glass menu.
@immutable
base class const RawGlassMenuBackgroundDetails({
  /// The body of the menu in each frame: where it is, its outline, the glow
  /// under a finger and how present it is.
  ///
  /// The menu does not build the background again as it changes, so what
  /// follows it listens to it.
  required final ValueListenable<GlassFrame> frame,

  /// Whether the body is a submenu's card rather than the menu itself.
  required final bool isSubmenu,
}) {
  /// Describes a background.
  this;
}

/// What a [RawGlassMenuScrollbarBuilder] builds a card's scroll indicator from.
///
/// See also:
///
///  * `RawGlassMenuAnchor.scrollbarBuilder`, which gets them.
@immutable
final class const RawGlassMenuScrollbarDetails({
  /// The card's scroll position.
  required final ScrollController controller,

  /// Whether the card has more rows than it shows. One whose menu still grows
  /// to hold them has none to scroll to; keep the indicator around [child] then
  /// and draw it clear, so the rows stay in their place of the tree.
  required final bool scrolls,

  /// The radius of the card's corners, which the indicator stays clear of.
  required final double cornerRadius,

  /// The card's rows in their scroll view, which the indicator goes around.
  required final Widget child,
}) {
  /// Describes a scroll indicator.
  this;
}

/// Builds the held view of a context menu from [details].
typedef RawGlassContextMenuHeldBuilder = Widget Function(
  BuildContext context,
  RawGlassContextMenuHeldDetails details,
);

/// What a [RawGlassContextMenuHeldBuilder] builds the held view from.
///
/// See also:
///
///  * `RawGlassContextMenu.heldBuilder`, which gets them.
@immutable
final class const RawGlassContextMenuHeldDetails({
  /// The states the held view shows: focused while the keyboard focus is on the
  /// view itself, hovered while the pointer is over it and nothing in it
  /// answers the pointer.
  ///
  /// The menu does not build the view again as they change, so what follows
  /// them listens to them.
  required final ValueListenable<Set<WidgetState>> states,

  /// The corners of the view.
  required final BorderRadius borderRadius,

  /// The view, which the builder keeps.
  required final Widget child,
}) {
  /// Describes a held view.
  this;
}

/// Builds what a page grows out of from [details].
typedef RawGlassContextMenuSourceBuilder = Widget Function(
  BuildContext context,
  RawGlassContextMenuSourceDetails details,
);

/// What a [RawGlassContextMenuSourceBuilder] builds the source of a page from.
///
/// See also:
///
///  * `RawGlassContextMenu.previewSourceBuilder`, which gets them.
@immutable
final class const RawGlassContextMenuSourceDetails({
  /// The source to put on the box of [child].
  required final MotionSource source,

  /// The corners of [child].
  required final BorderRadiusGeometry borderRadius,

  /// Whether [child] is the preview that a page commits out of, rather than the
  /// held view under a preview.
  required final bool isPreview,

  /// The preview or the held view, which the builder keeps.
  required final Widget child,
}) {
  /// Describes a source.
  this;
}

/// What a menu's cards are drawn with.
@internal
@immutable
final class const MenuParts({
  required final RawGlassMenuRowBuilder row,
  required final RawGlassMenuBackgroundBuilder background,

  /// What the texts of the parts inherit.
  required final TextStyle textStyle,
  final RawGlassMenuHeaderBuilder? header,
  final RawGlassMenuSubmenuHeaderBuilder? submenuHeader,
  final RawGlassMenuElementBuilder? separator,
  final RawGlassMenuElementBuilder? loading,
  final RawGlassMenuHighlightBuilder? highlight,
  final RawGlassMenuScrollbarBuilder? scrollbar,
}) {
  @override
  bool operator ==(Object other) =>
      other is MenuParts &&
      other.row == row &&
      other.background == background &&
      other.header == header &&
      other.submenuHeader == submenuHeader &&
      other.separator == separator &&
      other.loading == loading &&
      other.highlight == highlight &&
      other.scrollbar == scrollbar &&
      other.textStyle == textStyle;

  @override
  int get hashCode => Object.hash(
    row,
    background,
    header,
    submenuHeader,
    separator,
    loading,
    highlight,
    scrollbar,
    textStyle,
  );
}
