import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/theme.dart'
    show glassDimmingColorOf;
import 'package:apple_liquid_glass/src/widgets/navigation/page_route.dart'
    show GlassZoomSource;
import 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_drawing.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Shows a menu beside a lifted preview of [child] when it is held, as an
/// iOS 27 context menu does.
///
/// UIKit: `UIContextMenuInteraction`. SwiftUI: `contextMenu`. Flutter:
/// `CupertinoContextMenu`.
///
/// A finger resting on [child] grows it by UIKit's measured law (nothing for
/// 0.184 s, then 32 points a second to 8 points, then 20 a second to 15 points
/// along its longest side); a finger that moves drops it back, and so does one
/// that lifts before 0.42 s. A row of a list that the menu is around goes in
/// front of its list as it starts to grow, on its piece of the card, and casts
/// a shadow, whole after 0.58 s; its corners round as the menu opens. From 0.42
/// s on the hold takes the touch, so a control in [child] does not run on the
/// release, which opens the menu. Held for 0.78 s, the page dims (20 percent
/// light, 48 percent dark), the preview lifts to 1.15 times its size (26 points
/// at most), fitted into the safe area, and the menu grows out of its center
/// beside it, on one spring of response 0.284 s. The finger then slides onto a
/// row and chooses it on release; let go on the preview, it leaves the menu
/// open. On its way to the menu the finger takes the preview along by a few
/// points, across and away from the menu. Once it has been on the menu, the
/// preview stays where it is, and past the menu's edge the menu stretches after
/// the finger, as a button's menu does; iOS 27 moves the preview there and
/// leaves the menu still, and this package does not on purpose. A new finger on
/// the open preview does the same. A tap outside, Escape and Back close the
/// menu, which shrinks back toward the preview's center and clears on the way,
/// its glass gone before it is there. [previewBuilder] draws the open preview
/// in place of a copy of [child], at a size of its own, fading in as it lifts.
/// [accessoryBuilder] puts a view of the app's own above it, such as a row of
/// reactions: the menu then always stands below, and the whole column moves up
/// to fit.
///
/// A page that an item opens from a [GlassZoomSource] in [child] grows out of
/// [child] in its place, while the lifted copy or the preview of a
/// [previewBuilder] goes back there (measured on the iOS 27.3 simulator, a page
/// and a sheet). Out of a preview that holds a [GlassZoomSource] of the same
/// source it grows from there.
///
/// What an item opens in a navigator below the overlay of the menu, as in a
/// tab, meets the menu as it does on iOS 27.3 (measured on the simulator): a
/// page that is pushed comes under the lifted copy and the menu, which fade out
/// above it in about 0.13 s, and the dim goes evenly over the page and the
/// bars. A sheet or an alert comes over all of it. NEAR: on the navigator of
/// that overlay itself, as in an app with no other, a page comes over the menu
/// too.
///
/// Around or inside a thing that can be picked up (`MotionDragSource`, an item
/// of a `SliverMotionDragList` or a `MotionDragLayout`) the hold lifts that
/// too: from 0.42 s on, a finger that goes 20 points on takes the thing along,
/// and no menu opens. Once the menu is open, a finger that goes to the menu
/// slides onto its rows as over any other view, and one that goes about 40
/// points any other way takes the thing out of the preview, and the menu
/// closes.
///
/// An open menu closes when the window's size or safe area changes, its
/// preview landing on [child] where it stands then, and lays itself out again
/// when the text size or Bold Text changes, or closes where that changes its
/// width; a keyboard rising or falling leaves it open. Its dim follows a switch
/// between light and dark while it shows.
///
/// Under Reduce Motion the held view keeps its size under the finger. The
/// preview still lifts, the menu still grows out of it, and the menu closes at
/// its size, fading and sliding over the 16 points to the preview on a
/// critically damped spring of response 0.4 s.
///
/// A press of the secondary mouse button opens the menu alone at the
/// pointer, at once, as UIKit's compact appearance does on iPadOS: no
/// preview and no dim, [child] stays in place, and the menu grows out of
/// the press and stands as beside a preview of no size there, 16 points
/// below the pointer (above it where it does not fit), centered on it or,
/// near the sides, with its edge on it. Not measured on iOS. With an
/// [accessoryBuilder] it lifts the preview at once, as a key does, for the
/// accessory to stand on.
///
/// The context menu key and Shift+F10 open the menu beside its preview from
/// the keyboard focus: on [child], a Tab stop of its own, or on a control
/// inside it (a row under the menu), which is then the one stop and keeps
/// its own Space and Enter, ring and hover.
///
/// Around what a bar, a selector or a sidebar shows for an item (the
/// `itemBuilder` of a `GlassTabBarStyle` and of a `RawGlassSelector`, the
/// `rowBuilder` of a `GlassTabSidebar`) the menu is the item's: these keys on
/// the focused item open it, screen readers find its actions there, and it is
/// no Tab stop.
///
/// Screen readers find the menu's items as custom actions, as UIKit's
/// `accessibilityCustomActions` give them: each enabled, shown
/// [GlassMenuItem] with an action, through sections and enabled, shown
/// submenus, runs it without opening the menu. An item in a submenu reads
/// the submenu's title first ("Sort By, Name" in English,
/// `GlassLocalizations.menuItemInSubmenuLabel`). What a [GlassMenuDeferred]
/// loads is not offered: listing it would load it before the menu opens. The
/// actions sit on the menu's node, which [child] merges into when it is not
/// a node of its own, and a `GlassListRow` under the menu carries them, and
/// the long press that opens the menu, on its own node.
///
/// Fidelity. Fitted to iOS 27 frames: the growth under the finger, the
/// preview's lift and the spring of the preview and the menu (context menu
/// passport, "Spec"). Measured on an iPhone 16 Pro: the hold and the dim
/// (context menu passport, "Spec"). Fitted to iOS 27.2 simulator frames: the
/// menu's shape, glass and rows on the way out and back, and the preview under
/// the finger (context menu passport, "The morph under the finger"); the
/// close under Reduce Motion (context menu passport, "Reduce Motion and large
/// Dynamic Type, button menu"). Measured on the iOS 27.3 simulator: the ground
/// and the shadow of a held row, that [child] does not show while its preview
/// is lifted, under Reduce Motion too, and that the preview and the menu stand
/// still under a finger over the menu. NEAR: under Reduce Motion the dim and
/// the preview keep their overshoot, where iOS's go without it on springs not
/// measured, and the preview follows the finger as without it, not measured;
/// where a finger near the way to the menu takes a thing along is fitted within
/// 2 points, and to menus below their preview alone; the preview's way back is
/// not measured and rides the menu's close; where the accessory stands and how
/// it comes and goes are not measured.
///
/// See also:
///
///  * [GlassMenuAnchor], a menu a control opens.
///  * `GlassListContextMenu`, a context menu of a list row.
///  * [RawGlassContextMenu], the same menu around a look of the app's own.
///  * `CupertinoContextMenu`, Flutter's context menu.
class const GlassContextMenu({
  /// The menu's entries.
  required final List<GlassMenuEntry> menuChildren,

  /// What is held.
  required final Widget child,

  /// The corners of [child], as `GlassZoomSource.borderRadius` gives a
  /// source's: a page that [onPreviewPressed] opens grows out of them and goes
  /// back into them, an app's own preview ([previewBuilder]) turns its corners
  /// from them, and the ring of the keyboard focus and the hover's wash have
  /// them.
  ///
  /// UIKit: the `visiblePath` of the preview's `UIPreviewParameters`. SwiftUI:
  /// `contentShape(.contextMenuPreview, _:)`.
  final BorderRadiusGeometry borderRadius = BorderRadius.zero,

  /// Builds the preview shown while the menu is open, or null for a copy
  /// of [child] at 1.15 times its size.
  ///
  /// The preview keeps the size it takes by itself, the window's at most,
  /// centered on [child] and fitted into the safe area, with corners of 32
  /// points that shrink with the fit; the menu stands 16 points from it and
  /// follows a change of its size at once. Along a side where it takes all the
  /// room it is offered, as a page does, it has no size of its own and is laid
  /// out as wide as the window, or 574 points tall for each 402 of the
  /// window's width, and then fitted. Along a side where it takes none, as a
  /// bare color or a picture still loading does, it stands at the lifted
  /// [child]'s size.
  ///
  /// Measured on the iOS 27.2 simulator: a preview's own size, its corners and
  /// the menu's distance, and 402 by 574 points fitted to 370 by 528 for a
  /// preview without a size in a 402 point wide window. NEAR: that height in a
  /// window of another width, at most the window's, is not measured, nor is how
  /// the preview's corners and content turn from the held view's into its own.
  final WidgetBuilder? previewBuilder,

  /// Builds a view shown above the open preview while the menu is, such as a
  /// row of reactions to a message, or null for none.
  ///
  /// It keeps the size it takes by itself, however the preview scales, 16
  /// points from the preview with an edge on the preview's
  /// ([accessoryAlignment]), moved in where that leaves the safe area less 16
  /// points; it gets that width at most, and half of that height. It grows out
  /// of the preview's corner and fades in as the menu opens, and goes the same
  /// way; under Reduce Motion it only fades.
  ///
  /// With one the menu stands below the preview wherever the held view is: the
  /// accessory, the preview and the menu move up together to fit. A press of
  /// the secondary mouse button lifts the preview too, in place of a menu alone
  /// at the pointer.
  ///
  /// Its controls take their own touches, and a touch on it neither pulls the
  /// preview nor closes the menu: a control that is to close it does so with a
  /// [GlassMenuController]. The finger that held the menu open chooses
  /// nothing on it.
  ///
  /// ```dart
  /// accessoryBuilder: (context) => GlassSurface(
  ///   child: Row(
  ///     mainAxisSize: MainAxisSize.min,
  ///     children: [
  ///       for (final emoji in reactions)
  ///         GlassButton.plain(
  ///           onPressed: () {
  ///             react(emoji);
  ///             menu.close();
  ///           },
  ///           child: Text(emoji),
  ///         ),
  ///     ],
  ///   ),
  /// ),
  /// ```
  ///
  /// NEAR: the distance, the limits and the way in and out are this package's
  /// own, not measured on iOS.
  final WidgetBuilder? accessoryBuilder,

  /// Which edge of the open preview the accessory stands on.
  final GlassMenuAccessoryAlignment accessoryAlignment =
      GlassMenuAccessoryAlignment.start,

  /// Opens and closes the menu from code.
  final GlassMenuController? controller,

  /// Called when the menu starts to show.
  final VoidCallback? onOpen,

  /// Called when the menu has gone.
  final VoidCallback? onClose,

  /// Whether a hold opens the menu.
  final bool enabled = true,

  /// What accessibility reads for the menu.
  final String? semanticLabel,

  /// How the rows order in a menu that opens above the preview: in their
  /// own order by default, as UIKit's context menus keep them.
  final GlassMenuOrder menuOrder = GlassMenuOrder.automatic,

  /// The look of the menu's rows, over the theme's.
  final GlassMenuStyle? style,

  /// Called with the open preview as a source when a tap lands on it, as
  /// UIKit calls `willPerformPreviewActionForMenuWith`; null leaves a tap
  /// there closing the menu.
  ///
  /// A `GlassPageRoute` pushed with the source grows out of the preview as
  /// UIKit commits a tapped preview into the page it opens (`.pop`): the menu
  /// and its dim go at once, the preview fills the growing page and fades out
  /// over its first 0.14 s, the page fades in and the screen behind gives way
  /// to the page's background. Popped, the page zooms back into [child].
  /// Pushing nothing closes the menu as usual (`.dismiss`).
  ///
  /// ```dart
  /// onPreviewPressed: (MotionSource preview) => Navigator.of(context).push(
  ///   GlassPageRoute(source: preview, builder: (_) => const PlantPage()),
  /// ),
  /// ```
  ///
  /// Not reproduced: UIKit draws the page twice, live in the growing preview
  /// and whole behind the fading screen; here it draws once, in the preview,
  /// over the page's background color. UIKit's "popped" haptic at the tap is
  /// not played (its kind is not measured).
  ///
  /// Measured on the iOS 27.2 simulator: the preview's commit (context menu
  /// passport, "Preview commit animation").
  final ValueChanged<MotionSource>? onPreviewPressed,

  /// Receives the states of the held view's region: hovered, focused and
  /// pressed as input sets them, and any an app sets itself, such as
  /// selected, which input leaves; null for the menu's own.
  ///
  /// A given controller is the app's to dispose.
  final WidgetStatesController? statesController,

  /// The held view's focus: a Tab stop where the context menu key opens the
  /// menu; null for the menu's own, which steps aside from traversal while
  /// [child] holds a stop of its own.
  ///
  /// A given node keeps its own `skipTraversal`, and is the app's to
  /// dispose.
  final FocusNode? focusNode,
  super.key,
}) extends StatefulWidget {
  /// Creates a context menu of [menuChildren] for [child].
  this;

  @override
  State<GlassContextMenu> createState() => _GlassContextMenuState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IterableProperty<GlassMenuEntry>('menuChildren', menuChildren))
      ..add(
        DiagnosticsProperty<BorderRadiusGeometry>(
          'borderRadius',
          borderRadius,
          defaultValue: BorderRadius.zero,
        ),
      )
      ..add(
        ObjectFlagProperty<WidgetBuilder>.has('previewBuilder', previewBuilder),
      )
      ..add(
        ObjectFlagProperty<WidgetBuilder>.has(
          'accessoryBuilder',
          accessoryBuilder,
        ),
      )
      ..add(
        EnumProperty<GlassMenuAccessoryAlignment>(
          'accessoryAlignment',
          accessoryAlignment,
          defaultValue: GlassMenuAccessoryAlignment.start,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassMenuController>(
          'controller',
          controller,
          defaultValue: null,
        ),
      )
      ..add(ObjectFlagProperty<VoidCallback>.has('onOpen', onOpen))
      ..add(ObjectFlagProperty<VoidCallback>.has('onClose', onClose))
      ..add(DiagnosticsProperty<bool>('enabled', enabled, defaultValue: true))
      ..add(StringProperty('semanticLabel', semanticLabel, defaultValue: null))
      ..add(
        EnumProperty<GlassMenuOrder>(
          'menuOrder',
          menuOrder,
          defaultValue: GlassMenuOrder.automatic,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassMenuStyle>('style', style, defaultValue: null),
      )
      ..add(
        ObjectFlagProperty<ValueChanged<MotionSource>>.has(
          'onPreviewPressed',
          onPreviewPressed,
        ),
      )
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'statesController',
          statesController,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<FocusNode>(
          'focusNode',
          focusNode,
          defaultValue: null,
        ),
      );
  }
}

class _GlassContextMenuState() extends State<GlassContextMenu> {
  MenuDrawing? _drawing;

  @override
  Widget build(BuildContext context) {
    final drawing = _drawing = MenuDrawing.of(context, widget.style, _drawing);
    return RawGlassContextMenu(
      menuChildren: widget.menuChildren,
      layout: drawing.layout,
      motion: drawing.style.motion,
      textStyle: drawing.style.textStyle,
      rowBuilder: drawing.row,
      headerBuilder: drawing.header,
      submenuHeaderBuilder: drawing.submenuHeader,
      separatorBuilder: drawing.separator,
      loadingBuilder: drawing.loading,
      highlightBuilder: drawing.highlight,
      backgroundBuilder: drawing.background,
      scrollbarBuilder: drawing.scrollbar,
      layerBuilder: MenuDrawing.layer,
      dimmingColor: glassDimmingColorOf(context, drawing.style.dimmingColor),
      heldBuilder: MenuDrawing.held,
      previewSourceBuilder: MenuDrawing.previewSource,
      borderRadius: widget.borderRadius,
      previewBuilder: widget.previewBuilder,
      accessoryBuilder: widget.accessoryBuilder,
      accessoryAlignment: widget.accessoryAlignment,
      controller: widget.controller,
      onOpen: widget.onOpen,
      onClose: widget.onClose,
      enabled: widget.enabled,
      semanticLabel: widget.semanticLabel,
      menuOrder: widget.menuOrder,
      onPreviewPressed: widget.onPreviewPressed,
      statesController: widget.statesController,
      focusNode: widget.focusNode,
      child: widget.child,
    );
  }
}
