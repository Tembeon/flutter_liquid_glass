part of 'bar.dart';

/// One item's input: a press that lifts its capsule under the finger and
/// calls the item, or, for an item with a menu, the lift alone (the menu's
/// source takes the touch) and the keys that open the menu.
final class _ItemInput(final Object id, {required final MotionClock _clock}) {
  /// What a tap, Space or Enter calls; for an item with a menu, null opens
  /// the menu.
  VoidCallback? onPressed;

  /// Opens the item's menu from the keyboard and assistive technology.
  final menu = GlassMenuController();

  /// Which page the menu opens from, one after another: a touch that was about
  /// to open it stays behind with the last one ([_Bar.dropMenus]).
  int menuPlace = 0;

  /// Drives the item's island: a touch on the item lifts its capsule's body.
  final island = GlassIslandController();

  /// Dims the item's glyph under a finger.
  late final _label = PressedLabelMotion.barItem(clock: _clock);

  /// How far the item's glyph has dimmed, 0 to 1.
  late final MotionSelection<double> dim = _label.select((m) => m.dim);

  /// The item is pressed at [t], or no longer.
  void highlightGlyph(double t, {required bool highlighted}) =>
      _label.press(t, pressed: highlighted);

  /// Brings up the large content of the item, and of those the finger slides on
  /// to, on the stage of the band that shows the item.
  final largeContent = LargeContentPress<Object>();

  /// What a disabled item hears, whose zone takes no touch: the same.
  late final List<Interaction> disabledPress = [_disabledContent];
  final _disabledContent = LargeContentPress<Object>();

  /// Shows the item's large content on [stage].
  void showLargeContentOn(LargeContentStage<Object> stage) {
    largeContent.stage = stage;
    _disabledContent.stage = stage;
  }

  /// Shows it on [stage] no more.
  void leaveLargeContent(LargeContentStage<Object> stage) {
    for (final press in [largeContent, _disabledContent]) {
      if (identical(press.stage, stage)) press.stage = null;
    }
  }

  late final List<Interaction> press = [
    largeContent,
    PressInteraction(
      onHighlightChanged: highlightGlyph,
      onTap: (_) => onPressed?.call(),
    ),
    FollowInteraction(island.press),
  ];

  late final List<Interaction> menuSource = [
    largeContent,
    CommandInteraction(onActivate: (_) => (onPressed ?? menu.open)()),
    FollowInteraction(island.press),
  ];

  // The item's statesController, and what it hears: the states of the
  // item's zone in [_zones], its overflow row's highlight, and what the item
  // says.
  WidgetStatesController? _states;
  InputZonesController<Object>? _zones;
  ValueListenable<Set<WidgetState>>? _zone;
  var _enabled = true;
  var _selected = false;
  var _highlighted = false;

  /// Writes the item's states into [controller] as its zone in [zones]
  /// changes, and as it is [enabled] and [selected] now.
  void follow(
    WidgetStatesController? controller,
    InputZonesController<Object> zones, {
    required bool enabled,
    required bool selected,
  }) {
    if (controller == null || !identical(zones, _zones)) _stopStates();
    if (controller != null && _zone == null) {
      _zones = zones;
      _zone = zones.states(id)..addListener(_write);
    }
    _states = controller;
    _enabled = enabled;
    _selected = selected;
    _write();
  }

  /// The item's row in the overflow menu gains or loses the highlight.
  void highlight(bool highlighted) {
    _highlighted = highlighted;
    _write();
  }

  // The view that shows the item's zoom source at its capsule, and those of the
  // pages that had the item before, each while what zoomed out of it there
  // still goes back.
  _CapsuleSource? _zoom;
  final List<_CapsuleSource> _outgoing = [];

  /// Shows [source], which [page] gives the item, where [bar] draws the item's
  /// capsule ([GlassBarButton.zoomSource]), or no source for null.
  ///
  /// A source belongs to the page that gives it: once another page has the
  /// item, the bar draws its capsule again, and what still zooms back into it
  /// goes with what the item showed on the page before ([turnZooms]).
  void zoomFrom(_Bar bar, GlassPageBarLink page, MotionSource? source) {
    if (_zoom case final zoom? when !identical(zoom.source, source)) {
      _zoom = null;
      if (zoom.source.isHidden && !identical(zoom.page, page)) {
        _outgoing.add(zoom..goOut());
      } else {
        zoom.leave();
      }
    }
    if (source == null) return;
    final zoom = _zoom ??=
        _outgoing.where((zoom) => identical(zoom.source, source)).firstOrNull ??
        _CapsuleSource(bar, this, page, source: source);
    _outgoing.remove(zoom);
    zoom
      ..page = page
      ..join();
  }

  /// Whether a page or sheet zoomed out of the item draws its capsule.
  bool get zoomHeld => switch (_zoom) {
    final zoom? => zoom.source.isHidden && !zoom.goesOut,
    null => false,
  };

  /// The capsule what zooms back into the item from the page before goes in
  /// ([_CapsuleSource.from]), or null where the item takes it along.
  BarCapsuleFrame? get zoomsFrom => (_outgoing.lastOrNull ?? _zoom)?.from;

  /// The bar is about to change: what has faded out in its capsule by now stays
  /// so, wherever the item goes next.
  void settleZooms() {
    for (final zoom in [?_zoom, ..._outgoing]) {
      zoom.settle();
    }
  }

  /// The frame's layout is over: what zooms back into the item from the page
  /// before goes with the bar's change at [time], or at once with none.
  void turnZooms(double? time) {
    for (final zoom in _outgoing) {
      zoom.turn(time);
    }
  }

  void _zoomLeased(_CapsuleSource zoom) {
    if (identical(zoom, _zoom)) {
      zoom.stay();
    } else if (zoom.source.shown == 1) {
      _outgoing.remove(zoom);
      zoom.leave();
    }
  }

  void _leaveZooms() {
    for (final zoom in [?_zoom, ..._outgoing]) {
      zoom.leave();
    }
    _zoom = null;
    _outgoing.clear();
  }

  /// Stops writing the item's states and showing its zoom source: the bar
  /// no longer builds it, or its zones go. One that [leaves] the screen takes
  /// what its input showed with it; another bar may show it on.
  void detach({bool leaves = true}) {
    if (_states case final states? when leaves) {
      ControlStates.release(states, shown: states.value);
    }
    _stopStates();
    _leaveZooms();
  }

  void _stopStates() {
    _zone?.removeListener(_write);
    _zone = null;
    _zones = null;
    _states = null;
    _highlighted = false;
  }

  // A change a build brings is told once the frame is over, as what listens on
  // the controller may be a widget that cannot build in it.
  void _write() {
    if (_states case final states? when !setEquals(states.value, _next)) {
      tellApp(() {
        if (identical(states, _states)) states.value = _next;
      });
    }
  }

  // What the item shows, with the states of the app's own on its controller.
  Set<WidgetState> get _next => {
    for (final state in _states!.value)
      if (!_ownStates.contains(state)) state,
    ..._itemStates(
      _zone?.value ?? const {},
      enabled: _enabled,
      selected: _selected,
      highlighted: _highlighted,
    ),
  };

  static const _ownStates = {
    WidgetState.pressed,
    WidgetState.hovered,
    WidgetState.focused,
    WidgetState.dragged,
    WidgetState.disabled,
    WidgetState.selected,
  };
}

// An item's states: what its zone hears but disabled and selected, pressed
// while its overflow row is [highlighted], and disabled and selected as the
// item says.
Set<WidgetState> _itemStates(
  Set<WidgetState> zone, {
  required bool enabled,
  required bool selected,
  bool highlighted = false,
}) => {
  for (final state in zone)
    if (state != WidgetState.disabled && state != WidgetState.selected) state,
  if (highlighted) WidgetState.pressed,
  if (!enabled) WidgetState.disabled,
  if (selected) WidgetState.selected,
};

/// Shows a [GlassBarButton.zoomSource] where its bar draws the button's
/// capsule: a page or sheet zoomed out of the button grows out of the
/// capsule and lands in it, and the bar hides the capsule while the
/// presentation holds the source, which draws the capsule's glass and
/// glyphs in its place.
final class _CapsuleSource(
  final _Bar bar,
  final _ItemInput input,

  /// The page that gives the item the source.
  var GlassPageBarLink page, {
  required super.source,
}) extends MotionSourceView {
  // How much is left of what the item showed on [page] since another page has
  // it; null while none has.
  MotionValue<double>? _left;
  bool _waits = false;

  /// The capsule the item stood in on [page], where the item fades out there
  /// and in where the next page has it: what it showed goes there, with the
  /// first half. Null where the item takes that along.
  BarCapsuleFrame? from;

  /// Whether another page has had the item since a presentation took the
  /// source: the presentation draws the capsule no more.
  bool get goesOut => _left != null;

  /// Another page has the item.
  ///
  /// NEAR: iOS is not captured where a page pops while another still zooms back
  /// into a bar item of it. It goes here as what a title item showed does.
  void goOut() {
    if (goesOut) return;
    _left = MotionValue<double>(1, clock: bar.motion.clock);
    from = bar.motion.capsuleOf(input.id);
    _waits = true;
  }

  /// Goes with the bar's change at [time], or at once with none.
  void turn(double? time) {
    if (!_waits) return;
    _waits = false;
    if (!bar.motion.fadesOut(input.id)) from = null;
    final left = _left!;
    if (time == null) return left.snap(bar.motion.clock.now, 0);
    final spec = bar.motion.spec;
    left.animate(
      time,
      0,
      animation: spec.contentAnimation,
      delay: spec.contentDelay,
    );
  }

  /// Ends the way out in [from]'s capsule once nothing shows there.
  void settle() {
    if (from == null || _waits || _opacity > 0) return;
    from = null;
    _left!.snap(bar.motion.clock.now, 0);
  }

  /// The item is [page]'s, whoever takes the source from here on.
  void stay() {
    _left = null;
    from = null;
    _waits = false;
  }

  double get _opacity {
    final left = _left?.value;
    if (left == null) return page._shownInBars;
    return (from == null ? left : 2 * left - 1).clamp(0.0, 1.0);
  }

  @override
  SourceGeometry? get geometry =>
      bar.capsuleGeometryOf(input.id, opacity: _opacity);

  @override
  void leaseChanged() {
    input._zoomLeased(this);
    bar._heldChanged();
  }
}
