import 'package:apple_liquid_glass/motion_laws.dart' show MenuCapsuleSource;
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/context_menu.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_drawing.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/raw.dart'
    show
        GlassMenuAccessoryAlignment,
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

/// Wraps a control, such as a `GlassButton`, whose glass grows into a menu
/// of [menuChildren], as a `UIButton` with a menu does on iOS 27.
///
/// UIKit: `UIButton.menu`. SwiftUI: `Menu`. Flutter: `MenuAnchor`,
/// `CupertinoMenuAnchor`.
///
/// Pass the menu's rows, such as `GlassMenuItem`s, as [menuChildren], and
/// build the control in [builder] from the [GlassMenuController] it is
/// given: `onPressed: controller.open` opens the menu on a tap, and any
/// other action keeps the tap and leaves the menu to a hold. A [child]
/// without a [builder] gets the menu on a hold only. [enabled] false
/// turns the menu off; [controller] opens and closes it from code. The
/// anchor stands wherever the control does, under an `Overlay` such as
/// any `WidgetsApp` gives; the menu needs no route.
///
/// ```dart
/// GlassMenuAnchor(
///   menuChildren: [
///     GlassMenuItem(
///       title: 'Rename',
///       icon: const Icon(CupertinoIcons.pencil),
///       onPressed: () => debugPrint('rename'),
///     ),
///     GlassMenuItem(
///       title: 'Delete',
///       destructive: true,
///       onPressed: () => debugPrint('delete'),
///     ),
///   ],
///   builder: (context, controller, child) => GlassButton(
///     onPressed: controller.open,
///     child: const Text('Edit'),
///   ),
/// )
/// ```
///
/// The menu is a `GlassSurface`: liquid glass on the liquid renderer,
/// blurred and lit glass on the fake renderer, and a translucent fill with
/// a hairline rim and a soft shadow on the flat renderer, which also draws
/// when no `GlassScope` is above.
///
/// A tap with `onPressed: controller.open` opens the menu after UIKit's
/// delay, as `showsMenuAsPrimaryAction`; a hold opens it under the finger
/// either way. The control keeps its own touches, keys, focus, states and
/// semantics; the anchor watches the same touch, presses the control by
/// the menu's press, takes the touch once a hold opens the menu, and lets
/// the finger keep sliding over the open menu to choose the row it lifts
/// from. The control reads as collapsed, and a long press opens the menu,
/// which a screen reader then finds alone; focus returns to the control when
/// the menu closes. The menu shows on the root overlay without a route;
/// Escape, Back and a tap outside close it, and the tap outside reaches
/// nothing under it. With the keyboard in the menu, typing a row's first
/// letters moves the focus to it, as UIKit's type select does
/// (`allowsTypeSelect`). The menu grows out of the control on UIKit's liquid
/// morph springs, the control's glass and the menu one body joined by a neck
/// while they part.
///
/// The control leaves the screen while the menu shows, and the menu draws
/// it live in its place: what the control shows in a frame, such as a
/// title that took the chosen item, rides the morph in that frame, and the
/// close lands on the control where it stands then. A control that
/// describes its glass with a [GlassSource] (a `GlassButton` or
/// [RawGlassButton] does) hands the menu its glass: the menu's glass grows
/// out of its shape and takes its tint at both hand-offs, while its
/// [GlassSourceContent], such as the button's label, fades on it. Any
/// other control grows untinted glass out of its box as a capsule: the
/// control fades as the menu's glass appears over it, and comes back as
/// the glass goes.
///
/// An open menu closes when the window's size or safe area changes, landing
/// on the control where it stands then, as Flutter's `MenuAnchor` closes when
/// the view changes size, and lays itself out again on its resize springs when
/// the text size, Bold Text or the reading direction changes. A text size that
/// changes its width, as an accessibility size does, closes it too. A keyboard
/// rising or falling leaves it open, so a menu opened from a focused field
/// stays open.
///
/// Under Reduce Motion nothing grows or moves: the menu fades in at its frame
/// while the control fades out where it stands, and the other way as it closes,
/// for a button's and a bar item's menu: what comes in does so on a critically
/// damped spring of response 0.5 s, and what goes on one of 0.4 s.
///
/// Fidelity. Measured on iOS 27: the press (menu button passport, "Placement
/// and triggers"). Measured on iPhone 16 Pro frames: the morph's springs (menu
/// button passport, "Progress and shapes"). Measured on the iOS 27.3
/// simulator: the fades under Reduce Motion; and a finger that stops the rows
/// of a long menu gliding by chooses the one under it as it lifts, or scrolls
/// them on, and a second finger scrolls nothing while the first holds a row.
/// NEAR: under Reduce Motion the open starts at once, where iOS starts it about
/// 0.15 s after the call.
///
/// See also:
///
///  * [GlassContextMenu], a menu beside a lifted preview.
///  * `GlassPopUpButton`, a button that shows its chosen item.
///  * [GlassMenuController], which opens and closes it from code.
///  * [RawGlassMenuAnchor], the same menu around a look of the app's own.
///  * `MenuAnchor`, Flutter's menu on a control.
class const GlassMenuAnchor({
  /// The menu's entries; with none the control opens nothing.
  required final List<GlassMenuEntry> menuChildren,

  /// Builds the control the menu grows out of; null shows [child].
  final GlassMenuAnchorChildBuilder? builder,

  /// What [builder] is given to place, or the control itself without a
  /// builder.
  final Widget? child,

  /// Opens and closes the menu from code; null for the anchor's own, which
  /// [builder] is given either way.
  final GlassMenuController? controller,

  /// Called when the menu starts to show.
  final VoidCallback? onOpen,

  /// Called when the menu has gone.
  final VoidCallback? onClose,

  /// Whether a hold and the controller open the menu.
  final bool enabled = true,

  /// What accessibility calls the menu; null names it after the control's
  /// [GlassSourceDescription.semanticLabel], or the menu's default name.
  final String? semanticLabel,

  /// How the rows order in a menu that opens upward.
  final GlassMenuOrder menuOrder = GlassMenuOrder.automatic,

  /// The look of the menu's rows, over the theme's.
  final GlassMenuStyle? style,

  /// What the menu grows out of, in the coordinates of the overlay it is
  /// given, when that is not the control; null, or a call that returns
  /// null, grows it out of the control. It is read where the menu lays out,
  /// before it shows ([heldSource] carries it along after that).
  ///
  /// A bar hands the menu of one of its items a [MenuCapsuleSource]: the
  /// whole capsule around the item morphs into the menu, which lands where
  /// the capsule says.
  final MenuSource? Function(RenderBox overlay)? sourceOf,

  /// A picture of what [sourceOf] grows the menu out of, which the menu's
  /// glass carries as it grows out of it, such as the glyphs of a bar's
  /// capsule; null draws the control live.
  ///
  /// Needs a [sourceOf].
  final Widget? sourceLook,

  /// What the open menu holds in place of the control, which then stays in
  /// view: whatever shows it hides it, as a bar hides the capsule of the
  /// item whose zone's source this is; null holds the control.
  ///
  /// The shown menu follows it as a sheet follows its source: what it grew
  /// out of ([sourceOf]) moves and scales as the held source does, so the
  /// menu closes into it where it stands, under a scroll or a sheet's
  /// drag.
  final MotionSource? heldSource,

  /// Builds the glass of a glass control while the menu grows out of it and
  /// closes into it; null draws the menu's own glass, which the control's turns
  /// into.
  ///
  /// It is for a control whose body an app draws. In the first frame that body
  /// stands where the control's does; on its way it takes the menu's shape, and
  /// fades as the menu's background comes. A bar hands its menus what draws its
  /// capsules.
  final RawGlassMenuSourceGlassBuilder? sourceGlassBuilder,

  /// Whether the control scales under a finger; false when something around
  /// it already does, as a bar's capsule does.
  final bool scalesOnTouch = true,

  /// The value the menu's rows stand for and what a choice reports, as a
  /// pop-up button gives its menu; null for a menu of actions.
  final GlassMenuSelection<Object?>? selection,
  super.key,
}) extends StatefulWidget {
  /// Creates an anchor of [menuChildren] around what [builder] builds, or
  /// around [child] without one.
  this
    : assert(
        builder != null || child != null,
        'A GlassMenuAnchor needs a child, the button that opens it, or a '
        'builder that makes one.',
      ),
      assert(
        sourceLook == null || sourceOf != null,
        'A sourceLook draws what sourceOf grows the menu out of.',
      );

  @override
  State<GlassMenuAnchor> createState() => _GlassMenuAnchorState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IterableProperty<GlassMenuEntry>('menuChildren', menuChildren))
      ..add(
        ObjectFlagProperty<GlassMenuAnchorChildBuilder>.has('builder', builder),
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
        ObjectFlagProperty<MenuSource? Function(RenderBox overlay)>.has(
          'sourceOf',
          sourceOf,
        ),
      )
      ..add(
        DiagnosticsProperty<MotionSource>(
          'heldSource',
          heldSource,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<RawGlassMenuSourceGlassBuilder>.has(
          'sourceGlassBuilder',
          sourceGlassBuilder,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'scalesOnTouch',
          scalesOnTouch,
          defaultValue: true,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassMenuSelection<Object?>>(
          'selection',
          selection,
          defaultValue: null,
        ),
      );
  }
}

class _GlassMenuAnchorState() extends State<GlassMenuAnchor> {
  MenuDrawing? _drawing;

  @override
  Widget build(BuildContext context) {
    final drawing = _drawing = MenuDrawing.of(context, widget.style, _drawing);
    return RawGlassMenuAnchor(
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
      sharesGlass:
          drawing.style.backgroundBuilder == null &&
          widget.sourceGlassBuilder == null,
      sourceGlassBuilder: widget.sourceGlassBuilder ?? MenuDrawing.sourceGlass,
      controller: widget.controller,
      onOpen: widget.onOpen,
      onClose: widget.onClose,
      enabled: widget.enabled,
      semanticLabel: widget.semanticLabel,
      menuOrder: widget.menuOrder,
      sourceOf: widget.sourceOf,
      sourceLook: widget.sourceLook,
      heldSource: widget.heldSource,
      scalesOnTouch: widget.scalesOnTouch,
      selection: widget.selection,
      builder: widget.builder,
      child: widget.child,
    );
  }
}
