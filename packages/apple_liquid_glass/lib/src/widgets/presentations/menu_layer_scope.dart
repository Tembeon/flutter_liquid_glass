import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_motion.dart'
    show MenuMotionInternal;
import 'package:apple_liquid_glass/src/widgets/presentations/menu_content.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A card that goes back into its row beside the open one.
@internal
typedef MenuLeavingCard = ({
  Object identity,
  MenuLayout layout,
  Set<int> hidden,
});

/// What an open menu's layer builds its tree from; it builds only when this
/// changes.
@internal
@immutable
class const MenuLayerStructure({
  /// The layout of each card, the root first.
  required final List<MenuLayout> layouts,

  /// The rows each card hides under the submenu cards grown out of it.
  required final List<Set<int>> hidden,

  /// The cards still going back into their rows beside the open one
  /// ([MenuMotionInternal.leavingCards]), what each is laid out as and the rows
  /// it hides itself.
  required final List<MenuLeavingCard> leaving,

  /// Whether the menu is open.
  required final bool open,

  /// Whether each card is taller than it shows and scrolls.
  required final List<bool> scrolls,

  /// The card whose rows take the keys, the mouse and the highlight.
  required final int top,

  /// The body text size of the setting the rows draw at.
  required final double bodySize,

  /// Whether the rows are laid out right to left.
  required final bool rtl,
}) {
  /// Creates the structure of cards laid out as [layouts].
  this;

  /// Target [index] of the [top] card, or null past its targets.
  MenuTarget? targetAt(int index) {
    final targets = layouts[top].targets;
    return index >= 0 && index < targets.length ? targets[index] : null;
  }

  @override
  bool operator ==(Object other) {
    if (other is! MenuLayerStructure ||
        other.open != open ||
        other.top != top ||
        other.bodySize != bodySize ||
        other.rtl != rtl ||
        other.layouts.length != layouts.length ||
        other.leaving.length != leaving.length) {
      return false;
    }
    for (final (i, card) in leaving.indexed) {
      final was = other.leaving[i];
      if (!identical(was.identity, card.identity) ||
          !identical(was.layout, card.layout) ||
          !setEquals(was.hidden, card.hidden)) {
        return false;
      }
    }
    for (var i = 0; i < layouts.length; i++) {
      if (!identical(other.layouts[i], layouts[i]) ||
          !setEquals(other.hidden[i], hidden[i]) ||
          other.scrolls[i] != scrolls[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(open, top, bodySize, rtl, layouts.length);
}

/// The open menu's layer as its parts see it: the motion and its frames,
/// what the layer built last, and the commands it gives the motion.
@internal
abstract interface class MenuLayerScope() {
  /// The layer's context.
  BuildContext get context;

  /// Whether the layer is in the tree.
  bool get mounted;

  /// The menu's motion.
  MenuMotion get motion;

  /// The motion's frames, one per step.
  MotionSelection<MenuMotion> get frames;

  /// The structure the layer built last.
  MenuLayerStructure get built;

  /// The menu's entries laid out.
  MenuContent get content;

  /// Whether the rows the zones stand for are the top card's now.
  bool get current;

  /// The focus node of the open menu layer.
  FocusNode get menuFocus;

  /// Advances the motion to [at], now when null, and runs [command] on it.
  void command(
    void Function(MenuMotion motion, double t) command, {
    double? at,
  });
}
