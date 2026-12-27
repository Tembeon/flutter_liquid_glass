part of 'input_zones.dart';

// A sliding host moves the touch off a zone as the finger leaves it, so its
// hit test is the one test of inside: a zone's interactions hold the finger
// for as long as they hear it.
const _whileHeard = PressReach(holdMargin: double.infinity);

class const _Zone<T extends Object>({
  required final _InputZonesState<T> host,
  required final InputZone<T> zone,
  required final int order,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Zone<T>> createState() => _ZoneState<T>();
}

/// One zone's session, focus node, hit target and semantics anchor.
///
/// The zone keeps none of its states. They live in the host's
/// [InputZonesController], by zone id, and the zone writes them through its
/// host.
class _ZoneState<T extends Object>()
    extends State<_Zone<T>>
    with ControlFocus<_Zone<T>> {
  late final _ZoneTarget<T> target = _ZoneTarget<T>(this);
  _RenderZoneAnchor<T>? _anchor;
  Offset _origin = Offset.zero;
  Size _size = Size.zero;

  // Where the zone lay as each touch it hears landed on it.
  final _landed = <int, Offset>{};

  // Whether the zone was live when the frames last changed.
  bool _described = false;

  InputZone<T> get zone => widget.zone;

  @override
  FocusNode? get givenFocusNode => zone.focusNode;

  @override
  FocusNode createFocusNode() => FocusNode(debugLabel: 'InputZone $id');

  T get id => zone.id;

  _InputZonesState<T> get host => widget.host;

  InputZonesController<T> get _controller => host.controller;

  InputZoneFrame? get frame => host._frameOf(id);

  /// Whether the zone is there for input and accessibility now.
  bool get live => frame?.live ?? false;

  /// Whether the zone takes input now.
  bool get takesInput => zone.enabled && live;

  MouseCursor get cursor =>
      target.cursor(zone.mouseCursor, _controller._statesOf(id));

  @override
  void initState() {
    super.initState();
    host._zones[id] = this;
    _syncNode();
    // A node that comes with its focus has no change of it to tell.
    if (focusNode.hasFocus) _showFocus(true);
    _awaitsFocus = zone.autofocus && zone.focusable && zone.enabled && !live;
  }

  @override
  void didUpdateWidget(_Zone<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    target.update(
      interactions: zone.interactions,
      enabled: zone.enabled,
      adjustRange: zone.adjustRange,
    );
    _syncNode();
    _anchor?.zoneGiven();
  }

  @override
  void focusNodeChanged(FocusNode last) {
    _syncNode();
    _showFocus(focusNode.hasFocus);
  }

  @override
  void dispose() {
    target.dispose();
    if (identical(host._zones[id], this)) host._zones.remove(id);
    _controller._forget(host, id);
    if (target.hasFocus) _controller._focus(host, id, focused: false);
    super.dispose();
  }

  // Whether the zone may take focus, as of the last time its frame could
  // be read: the semantics are described inside a layout, where it cannot.
  bool _focusable = false;

  bool get _takesFocus => zone.focusable && takesInput && !host._leaving;

  void _syncNode() {
    _focusable = _takesFocus;
    focusNode.canRequestFocus = _focusable;
    focusNode.skipTraversal = target.skipsTraversal;
    if (_awaitsFocus && _focusable) {
      _awaitsFocus = false;
      final focused = FocusManager.instance.primaryFocus;
      if (focusNode.ancestors.contains(focused)) focusNode.requestFocus();
    }
  }

  // Whether the zone appeared before it could take the focus it asks for,
  // as one that fades in with its presentation does: it takes it once it
  // shows, unless something beside it has taken it since.
  bool _awaitsFocus = false;

  void _publish() {
    host._write(zone, inputStates: target.inputStates, notify: true);
    _anchor?.cursorChanged();
  }

  // Whether the next focus is the one the zone takes as it appears.
  late bool _autofocuses = zone.autofocus;

  void _showFocus(bool focused) {
    target.hasFocus = focused;
    _controller._focus(host, id, focused: focused);
  }

  void _focusChanged(bool focused) {
    _showFocus(focused);
    if (focused) {
      host._lastFocused = id;
      if (!_autofocuses && KeyboardUse.inUse) host._reveal(this);
    }
    _autofocuses = false;
    _anchor?.markNeedsSemanticsUpdate();
  }

  /// [input], given in the host's coordinates, in the zone's: the origin is
  /// its rect's top left at this input, or for the rest of a touch where that
  /// was as it landed, so a drag may move its own zone, as it may its region.
  InteractionInput _local(InteractionInput input) {
    if (frame case final frame?) {
      _origin = frame.rect.topLeft;
      _size = frame.rect.size;
    }
    if (input is PointerDownInput) {
      _landed
        ..removeWhere((pointer, _) => !host._line.follows(pointer))
        ..[input.pointer] = _origin;
    }
    final landed = input is TouchInput ? _landed[input.pointer] : null;
    final local = input.shifted(-(landed ?? _origin));
    return switch (local) {
      PointerDownInput() => local.copyWith(
        regionSize: _size,
        reach: host.widget.slides ? _whileHeard : zone.reach,
      ),
      PointerMoveInput() => local.copyWith(
        regionBox: _nowIn(local.regionBox),
      ),
      PointerUpInput() => local.copyWith(
        regionBox: _nowIn(local.regionBox),
      ),
      _ => local,
    };
  }

  // The zone's box now in the coordinates of [hostBox], the host's.
  Rect _nowIn(Rect hostBox) => (hostBox.topLeft + _origin) & _size;

  /// The zone's hit rectangle now, in the host's coordinates.
  Rect get bounds {
    final frame = this.frame;
    if (frame == null) return Rect.zero;
    return zone.reach.hitRect(frame.rect);
  }

  // The widgets that give the zone its keys and its focus, and what they are
  // made from. The host builds with every build of its control, a calendar its
  // 31 days with each of its page's, and none of this changes with it: what
  // does, the zone's box hears ([_RenderZoneAnchor.zoneGiven]).
  (_ZoneMade, Widget)? _built;

  @override
  Widget build(BuildContext context) {
    if (!zone.focusable) return _ZoneAnchor<T>(state: this);
    final made = (
      // One map as long as the zone takes the same input, by which its keys go
      // too.
      actions: target.actions,
      direction: Directionality.maybeOf(context) ?? TextDirection.ltr,
      order: widget.order,
      node: focusNode,
      autofocus: zone.autofocus,
      types: host.widget.onType != null,
      navigation: target.navigation,
    );
    if (_built case (final last, final built) when last == made) return built;
    final built = _build(made);
    _built = (made, built);
    return built;
  }

  Widget _build(_ZoneMade made) {
    final own = target.shortcuts(made.direction);
    return Actions(
      actions: made.actions,
      child: Shortcuts(
        includeSemantics: false,
        // The zone's own keys win over the arrows that move between zones.
        shortcuts: own.isEmpty ? _zoneMoves : {..._zoneMoves, ...own},
        child: FocusTraversalOrder(
          order: NumericFocusOrder(made.order.toDouble()),
          child: Focus(
            focusNode: made.node,
            autofocus: made.autofocus,
            includeSemantics: false,
            onFocusChange: _focusChanged,
            onKeyEvent: made.types ? _typed : null,
            child: _ZoneAnchor<T>(state: this),
          ),
        ),
      ),
    );
  }
}

/// What the widgets of a zone are made from.
typedef _ZoneMade = ({
  Map<Type, Action<Intent>> actions,
  TextDirection direction,
  int order,
  FocusNode node,
  bool autofocus,
  bool types,
  NavigationMode? navigation,
});
