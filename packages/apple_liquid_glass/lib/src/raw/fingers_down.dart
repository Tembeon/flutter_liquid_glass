import 'package:apple_liquid_glass/motion/input.dart';

/// Knows the fingers that are down among those [lands] accepts; it takes none
/// of them.
///
/// A control asks it whether any is still there: one that lifts beside another
/// ends nothing.
final class FingersDown({
  /// Whether a finger that comes down is one of them; every one by default.
  final bool Function(PointerDownInput down)? lands,

  /// Whether two fingers that pan on a trackpad are one too.
  final bool trackpadPans = false,
}) extends Interaction {
  /// Knows the fingers of its region or capture.
  this : super(role: InteractionRole.observer);

  final _down = <int>{};

  /// Whether a finger is down.
  bool get any => _down.isNotEmpty;

  @override
  Set<InputKind> get takes => {
    InputKind.pointer,
    if (trackpadPans) InputKind.trackpadPan,
  };

  @override
  bool accepts(PointerDownInput down) =>
      super.accepts(down) && (lands?.call(down) ?? true);

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput(:final pointer) when accepts(input):
        _down.add(pointer);
      case PointerUpInput(:final pointer) || PointerCancelInput(:final pointer):
        _down.remove(pointer);
      default:
    }
    return InteractionUpdate.none;
  }
}
