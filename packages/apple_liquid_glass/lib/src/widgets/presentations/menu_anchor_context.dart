part of 'menu_anchor.dart';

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
/// open. While the finger moves, the menu stands still and unlit, and the
/// preview follows it a few points, across and away from the menu, and stays
/// where it is while the finger is over the menu; a new finger on the open
/// preview pulls it the same way. A tap outside, Escape and Back close the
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
/// too: from 0.42 s on, a finger that goes 10 points on takes the thing along.
/// Once the menu is open, one that goes to the menu slides onto its rows as
/// over any other view, and one that goes 10 points off that way takes the
/// thing out of the preview, and the menu closes.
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
/// neither is how far off the way to the menu a finger takes a thing along; the
/// preview's way back is not measured and rides the menu's close; where the
/// accessory stands and how it comes and goes are not measured.
///
/// See also:
///
///  * [GlassMenuAnchor], a menu a control opens.
///  * `GlassListContextMenu`, a context menu of a list row.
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
  State<GlassContextMenu> createState() => _ContextMenuState();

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

/// Package-internal members of [GlassContextMenu].
@internal
extension GlassContextMenuInternal on GlassContextMenu {
  /// The scale of UIKit's open preview over a preview of natural [size]:
  /// 1.15 while that adds at most 26 points along its longest side, those
  /// points beyond (iPhone 16 Pro, iOS 27).
  static double previewScale(Size size) {
    final longest = size.longestSide;
    if (longest <= 0) return 1;
    return 1 + math.min(0.15 * longest, 26) / longest;
  }

  /// The corners of a preview of the app's own, at its own size.
  ///
  /// Measured on the iOS 27.2 simulator.
  static const previewCorners = BorderRadius.all(Radius.circular(32));

  /// The size of a preview that takes all the room it gets, along the sides
  /// it does, in a [window]: as wide, and as tall as 402 by 574 is.
  ///
  /// Measured on the iOS 27.2 simulator in a 402 point wide window. NEAR: the
  /// height in a window of another width.
  static Size previewFill(Size window) =>
      Size(window.width, math.min(window.height, window.width * 574 / 402));
}

/// What the builds of one held view have as one: where a control draws a part
/// twice, as a tab bar's lens does the tab in it, a touch is the first build's
/// and the second one is what shows. Both grow under the hold and hide as the
/// menu opens.
class _HeldBuilds(MotionClock clock) {
  final MotionSource source = MotionSource();
  final ContextHoldMotion hold = ContextHoldMotion(clock: clock);

  /// The second build, or null while there is none.
  _ContextMenuState? copy;
}

class _ContextMenuState()
    extends _MenuHost<GlassContextMenu>
    with ControlFocus<GlassContextMenu> {
  // The child keeps its state as its preview comes to be pressed, or no longer
  // is, which adds a zoom source around it.
  final _child = GlobalKey(debugLabel: 'GlassContextMenu.child');

  final _accessory = GlobalKey(debugLabel: 'GlassContextMenu.accessory');

  late final _HeldBuilds _builds = _sharedBuilds();

  // The zone of a control that draws the held view twice, or null.
  ZoneActions? _drawnTwice;

  _HeldBuilds _sharedBuilds() {
    _HeldBuilds make() => _HeldBuilds(MotionClockScope.of(context));
    final zone = ZoneActions.maybeOf(context);
    if (zone?.showsCopy == null) return make();
    _drawnTwice = zone;
    return zone!.shared(make);
  }

  ContextHoldMotion get _holdGrowth => _builds.hold;

  @override
  MotionSource get _source => _builds.source;

  // Each moment of a hold: the page may go under the finger in any.
  late final _holding = _holdGrowth.select(
    (hold) => hold.isHeld ? hold.now : null,
  );
  final _heldView = GlobalKey(debugLabel: 'GlassContextMenu.held');

  // What draws the lifted row above its page.
  OverlayEntry? _onTop;

  late final _rest = FollowInteraction(
    _FollowedTouch(onDown: _down, onMove: _move),
    role: InteractionRole.observer,
  );

  // The travel that drops the hold is not measured on iOS.
  late final _hold = _SourceHold(
    this,
    described: false,
    duration: ContextHoldMotion.openAfter,
    allowableMovement: TravelLimit.touchSlop,
    armAfter: ContextHoldMotion.commitAfter,
    onArmed: _armed,
    onStart: _openUnder,
    onCommit: _lifted,
    onFail: _drop,
  ).sequenced(_port.forward);
  WidgetStatesController? _ownStates;

  @override
  FocusNode? get givenFocusNode => widget.focusNode;

  @override
  FocusNode createFocusNode() => HeldStopNode(debugLabel: 'GlassContextMenu');

  // What the region reports of the keyboard focus and the mouse.
  WidgetStatesController get _states =>
      widget.statesController ?? (_ownStates ??= WidgetStatesController());

  late _AnchorStates _shownStates = _AnchorStates(_states, focusNode);

  // The click opens the menu as the hold does: the button held on slides over
  // the rows and chooses where it lifts, as on the Mac, and lifted where it
  // pressed it leaves the menu open.
  late final _secondary = _SecondaryClick(this).sequenced(_port.forward);

  // The open preview as a page's source, and the anchor once the menu has
  // gone, so a page committed out of the preview zooms back into it.
  final _previewSource = MotionSource(debugLabel: 'GlassContextMenu.preview');
  final _idleSource = MotionSource();

  // Where the finger lay as the hold armed or the menu opened under it, for a
  // held view that a finger which goes on from there drags away; null for any
  // other touch.
  Offset? _liftsFrom;

  // Whether a finger has dragged the held view away, whose touch the hold keeps
  // from a scroll view to its end.
  @override
  bool _draggedAway = false;

  // Whether the preview shows: one a finger dragged away is in its hand.
  final _previewStays = ValueNotifier<bool>(true);

  // Whether the menu's layer shows: a committed preview takes it off.
  final _layerVisible = ValueNotifier<bool>(true);

  @override
  ValueListenable<bool> get _layerShown => _layerVisible;

  @override
  bool _pressesPreview(Offset at) =>
      widget.onPreviewPressed != null &&
      _compactAt == null &&
      _previewNow().contains(at);

  @override
  void _pressPreview(double t) {
    tellApp(() => widget.onPreviewPressed?.call(_previewSource));
    if (_previewSource.isHidden) _layerVisible.value = false;
    _close();
  }

  // The press of the pointer's secondary button that opens the menu now, in
  // the anchor's coordinates, read only through that opening.
  Offset? _clicked;

  // Where the menu, open or last opened, stands alone at the pointer, in the
  // anchor's coordinates; null for a menu beside its preview.
  Offset? _compactAt;

  // The dim's opacity at its full, which follows the appearance while the
  // menu shows.
  double _fullDim = 0;

  void _readDim() {
    final full = glassDimmingColorOf(context, _said.style.dimmingColor).a;
    if (full == _fullDim) return;
    _fullDim = full;
    // A command makes the motion's selections read again, the dim's too.
    _contentChanged(animate: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionCopy.of(context)) _builds.copy = this;
  }

  @override
  void dispose() {
    if (identical(_builds.copy, this)) _builds.copy = null;
    _holding.removeListener(_lift);
    _lay();
    _piece?.leave();
    _shownStates.dispose();
    _ownStates?.dispose();
    _layerVisible.dispose();
    _previewStays.dispose();
    super.dispose();
  }

  @override
  void _reportShowing(bool showing) {
    if (showing) {
      _layerVisible.value = _previewStays.value = true;
    } else {
      _piece?.leave();
      _piece = null;
    }
    tellApp(() => (showing ? widget.onOpen : widget.onClose)?.call());
  }

  // The held view where it stands: the source the menu carries along
  // ([MenuMotion.sourceMoved]).
  Rect get _heldRect => _motion?.source.shape ?? Rect.zero;
  Rect _previewRect = Rect.zero;

  // The size the held view has in its page, which may draw it at another as the
  // page comes back to its own: what the lifted copy lays out at. It stays as
  // the view goes from the tree under its menu.
  Size get _heldSize {
    if (_inTree) {
      if (context.findRenderObject() case RenderBox(
        hasSize: true,
        :final size,
      )) {
        _laidOutHeld = size;
      }
    }
    return _laidOutHeld;
  }

  Size _laidOutHeld = Size.zero;

  // The size the held view had as the open preview was placed, which a window
  // that changes lays out anew under it.
  Size _liftedHeld = Size.zero;

  // The size the app's own preview took when it was last laid out.
  Size? _ownPreview;

  // The held view's corners. A frame of the menu reads them, also one that
  // fades after the view has gone.
  late BorderRadius _corners;

  // How tall the accessory was when it was last laid out.
  double _accessoryHeight = 0;

  // What the held view lies on, and whether it is all that does: a row of a
  // list fills its piece of the card, a picture in the row does not.
  HeldGround? _ground;
  bool _fillsGround = false;

  // What the menu lifts of the card under the held view.
  HeldPiece? _piece;

  // How far the preview is from the held view into the open menu.
  late final _opened = MotionSelection<double>(
    () => (_motion?.progress ?? 0).clamp(0.0, 1.0),
    clock: MotionClockScope.of(context),
  );

  // How much shows in the lifted copy of what a page has grown out of
  // meanwhile. It goes back into its place, which is empty by then: whole as
  // long as one sees it beside the page, and gone as the menu ends.
  //
  // NEAR: iOS keeps it whole, and by then a sheet covers it, or it has faded
  // out above a page.
  late final _copyShown = MotionSelection<double>(
    () => ((_motion?.progress ?? 0) * 2).clamp(0.0, 1.0),
    clock: MotionClockScope.of(context),
  );

  // The size the lifted copy lies at in [rect], and how much larger it is
  // drawn: as the held view where it lands, as the one that was lifted in the
  // open preview, and in proportion between them.
  (Size, double) _liftedIn(Rect rect) {
    final held = _heldSize;
    final lifted = _liftedHeld;
    if (held.isEmpty || lifted.isEmpty) return (held, 1);
    final scale = ui.lerpDouble(
      _home.width / held.width,
      _previewRect.width / lifted.width,
      _motion?.progress ?? 0,
    )!;
    // Exactly the view's own size at its own width, not laid out again for a
    // rounding in each frame, nor squeezed into the height that was lifted: a
    // row whose text its menu changed is as tall as its text.
    final own = held.width == lifted.width || scale <= 0;
    return (own ? held : rect.size / scale, scale);
  }

  // The size the copy of the held view lies at under the app's own preview: as
  // [_liftedIn], which a window that changes makes another where it lands than
  // the one that was lifted.
  Size get _copySize =>
      Size.lerp(_heldSize, _liftedHeld, (_motion?.progress ?? 0).clamp(0, 1))!;

  // How much a hold of [growth] points along its longest side grows the held
  // view.
  double _grown(double growth) {
    final longest = _heldSize.longestSide;
    return longest <= 0 ? 1 : 1 + growth / longest;
  }

  // How much the hold grew the held view while the menu opens; none once
  // it closes, as the hidden view is by then.
  double _homeGrowth = 1;

  // How dark the shadow was by then of a view that the hold had lifted off the
  // page, null for any other.
  double? _homeShadow;

  // Where the preview grows out of and lands: the held view where it
  // stands, as the hold grew it.
  Rect get _home {
    final held = _heldRect;
    return Rect.fromCenter(
      center: held.center,
      width: held.width * _homeGrowth,
      height: held.height * _homeGrowth,
    );
  }

  @override
  List<GlassMenuEntry> get _entries => widget.menuChildren;

  @override
  GlassMenuOrder get _order => widget.menuOrder == GlassMenuOrder.automatic
      ? GlassMenuOrder.fixed
      : widget.menuOrder;

  @override
  GlassMenuController? get _controller => widget.controller;

  @override
  bool get _enabled => widget.enabled;

  @override
  String? get _semanticLabel => widget.semanticLabel;

  @override
  void didUpdateWidget(GlassContextMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controlled(oldWidget.controller);
    if (oldWidget.statesController != widget.statesController) _showStates();
  }

  @override
  void focusNodeChanged(FocusNode last) => _showStates();

  void _showStates() {
    _shownStates.dispose();
    _shownStates = _AnchorStates(_states, focusNode);
  }

  void _click(PointerDownInput press) {
    if (!mounted || !_enabled || _isOpen || _roomLeft) return;
    if (widget.accessoryBuilder == null) _clicked = press.position;
    _pageGoes = null;
    _prepare(at: press.time);
    _clicked = null;
    _finger = press.globalPosition;
    _openByHold(press.pointer, press.time);
  }

  @override
  MenuMotion _prepare({double? at}) {
    if (!(_motion?.isPresented ?? false) && _clicked != _compactAt) {
      setState(() => _compactAt = _clicked);
    }
    return super._prepare(at: at);
  }

  // At the pointer the held view is the press, a preview of no size.
  @override
  MenuSource _sourceIn(RenderBox overlay, Rect box) {
    final at = _compactAt;
    return MenuSource(
      at == null
          ? box
          : Rect.fromCenter(center: box.topLeft + at, width: 0, height: 0),
    );
  }

  static Size _liftedSize(Size held) =>
      held * GlassContextMenuInternal.previewScale(held);

  MenuAttachment _attach(Rect held, Size bounds, EdgeInsets padding) =>
      MenuMotionInternal.attachmentTo(
        held,
        preferred: _preferredPreview(_heldSize),
        accessoryHeight: _preferredAccessory,
        bounds: bounds,
        padding: padding,
      );

  // Lifted from the size [held] has in its page, which may still grow to it;
  // at the pointer nothing is.
  Size _preferredPreview(Size held) {
    if (_compactAt != null) return Size.zero;
    final own = widget.previewBuilder == null ? null : _ownPreview;
    return own ?? _liftedSize(held);
  }

  double? get _preferredAccessory =>
      widget.accessoryBuilder == null || _compactAt != null
      ? null
      : _accessoryHeight;

  void _previewLaidOut(double t, Size size) {
    _ownPreview = size;
    _attachAgain(t);
  }

  void _accessoryLaidOut(double t, Size size) {
    _accessoryHeight = size.height;
    _attachAgain(t);
  }

  void _attachAgain(double t) {
    final motion = _motion;
    if (motion == null) return;
    motion.attachedAgain(
      t,
      preferred: _preferredPreview(_liftedHeld),
      accessoryHeight: _preferredAccessory,
    );
    _previewRect = _previewOf(motion);
  }

  @override
  MenuMotion _createMotion(
    MenuSource source,
    Size bounds,
    EdgeInsets padding,
  ) {
    final attachment = _attach(source.shape, bounds, padding);
    final motion = MenuMotionInternal.create(
      tuning: _said.style.tuning(context: true),
      source: source,
      layout: _content.root,
      bounds: bounds,
      padding: padding,
      metrics: _content.metrics,
      attachment: attachment,
      onEvent: _raised.add,
      clock: MotionClockScope.of(context),
    );
    _fillsGround = HeldGround.isFilledBy(context, _heldSize);
    _piece?.leave();
    _piece = switch (_ground) {
      final ground? when _fillsGround => HeldPiece.of(
        context,
        ground: ground,
        source: _source,
      )..join(),
      _ => null,
    };
    _placePreview(motion);
    return motion;
  }

  @override
  void _relayout(
    MenuMotion motion,
    MenuSource source,
    Size bounds,
    EdgeInsets padding,
  ) {
    motion.relayout(
      source: source,
      bounds: bounds,
      padding: padding,
      metrics: _content.metrics,
      attachment: _attach(source.shape, bounds, padding),
    );
    _placePreview(motion);
  }

  @override
  void _moveWithRoom(
    MenuMotion motion,
    MenuSource source,
    Size bounds,
    EdgeInsets padding,
  ) {
    motion.roomChanged(
      motion.clock.now,
      source: source,
      bounds: bounds,
      padding: padding,
      attachment: _attach(source.shape, bounds, padding),
    );
    _placePreview(motion);
  }

  void _placePreview(MenuMotion motion) {
    _leaveHold();
    _liftedHeld = _heldSize;
    _previewRect = _previewOf(motion);
  }

  static Rect _previewOf(MenuMotion motion) =>
      motion.attachment!.preview.shift(motion.previewShift);

  @override
  void _stepped() {
    super._stepped();
    if (_motion?.isClosing ?? false) _leaveHold();
  }

  void _leaveHold() {
    _homeGrowth = 1;
    _homeShadow = null;
  }

  void _armed(double t) {
    if (MotionDragSource.lifts(context, at: _finger)) _liftsFrom = _finger;
  }

  // As on iOS the hold lifts what can be dragged, whether its menu shows by
  // then or not, and a finger that goes on takes it along. One that goes to the
  // open menu, or has been on it, is the menu's.
  @override
  bool _takesHeld(int pointer, double t, Offset global) {
    final from = _liftsFrom;
    if (from == null) return false;
    final motion = _motion;
    final opened = motion != null && motion.isOpen;
    final local = opened ? _local(global) : global;
    if (opened && motion.menuRect.contains(local)) {
      _liftsFrom = null;
      return false;
    }
    final gone = opened
        ? motion.offMenuWay(_local(from), local)
        : (global - from).distance;
    if (gone < MenuMotionInternal.previewPullSlop) return false;
    _liftsFrom = null;
    final box = (opened ? _overlayBox : context.findRenderObject())!;
    final size = (context.findRenderObject()! as RenderBox).size;
    final drawn = MatrixUtils.transformRect(
      box.getTransformTo(null),
      opened
          ? _previewNow()
          : Rect.fromCenter(
              center: size.center(Offset.zero),
              width: size.width * _grown(_holdGrowth.growth),
              height: size.height * _grown(_holdGrowth.growth),
            ),
    );
    if (!MotionDragSource.lift(
      context,
      pointer: pointer,
      at: global,
      drawn: drawn,
    )) {
      return false;
    }
    _drop(t);
    _draggedAway = true;
    if (!opened) return true;
    _pointerCancel(pointer, t);
    _previewStays.value = false;
    motion.releaseSource();
    _close();
    return true;
  }

  void _openUnder(double t) {
    final pointer = _held;
    final shadow = _holdGrowth.isLifted ? _holdGrowth.shadowAt(t) : null;
    final growth = _holdGrowth.release(t);
    if (pointer == null || !mounted || !_enabled || _isOpen) return;
    _prepare(at: t);
    _homeGrowth = _grown(growth);
    _homeShadow = shadow;
    _openByHold(pointer, t);
  }

  // A row leaves its list with its piece of the card as the hold lifts it, and
  // is back in it once the hold ends or the page goes. Any other view grows
  // where it lies.
  void _lift() {
    final lifted =
        _holdGrowth.isLifted &&
        !(_pageGoes?.call() ?? false) &&
        HeldGround.isFilledBy(context, _heldSize);
    if (!lifted) return _lay();
    if (_onTop != null) return;
    final view = _heldView.currentContext!.findRenderObject()!;
    final onTop = _onTop = OverlayEntry(
      builder: (_) => HeldOnTop(view: view as RenderHeldView),
    );
    _portal.overlay.insert(onTop);
  }

  void _lay() {
    _onTop
      ?..remove()
      ..dispose();
    _onTop = null;
  }

  // The finger lifted after the hold opened the menu.
  void _lifted(double t) {
    final pointer = _held;
    _held = null;
    if (pointer != null) _sourceUp(pointer, t, _finger);
  }

  void _drop(double t) {
    _held = null;
    _holdGrowth.release(t);
  }

  void _down(int pointer, double t, Offset global) {
    if (!_enabled ||
        _held != null ||
        _pointer != null ||
        (_motion?.isPresented ?? false)) {
      return;
    }
    _pageGoes = _portal.watchPage();
    _held = pointer;
    _finger = global;
    _liftsFrom = null;
    _draggedAway = false;
    MotionDragSource.leaveHold(context, pointer: pointer, at: global);
    _holding
      ..removeListener(_lift)
      ..addListener(_lift);
    _holdGrowth.down(t);
  }

  void _move(int pointer, double t, Offset global) {
    if (pointer != _held || _takesHeld(pointer, t, global)) return;
    _finger = global;
  }

  Rect _previewNow() {
    final motion = _motion;
    if (motion == null) return _home;
    return Rect.lerp(
      _home,
      _previewRect.shift(motion.previewCarry),
      motion.progress,
    )!.shift(motion.previewPull);
  }

  @override
  double Function(MenuMotion motion) get _dim =>
      (motion) =>
          _compactAt == null && _layerVisible.value ? _fullDim * motion.dim : 0;

  // The held view as it is drawn a second time, as the build of it that shows
  // is where it stands.
  Widget get _copy {
    final twice = _drawnTwice?.showsCopy?.call() ?? false;
    final shown = (twice ? _builds.copy : null) ?? this;
    return InheritedPlace.of(shown.context).wrap(shown.widget.child);
  }

  // The preview with [corners] a page commits out of, while the app takes taps
  // on it.
  Widget _committable(Widget preview, BorderRadiusGeometry corners) =>
      widget.onPreviewPressed == null
      ? preview
      : GlassZoomSource(
          source: _previewSource,
          borderRadius: corners,
          isPreview: true,
          child: preview,
        );

  @override
  List<Widget> _backdrop(_MenuLayerState layer) {
    if (_compactAt != null) return const [];
    final builder = widget.previewBuilder;
    final accessory = widget.accessoryBuilder;
    // The preview is a picture of the anchor, which screen readers read
    // in its place, and which has the focus back once the menu closes.
    return [
      IgnorePointer(
        child: ExcludeFocus(
          child: MotionVisibility(
            visible: _previewStays,
            child: menuDriven(
              layer.frames,
              (motion) => Opacity(opacity: motion.previewOpacity),
              child: ExcludeSemantics(
                child: builder == null
                    ? _liftedChild(layer.frames)
                    : _builtPreview(layer.frames, builder),
              ),
            ),
          ),
        ),
      ),
      if (accessory != null)
        IgnorePointer(
          ignoring: !layer.built.open,
          child: _builtAccessory(layer.frames, accessory),
        ),
    ];
  }

  _AccessoryPlace _accessoryPlaceIn(MenuMotion motion) => _AccessoryPlace(
    preview: _previewNow(),
    room: motion.attachedRoom!.shift(motion.previewCarry),
    gap: motion.attachment!.gap,
    toward: switch (widget.accessoryAlignment) {
      GlassMenuAccessoryAlignment.start => _said.rtl ? 1 : -1,
      GlassMenuAccessoryAlignment.center => 0,
      GlassMenuAccessoryAlignment.end => _said.rtl ? -1 : 1,
    },
  );

  Widget _builtAccessory(
    MotionSelection<MenuMotion> frames,
    WidgetBuilder builder,
  ) => menuDriven(
    frames,
    (motion) {
      final place = _accessoryPlaceIn(motion);
      final shown = motion.progress;
      final scale = motion.traits.reduceMotion || motion.fadesInPlace
          ? 1.0
          : math.max<double>(0, ui.lerpDouble(_accessoryFrom, 1, shown)!);
      return CustomSingleChildLayout(
        delegate: place,
        child: Opacity(
          opacity: shown.clamp(0.0, 1.0),
          alwaysIncludeSemantics: motion.isOpen,
          child: Transform(
            alignment: Alignment(place.toward, 1),
            transform: Matrix4.diagonal3Values(scale, scale, 1),
          ),
        ),
      );
    },
    child: MotionMeasure(
      key: _accessory,
      onSize: _accessoryLaidOut,
      child: Builder(builder: builder),
    ),
  );

  // NEAR: the scale the accessory grows from is not measured.
  static const _accessoryFrom = 0.1;

  @override
  bool _isBeside(Offset at) {
    final size = _accessory.currentContext?.size;
    final motion = _motion;
    return size != null &&
        motion != null &&
        motion.areaAt(at) == MenuArea.off &&
        _accessoryPlaceIn(motion).rectOf(size).contains(at);
  }

  Widget _liftedChild(MotionSelection<MenuMotion> frames) {
    return menuDriven(
      frames,
      (_) {
        // Of this frame: a window that changes lays the row out anew under the
        // layer, which does not build for it.
        final rect = _previewNow();
        final (size, scale) = _liftedIn(rect);
        return menuPlacement(
          rect.topLeft & size,
          Transform(
            alignment: Alignment.topLeft,
            transform: Matrix4.diagonal3Values(scale, scale, 1),
            // On the way to a view the window made narrower its text may turn
            // to more lines before the shape is as tall as they are.
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minHeight: size.height,
              maxHeight: math.max(
                size.height,
                math.max(_heldSize.height, _liftedHeld.height),
              ),
            ),
          ),
        );
      },
      child: _committable(
        MotionCopy(
          leasedShown: _copyShown,
          child: _grounded(
            frames,
            _copy,
            scale: () => _liftedIn(_previewNow()).$2,
          ),
        ),
        widget.borderRadius,
      ),
    );
  }

  // A [copy] of the held view on the ground that fills, as the hold had lifted
  // it. One that stays in the open menu, drawn [scale] times its size, keeps
  // the shadow.
  Widget _grounded(
    MotionSelection<MenuMotion> frames,
    Widget copy, {
    double Function()? scale,
  }) {
    final ground = _fillsGround ? _ground : null;
    if (ground == null) return copy;
    return menuDriven(
      frames,
      (_) {
        final opened = _opened.value;
        final drawn = scale?.call() ?? 1;
        final corners = BorderRadius.lerp(
          ground.corners,
          ground.liftedCorners / (drawn > 0 ? drawn : 1),
          opened,
        )!;
        return CustomPaint(
          painter: scale == null
              ? null
              : HeldShadow(
                  corners: corners,
                  strength: ui.lerpDouble(_homeShadow ?? 0, 1, opened)!,
                  scale: drawn,
                ),
          child: ClipRSuperellipse(
            borderRadius: corners,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: ground.colorAt(opened, hold: _homeShadow),
              ),
            ),
          ),
        );
      },
      child: HeldLift(lift: _opened, child: copy),
    );
  }

  // The app's own preview, fading in over a copy of the child as both fill
  // the shape that grows from the one's size to the other's. What the child
  // holds that a page zooms out of stays where the child is: the copy covers
  // the preview's shape, past its sides where the two are of other proportions,
  // and shows only as they fade.
  Widget _builtPreview(
    MotionSelection<MenuMotion> frames,
    WidgetBuilder builder,
  ) {
    double shown() => ((_motion?.progress ?? 0) * 2).clamp(0.0, 1.0);
    Widget filling(double Function() opacity, Widget child) => menuDriven(
      frames,
      (_) => Opacity(
        opacity: opacity(),
        child: const FittedBox(fit: .cover),
      ),
      child: child,
    );
    return menuDriven(
      frames,
      (_) {
        final corners = _previewCorners;
        return menuPlacement(
          _previewNow(),
          CustomPaint(
            painter: HeldShadow(
              corners: corners,
              strength: (_homeShadow ?? 0) * (1 - _opened.value),
              scale: 1,
            ),
            child: ClipRSuperellipse(borderRadius: corners),
          ),
        );
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          filling(
            () => 1 - shown(),
            MotionCopy(
              child: menuDriven(
                frames,
                (_) => SizedBox.fromSize(size: _copySize),
                child: _grounded(frames, _copy),
              ),
            ),
          ),
          filling(
            shown,
            MotionMeasure(
              onSize: _previewLaidOut,
              child: _PreviewBox(
                window: _overlayBox!.size,
                lifted: _liftedSize(_heldSize),
                child: MotionCopy(
                  standsIn: true,
                  child: _committable(
                    Builder(builder: builder),
                    GlassContextMenuInternal.previewCorners,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // The corners of the app's own preview now, on the way from the held view's.
  BorderRadius get _previewCorners {
    final held = _heldSize;
    final own = _ownPreview;
    final from = _fillsGround ? _ground?.corners ?? _corners : _corners;
    if (own == null || own.isEmpty) return from;
    return BorderRadius.lerp(
      held.isEmpty ? null : from * (_home.width / held.width),
      GlassContextMenuInternal.previewCorners *
          (_previewRect.width / own.width),
      math.max(0, _motion?.progress ?? 0),
    )!;
  }

  @override
  Widget build(BuildContext context) {
    _corners = widget.borderRadius.resolve(Directionality.of(context));
    _say(GlassMenuStyleInternal.resolve(context, widget.style));
    _readDim();
    _ground = HeldGround.maybeOf(context);
    if (focusNode case final HeldStopNode own) {
      own.stops = ZoneActions.maybeOf(context) == null;
    }
    final enabled = widget.enabled;
    final actions = enabled
        ? menuActions(
            _entries,
            localizations: GlassLocalizations.of(context),
            selection: _selection,
          )
        : null;
    final held = KeyedSubtree(key: _child, child: widget.child);
    // The anchor is one node, named by what it shows, with the hold as its
    // long press; the menu is read after it.
    return _host(
      InputRegion(
        interactions: [_rest, _hold, _secondary],
        feedback: (event) =>
            event is LongPressArmEvent ? MotionHaptic.heavyImpact : null,
        statesController: _states,
        mouseCursor: WidgetStateMouseCursor.adaptiveClickable,
        enabled: enabled,
        focusNode: focusNode,
        child: MotionSourceBox(
          source: _source,
          child: MotionScope(
            motion: _holdGrowth,
            child: HeldView(
              key: _heldView,
              hold: _holdGrowth,
              ground: _ground,
              child: GlassHighlightPaint(
                statesListenable: _shownStates,
                shape: LiquidShape.roundedSuperellipse(
                  radius: _corners.topLeft.x,
                ),
                wash: true,
                child: HeldStops(
                  stop: focusNode,
                  anchor: () => context.findRenderObject(),
                  child: RowActions(
                    actions: actions,
                    onLongPress: enabled ? _openFromCode : null,
                    child: widget.onPreviewPressed == null
                        ? held
                        : GlassZoomSource(
                            source: _showing ? _idleSource : _previewSource,
                            borderRadius: widget.borderRadius,
                            isPreview: !_showing,
                            child: held,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Stands the accessory above the [preview], on its left edge where [toward] is
/// -1, its middle at 0 and its right edge at 1, as far as the [room] lets it.
class const _AccessoryPlace({
  required final Rect preview,
  required final Rect room,
  required final double gap,
  required final double toward,
}) extends SingleChildLayoutDelegate {
  Rect rectOf(Size size) {
    final left = preview.left + (preview.width - size.width) * (1 + toward) / 2;
    return Offset(
          math.max(room.left, math.min(left, room.right - size.width)),
          preview.top - gap - size.height,
        ) &
        size;
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: math.max(0, room.width),
        maxHeight: math.max(0, room.height / 2),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      rectOf(childSize).topLeft;

  @override
  bool shouldRelayout(_AccessoryPlace oldDelegate) =>
      preview != oldDelegate.preview ||
      room != oldDelegate.room ||
      gap != oldDelegate.gap ||
      toward != oldDelegate.toward;
}

/// Lays the app's own preview out at the size it takes in [window]: at
/// [GlassContextMenuInternal.previewFill] along a side where it takes all the
/// room it is offered, however much, and at the [lifted] view's along one
/// where it takes none, as a bare color or a picture still loading does.
class const _PreviewBox({
  required final Size window,
  required final Size lifted,
  super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPreviewBox(window, lifted);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPreviewBox renderObject,
  ) => renderObject.update(window, lifted);
}

class _RenderPreviewBox(var Size _window, var Size _lifted)
    extends RenderProxyBox {
  void update(Size window, Size lifted) {
    if (window == _window && lifted == _lifted) return;
    _window = window;
    _lifted = lifted;
    markNeedsLayout();
  }

  double get _offer => _window.height * 2;

  // How tall [child] would be with twice the window to take, without laying it
  // out; null for one that cannot say, as a LayoutBuilder, which answers less
  // than it has just taken.
  double? _dryHeight(RenderBox child) {
    final checking = RenderObject.debugCheckingIntrinsics;
    // A debug build would throw for such a child, a release one does not.
    assert(() {
      RenderObject.debugCheckingIntrinsics = true;
      return true;
    }(), 'lets a child answer that it cannot say');
    try {
      final height = child
          .getDryLayout(BoxConstraints.loose(Size(_window.width, _offer)))
          .height;
      return height < child.size.height - precisionErrorTolerance
          ? null
          : height;
    } finally {
      assert(() {
        RenderObject.debugCheckingIntrinsics = checking;
        return true;
      }(), 'as it was');
    }
  }

  @override
  void performLayout() {
    final child = this.child!;
    Size laidOut(BoxConstraints constraints) {
      child.layout(constraints, parentUsesSize: true);
      return child.size;
    }

    final fill = BoxConstraints.loose(
      GlassContextMenuInternal.previewFill(_window),
    );
    final window = BoxConstraints.loose(_window);
    var room = fill;
    size = laidOut(room);
    // As tall as a preview without a height of its own: it is one, or it has
    // more of its own. Nothing is laid out past the window to tell, as a layout
    // by its size would take another shape there and a list build more rows.
    if (size.height >= fill.maxHeight && fill.maxHeight < window.maxHeight) {
      final own = _dryHeight(child);
      final tall = own == null
          ? laidOut(window).height < window.maxHeight
          : own < _offer;
      if (tall) {
        room = window;
        size = laidOut(room);
      } else if (own == null) {
        size = laidOut(room);
      }
    }
    if (!size.isEmpty) return;
    // At least so large, not tightly so: laid out tightly the child would not
    // tell of the size it takes later, as a picture does once it loads.
    size = laidOut(
      BoxConstraints(
        minWidth: size.width == 0 ? math.min(_lifted.width, room.maxWidth) : 0,
        maxWidth: room.maxWidth,
        minHeight: size.height == 0
            ? math.min(_lifted.height, room.maxHeight)
            : 0,
        maxHeight: room.maxHeight,
      ),
    );
  }
}

/// What the ring and the hover wash around a context menu's anchor follow:
/// its region's states, not hovered where the view answers the pointer itself:
/// while it holds a Tab stop, or as the content of a zone ([ZoneActions]).
class _AnchorStates(
  final ValueListenable<Set<WidgetState>> _states,
  final FocusNode _focus,
) extends ChangeNotifier implements ValueListenable<Set<WidgetState>> {
  this {
    _states.addListener(notifyListeners);
  }

  bool get _heldAnswers => switch (_focus) {
    HeldStopNode(stops: false) => true,
    final focus => holdsStop(focus),
  };

  @override
  Set<WidgetState> get value => _heldAnswers
      ? _states.value.difference(const {WidgetState.hovered})
      : _states.value;

  @override
  void dispose() {
    _states.removeListener(notifyListeners);
    super.dispose();
  }
}

/// The secondary click that opens the menu: a press of the pointer's button
/// opens it at the pointer and is the menu's touch from then on, which ends
/// here where no layer took it; a key opens it beside the preview.
final class _SecondaryClick(final _ContextMenuState _host)
    extends SecondaryClickInteraction {
  PointerDownInput? _press;

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput() when accepts(input):
        _press = input;
      case PointerAcceptedInput(:final pointer):
        if (_press case final press? when press.pointer == pointer) {
          _press = null;
          _host._click(press);
        }
      case PointerMoveInput(:final pointer, :final time, :final globalPosition):
        _host._sourceMove(pointer, time, globalPosition);
      case PointerUpInput(:final pointer, :final time, :final globalPosition):
        _host._sourceUp(pointer, time, globalPosition);
      case PointerCancelInput(:final pointer, :final time):
        _host._sourceCancel(pointer, time);
      case ContextMenuInput():
        _host._openFromCode();
      default:
    }
    return super.handle(input);
  }
}
