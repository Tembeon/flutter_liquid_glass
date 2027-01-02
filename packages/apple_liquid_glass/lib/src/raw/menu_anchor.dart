part of 'menu.dart';

/// Builds the control a `GlassMenuAnchor` wraps, given the anchor's
/// [controller] and its `child`.
///
/// Flutter: `MenuAnchorChildBuilder`. It keeps that shape rather than this
/// package's `(context, details)`, so a builder written for `MenuAnchor`
/// moves over unchanged.
typedef GlassMenuAnchorChildBuilder = Widget Function(
  BuildContext context,
  GlassMenuController controller,
  Widget? child,
);

/// The behaviour of a menu that grows out of a control, without a look: how it
/// opens, its motion, its input, keys and semantics, around the rows
/// [rowBuilder] draws and the background [backgroundBuilder] draws, where
/// [layout] puts them.
///
/// [menuChildren] are the entries of `GlassMenuAnchor`: a [GlassMenuItem], a
/// [GlassSubmenu] with a card of its own, a [GlassMenuSection], a
/// [GlassMenuDeferred] that loads its entries, a [GlassMenuWidget] with a
/// widget in place of a row. An entry of an app's own extends [GlassMenuItem]
/// with what its row draws, and [rowBuilder] finds it in its details:
///
/// ```dart
/// final class PersonItem(final Person person, {super.onPressed})
///     extends GlassMenuItem {
///   this : super(title: person.name);
/// }
/// ```
///
/// ```dart
/// RawGlassMenuAnchor(
///   menuChildren: [
///     for (final person in people)
///       PersonItem(person, onPressed: () => assign(person)),
///   ],
///   layout: const GlassMenuRowsLayout(
///     metrics: GlassMenuMetrics(width: 280, rowHeight: 64),
///   ),
///   rowBuilder: (context, details) => PersonRow(
///     (details.entry as PersonItem).person,
///     highlighted: details.highlighted,
///   ),
///   backgroundBuilder: (context, details) => Paper(details.frame),
///   builder: (context, controller, child) => Avatars(onTap: controller.open),
/// )
/// ```
///
/// The menu keeps what an entry stands for around whatever a builder draws: its
/// place, its semantics, its touch and key target. It opens, closes and moves
/// as `GlassMenuAnchor` does, which is built on it: on a tap that calls
/// [GlassMenuController.open] or under a hold, along the finger that goes on to
/// its rows, with the keys, and for a screen reader. A builder runs when the
/// menu builds, not in a frame of its motion: what moves reaches it as a
/// listenable in its details.
///
/// The menu grows out of the control. A control with no glass of the package is
/// drawn live in the menu's shape, whole, and fades as the background comes.
/// The glass of a `GlassButton` or another `GlassSurface` is not drawn twice:
/// its label rides the shape, and [sourceGlassBuilder] draws its glass
/// meanwhile.
///
/// It has no theme and no defaults for its look. Its texts inherit [textStyle],
/// and its rows grow with the text size as [layout] has them.
///
/// See also:
///
///  * `GlassMenuAnchor`, the menu in iOS's look.
///  * [RawGlassContextMenu], the same for a menu beside a lifted preview.
///  * [GlassMenuLayoutDelegate], for a menu that is no column of rows.
class const RawGlassMenuAnchor({
  /// The menu's entries; with none the control opens nothing.
  required final List<GlassMenuEntry> menuChildren,

  /// Builds a row or a cell: an item, one of the app's own or a submenu.
  required final RawGlassMenuRowBuilder rowBuilder,

  /// Builds what the menu and the cards of its submenus lie on.
  required final RawGlassMenuBackgroundBuilder backgroundBuilder,

  /// Builds the header of a section with a title; null leaves its place empty.
  final RawGlassMenuHeaderBuilder? headerBuilder,

  /// Builds the header of a submenu's card, which a tap on goes back; null
  /// leaves its place empty.
  final RawGlassMenuSubmenuHeaderBuilder? submenuHeaderBuilder,

  /// Builds what stands between two groups of rows; null leaves it empty.
  final RawGlassMenuElementBuilder? separatorBuilder,

  /// Builds the row that stands for a [GlassMenuDeferred] that loads, whose
  /// text is [MenuPlaced.title]; null leaves it empty.
  final RawGlassMenuElementBuilder? loadingBuilder,

  /// Builds what marks the row under a finger, the keys or the pointer, under
  /// the rows; null marks none, for rows that do it themselves by
  /// [RawGlassMenuRowDetails.highlighted].
  final RawGlassMenuHighlightBuilder? highlightBuilder,

  /// Builds the scroll indicator of a card with no room for all of its rows,
  /// around them; null shows none.
  final RawGlassMenuScrollbarBuilder? scrollbarBuilder,

  /// Where the entries stand and how large the menu is.
  final GlassMenuLayoutDelegate layout = const GlassMenuRowsLayout(),

  /// The springs and the hold the menu moves on in place of the measured ones.
  final GlassMenuMotionStyle? motion,

  /// What the texts of the rows and the headers inherit, grown with the text
  /// size; null for the body of the theme in its label color.
  final TextStyle? textStyle,

  /// Wraps all that the menu shows on the overlay, for what its parts inherit
  /// there; null adds nothing.
  final RawGlassMenuLayerBuilder? layerBuilder,

  /// Builds the glass of a glass control while the menu grows out of it and
  /// closes into it, such as a `GlassSurface.live` of the frames it is given;
  /// null draws none, and the glass goes at once.
  final RawGlassMenuSourceGlassBuilder? sourceGlassBuilder,

  /// Whether [backgroundBuilder] draws the glass the control is made of, which
  /// then turns into the menu: its frames come in the control's tint and are
  /// whole from the first one. A background of any other kind comes as the
  /// control goes.
  final bool sharesGlass = false,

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

  /// What the menu grows out of, in the coordinates of the overlay it is
  /// given, when that is not the control, as `GlassMenuAnchor.sourceOf`.
  final MenuSource? Function(RenderBox overlay)? sourceOf,

  /// A picture of what [sourceOf] grows the menu out of, which the menu's
  /// shape carries as it grows out of it; null draws the control live.
  ///
  /// Needs a [sourceOf].
  final Widget? sourceLook,

  /// What the open menu holds in place of the control, as
  /// `GlassMenuAnchor.heldSource`; null holds the control.
  final MotionSource? heldSource,

  /// Whether the control scales under a finger; false when something around
  /// it already does.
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
        'A RawGlassMenuAnchor needs a child, the button that opens it, or a '
        'builder that makes one.',
      ),
      assert(
        sourceLook == null || sourceOf != null,
        'A sourceLook draws what sourceOf grows the menu out of.',
      );

  @override
  State<RawGlassMenuAnchor> createState() => _RawGlassMenuAnchorState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IterableProperty<GlassMenuEntry>('menuChildren', menuChildren))
      ..add(DiagnosticsProperty<GlassMenuLayoutDelegate>('layout', layout))
      ..add(
        DiagnosticsProperty<GlassMenuMotionStyle>(
          'motion',
          motion,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<TextStyle>(
          'textStyle',
          textStyle,
          defaultValue: null,
        ),
      )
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
      ..add(
        FlagProperty('sharesGlass', value: sharesGlass, ifTrue: 'shares glass'),
      )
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

/// What the control of a [RawGlassMenuAnchor] tells of its glass: its
/// description, the glass it tells it of, and whether it is bare, with no glass
/// of its own, so that the menu draws it whole.
typedef _MenuControl = ({
  GlassSourceDescription? description,
  Element? glass,
  bool bare,
});

class _RawGlassMenuAnchorState() extends _MenuHost<RawGlassMenuAnchor> {
  final _ownController = GlassMenuController();

  // The scope the control describes its glass under ([_glass]). The whole
  // control is hidden through the host's leased source.
  final _body = MotionSource(debugLabel: 'GlassMenuAnchor');

  // The control on a layer of its own, which the menu draws in its place.
  final _control = GlobalKey(debugLabel: 'GlassMenuAnchor');

  // What the control tells of its glass, which it tells as it builds: read when
  // the menu prepares, and again after each build while the menu shows.
  _MenuControl _told = (description: null, glass: null, bare: false);
  VoidCallback? _cancelTold;

  // What the menu draws live in the control's place, found once the menu
  // first draws it.
  Element? _drawn;
  bool _sought = false;

  @override
  List<GlassMenuEntry> get _entries => widget.menuChildren;

  @override
  GlassMenuOrder get _order => widget.menuOrder;

  @override
  GlassMenuSelection<Object?>? get _selection => widget.selection;

  @override
  GlassMenuController get _controller => widget.controller ?? _ownController;

  @override
  bool get _enabled => widget.enabled;

  @override
  String? get _semanticLabel =>
      widget.semanticLabel ?? _told.description?.semanticLabel;

  @override
  Widget? get _sourceLook => widget.sourceLook;

  @override
  Color? get _sourceTint => _told.description?.tint;

  @override
  bool get _drawsSourceWhole => _told.bare;

  @override
  bool get _sharesGlass => widget.sharesGlass;

  @override
  RawGlassMenuSourceGlassBuilder? get _sourceGlassBuilder =>
      widget.sourceGlassBuilder;

  @override
  RawGlassMenuLayerBuilder? get _layerBuilder => widget.layerBuilder;

  @override
  final MotionSource _source = MotionSource();

  @override
  MotionSource get _heldSource => widget.heldSource ?? _source;

  @override
  MenuMotion _prepare({double? at}) {
    if (!(_motion?.isPresented ?? false)) _describe();
    return super._prepare(at: at);
  }

  @override
  bool _opens() =>
      super._opens() && (_motion?.layout.elements.isNotEmpty ?? false);

  // The first GlassSource in the control, and whether no glass lies in the
  // control: read, never written, so the build stays the control's own.
  void _describe() {
    final control = _control.currentContext as Element?;
    final body = control == null
        ? null
        : elementBelow(control, (at) => at.widget is GlassSource);
    _told = (
      description: (body?.widget as GlassSource?)?.description,
      glass: body,
      bare:
          control != null &&
          widget.sourceOf == null &&
          elementBelow(control, DrawnGlass.isAt) == null,
    );
    _drawn = null;
    _sought = false;
  }

  // The control builds, or is about to: the open menu wears what it tells from
  // the next frame on, as the anchor may not build from its child's build.
  void _describeAgain() {
    final motion = _motion;
    if (motion == null || !motion.isPresented || _cancelTold != null) return;
    _cancelTold = motion.clock.schedule(motion.clock.now, (_) {
      _cancelTold = null;
      if (!mounted) return;
      final old = _told;
      _describe();
      if (_told.description?.tint != old.description?.tint ||
          _told.description?.semanticLabel != old.description?.semanticLabel ||
          _told.bare != old.bare) {
        setState(() {});
      }
    });
  }

  @override
  void initState() {
    super.initState();
    hearDescribed(_body, _describeAgain);
  }

  @override
  void dispose() {
    _cancelTold?.call();
    super.dispose();
  }

  @override
  RenderBox? _sourceContent() {
    var box = _drawn?.renderObject;
    if (!_sought || (_drawn != null && !(box?.attached ?? false))) {
      _sought = true;
      _drawn = _findContent();
      box = _drawn?.renderObject;
    }
    return box is RenderBox && box.attached && box.hasSize ? box : null;
  }

  // A control without glass is drawn whole; the content of a glass control
  // rides the menu's glass, and glass drawn twice would show, so a control
  // with glass that marks no content is not drawn.
  Element? _findContent() {
    final control = _control.currentContext as Element?;
    if (control == null || widget.sourceLook != null) return null;
    if (_told.bare) return control;
    final body = elementBelow(control, (at) => at.widget is GlassSource);
    return body == null
        ? null
        : elementBelow(body, (at) => at.widget is GlassSourceContent);
  }

  @override
  Matrix4 _contentTo(RenderBox overlay, RenderBox content) =>
      transformBetween(
        context.findRenderObject()!,
        overlay,
      )..multiply(
        transformBetween(content, _control.currentContext!.findRenderObject()),
      );

  @override
  MenuSource? _sourceAgain(RenderBox overlay) => widget.sourceOf?.call(overlay);

  @override
  MenuSource _sourceIn(RenderBox overlay, Rect box) {
    final given = widget.sourceOf?.call(overlay);
    if (given != null) return given;
    final described = _told.description;
    final shape = described?.shape ?? LiquidShape.capsule;
    // A page on its way may draw the control at another size than it lies at.
    final size = (context.findRenderObject()! as RenderBox).size;
    final scale = size.width <= 0 ? 1.0 : box.width / size.width;
    final glass =
        (described == null ? null : _glassInControl) ?? Offset.zero & size;
    return MenuSource(
      Rect.fromLTWH(
        box.left + glass.left * scale,
        box.top + glass.top * scale,
        glass.width * scale,
        glass.height * scale,
      ),
      radius: shape == LiquidShape.capsule
          ? null
          : glassCornerRadii(shape, glass.size).topLeft.x * scale,
      laidOutSize: glass.size,
    );
  }

  // Where the control's glass is laid out in the control: without the press the
  // menu gives the control, which the menu draws itself as it grows out of the
  // glass.
  Rect? get _glassInControl {
    final control = _control.currentContext?.findRenderObject();
    final glass = _told.glass?.renderObject;
    if (control is! RenderBox ||
        glass is! RenderBox ||
        !glass.attached ||
        !glass.hasSize) {
      return null;
    }
    return MatrixUtils.transformRect(
      transformBetween(glass, control),
      Offset.zero & glass.size,
    );
  }

  @override
  void _reportShowing(bool showing) =>
      tellApp(() => (showing ? widget.onOpen : widget.onClose)?.call());

  @override
  MenuMotion _createMotion(
    MenuSource source,
    Size bounds,
    EdgeInsets padding,
  ) => MenuMotionInternal.create(
    tuning: _said.motion.tuning(context: false),
    source: source,
    layout: _content.root,
    bounds: bounds,
    padding: padding,
    metrics: _content.layout.metrics,
    onEvent: _raised.add,
    clock: MotionClockScope.of(context),
  );

  @override
  void _relayout(
    MenuMotion motion,
    MenuSource source,
    Size bounds,
    EdgeInsets padding,
  ) => motion.relayout(
    source: source,
    bounds: bounds,
    padding: padding,
    metrics: _content.layout.metrics,
  );

  @override
  void _moveWithRoom(
    MenuMotion motion,
    MenuSource source,
    Size bounds,
    EdgeInsets padding,
  ) => motion.roomChanged(
    motion.clock.now,
    source: source,
    bounds: bounds,
    padding: padding,
  );

  @override
  void didUpdateWidget(RawGlassMenuAnchor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controlled(oldWidget.controller ?? _ownController);
  }

  // Watches the control's touch at its stamps, however the arena decides.
  late final _watch = FollowInteraction(
    _FollowedTouch(
      onDown: _sourceDown,
      onMove: _sourceMove,
      onUp: _sourceReleased,
      onCancel: _sourceCancel,
    ),
    role: InteractionRole.observer,
  );

  // Until the hold opens the menu the control's claims do not hold the
  // touch, so its release still taps. A finger that leaves the source's
  // reach before the hold never opens the menu by holding.
  late Interaction _hold = _holdFor(_holdDuration);
  double _holdDuration = MenuMotion.holdDuration;
  LargeContentPress? _largeContent;

  Interaction _holdFor(double duration) => _SourceHold(
    this,
    duration: duration,
    allowableMovement: TravelLimit.reach,
    onStart: (t) {
      if (_held case final held?) _openByHold(held, t);
    },
    onFail: (_) => _largeContent?.dropsMenu(),
  ).sequenced(_port.forward);

  // The hold takes the delay of the motion it is built with; a touch held as
  // the delay changes keeps the hold it went down on.
  void _holdBy(GlassMenuMotionStyle? motion) {
    final duration = LargeContentScope.holdOf(
      context,
      motion.tuning(context: false).holdDuration,
    );
    if (_held != null) return;
    _largeContent = LargeContentScope.pressOf(context);
    if (duration == _holdDuration) return;
    _holdDuration = duration;
    _hold = _holdFor(duration);
  }

  // A touch on the source while the menu waits to open after a tap is the
  // menu's early touch: its hold opens nothing, but hands it on to the menu
  // that has opened by then.
  void _sourceDown(int pointer, double t, Offset global) {
    if (!widget.enabled || _pointer != null || _isOpen) return;
    MenuFusion.warmUp();
    _pageGoes = _portal.watchPage();
    _prepare();
    _pointerDown(pointer, t, global);
    _held = pointer;
    _largeContent?.holdsMenu(pointer, after: _holdDuration);
  }

  // The source's own control runs its action on its tap; an action that
  // opens the menu opens it after UIKit's tap delay from the release.
  void _sourceReleased(int pointer, double t, Offset global) {
    _tapAt = t;
    scheduleMicrotask(() => _tapAt = null);
    _sourceUp(pointer, t, global);
  }

  late final _keys = _MenuKey(this);

  // Read through the steps, so the press follows the motion's frames once
  // there is one. A menu that draws the source gives it the press there.
  Matrix4 _pressTransform() {
    final motion = _steps?.value;
    if (motion == null || !widget.scalesOnTouch) return Matrix4.identity();
    final s = motion.isPresented && motion.drawsSource
        ? 1.0
        : motion.pressScale;
    return Matrix4.diagonal3Values(s, s, 1);
  }

  @override
  Widget build(BuildContext context) {
    _say(
      parts: MenuParts(
        row: widget.rowBuilder,
        background: widget.backgroundBuilder,
        header: widget.headerBuilder,
        submenuHeader: widget.submenuHeaderBuilder,
        separator: widget.separatorBuilder,
        loading: widget.loadingBuilder,
        highlight: widget.highlightBuilder,
        scrollbar: widget.scrollbarBuilder,
        textStyle: _textStyle(widget.textStyle),
      ),
      layout: widget.layout,
      motion: widget.motion,
    );
    _holdBy(widget.motion);
    _describeAgain();
    final enabled = widget.enabled;
    final control =
        widget.builder?.call(context, _controller, widget.child) ??
        widget.child!;
    return ScopeCommands(
      shortcuts: menuShortcuts(widget.menuChildren),
      actions: {MenuItemIntent: _keys},
      child: _host(
        MenuControlSemantics(
          read: MenuControlRead.of(context, widget.controller),
          child: InputRegion(
            interactions: [_watch, _hold],
            enabled: enabled,
            reach: glassButtonReach,
            // The control leaves the screen while the presentation holds
            // the source, and the menu draws it live from its own layer. The
            // source is where the control is laid out, without the press
            // the menu gives it, which moves the control in a layer of its
            // own: the page around it stays as it was painted.
            child: MotionSourceBox(
              source: _source,
              child: MotionDriven(
                template: () => RepaintBoundary(
                  child: Transform(
                    transform: _pressTransform(),
                    alignment: Alignment.center,
                  ),
                ),
                child: RepaintBoundary(
                  key: _control,
                  child: GlassSourceScope(source: _body, child: control),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class const _Shown() implements ValueListenable<bool> {
  @override
  bool get value => true;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
