part of 'selector.dart';

/// An item's press: it holds no touch, so the selector's lens drag takes a
/// finger that moves, and a key or a screen reader activates the item.
final class _ItemPress(final VoidCallback onActivate) extends PressInteraction {
  this : super(role: InteractionRole.content);

  @override
  InteractionUpdate handle(InteractionInput input) {
    if (input is ActivateInput) onActivate();
    return super.handle(input);
  }
}

/// What the zone of the item [_key] goes by: its press, and what the menu
/// around the item offers it.
final class _ItemZone(
  final _RawGlassSelectorState _owner,
  final Object _key,
) {
  late final ZoneActions _offers = ZoneActions(
    showsCopy: () => _owner._showsCopy(_key),
  )..addListener(_owner._offered);

  late final List<Interaction> _press = [
    _ItemPress(() => _owner._activate(_key)),
  ];

  List<Interaction> get interactions =>
      _offers.onLongPress == null ? _press : [..._press, _offers.menuKey];

  VoidCallback? get onLongPress => _offers.onLongPress;

  /// The item's own actions after those [around] the selector, or null for
  /// none.
  Map<CustomSemanticsAction, VoidCallback>? actionsAfter(
    Map<CustomSemanticsAction, VoidCallback>? around,
  ) => _offers.actions.isEmpty ? around : {...?around, ..._offers.actions};

  /// [content], a look of the item, whose actions are the zone's.
  Widget around(Widget content) =>
      ZoneActionsScope(zone: _offers, child: content);

  void dispose() => _offers.dispose();
}

/// A selector's touch: the lens follows it from its first event, and it
/// takes the touch from the items once it moves, which holds it against a
/// scroll.
final class _SelectorInput(final _RawGlassSelectorState _owner)
    extends Interaction {
  this : super(role: InteractionRole.control);

  int? _following;
  bool _claimed = false;

  /// Whether a finger is on the selector.
  final ValueNotifier<bool> active = ValueNotifier(false);

  int? get _pointer => _following;
  set _pointer(int? pointer) {
    _following = pointer;
    // A selector removed under the finger hears of the end once it is gone.
    if (_owner.mounted) active.value = pointer != null;
  }

  @override
  bool accepts(PointerDownInput down) =>
      _owner.widget.itemCount > 0 && super.accepts(down);

  @override
  Set<Axis> get dragAxes => {if (_owner._drags) _owner._motion.axis};

  @override
  bool get pressed => _pointer != null;

  @override
  bool get dragged => _pointer != null && _owner._motion.isDragging;

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput() when _pointer == null && accepts(input):
        _pointer = input.pointer;
        _claimed = false;
        _owner._down(input);
      case PointerMoveInput() when input.pointer == _pointer:
        _owner._move(input);
        if (!_claimed) {
          _claimed = true;
          return const InteractionUpdate(verdict: .claimed);
        }
      case PointerUpInput() when input.pointer == _pointer:
        _pointer = null;
        _owner._up(input);
        return const InteractionUpdate(verdict: .recognized);
      case PointerCancelInput() when input.pointer == _pointer:
        _pointer = null;
        _owner._cancel(input.time);
        return const InteractionUpdate(fails: true);
      default:
    }
    return InteractionUpdate.none;
  }
}
