part of 'bar.dart';

/// One item's input: a press that lifts its capsule under the finger and
/// calls the item, or, for an item with a menu, the lift alone (the menu's
/// source takes the touch) and the keys that open the menu.
final class _ItemInput(final _Bar bar, final Object id) {
  /// What a tap, Space or Enter calls; for an item with a menu, null opens
  /// the menu.
  VoidCallback? onPressed;

  /// Opens the item's menu from the keyboard and assistive technology.
  final menu = GlassMenuController();

  /// Drives the item's island: a touch on the item lifts its capsule's body.
  final island = GlassIslandController();

  late final List<Interaction> press = [
    PressInteraction(onTap: (_) => onPressed?.call()),
    FollowInteraction(island.press),
  ];

  late final List<Interaction> menuSource = [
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
    if (controller == null || !identical(zones, _zones)) detach();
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

  /// Stops writing the item's states: the bar no longer builds it, or its
  /// zones go.
  void detach() {
    _zone?.removeListener(_write);
    _zone = null;
    _zones = null;
    _states = null;
    _highlighted = false;
  }

  void _write() {
    final controller = _states;
    if (controller == null) return;
    final states = {
      for (final state in _zone?.value ?? const <WidgetState>{})
        if (state != WidgetState.disabled && state != WidgetState.selected)
          state,
      if (_highlighted) WidgetState.pressed,
      if (!_enabled) WidgetState.disabled,
      if (_selected) WidgetState.selected,
    };
    if (!setEquals(controller.value, states)) controller.value = states;
  }
}
