import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_motion.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_layer_scope.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The scrolling of an open menu's cards, the root list and each submenu
/// card taller than the menu: their offsets, which the motion hears, the rows
/// the keys reveal, and the lock while another card covers one.
///
/// A drag on a list scrolls it: the rows and the motion only hear a touch
/// until the scroll view takes it. A submenu card's header stands still over
/// its rows.
@internal
class MenuLayerScroll(final MenuLayerScope _layer) {
  /// Creates the scrolling of the cards of the layer it is given.
  this;

  // One for each card, by its identity.
  final _controllers = <Object, ScrollController>{};
  final _moved = ValueNotifier<int>(0);

  /// Notifies once the motion has heard a new offset.
  Listenable get scrolls => _moved;

  ScrollController _of(int card) {
    final identity = _layer.motion.cardIdentity(card);
    return _controllers.putIfAbsent(identity, () {
      final controller = ScrollController();
      controller.addListener(() {
        if (!controller.hasClients) return;
        _layer.motion.scrollCard(identity, controller.offset);
        _moved.value++;
      });
      return controller;
    });
  }

  /// Scrolls target [index] of the top card into view when the keys move
  /// to it below or above the visible part.
  void reveal(int index) {
    final built = _layer.built;
    final motion = _layer.motion;
    final target = built.targetAt(index);
    if (target == null || target.kind == MenuTargetKind.back) return;
    final controller = _controllers[motion.cardIdentity(built.top)];
    if (controller == null || !controller.hasClients) return;
    final header = motion.cardHeader(built.top);
    final visible = motion.cardHeight(built.top) - header;
    final offset = controller.offset;
    final top = target.rect.top - header;
    final bottom = target.rect.bottom - header;
    if (top < offset) {
      controller.jumpTo(top);
    } else if (bottom > offset + visible) {
      controller.jumpTo(bottom - visible);
    }
  }

  /// The menu now has [cards] cards, the last of which scrolls: a scroll under
  /// way in one it covers stops where it is, and those gone let go of theirs.
  void cover(int cards) {
    final motion = _layer.motion;
    final open = [for (var i = 0; i < cards; i++) motion.cardIdentity(i)];
    _controllers.removeWhere((identity, controller) {
      final gone = !open.contains(identity);
      if (gone) controller.dispose();
      return gone;
    });
    for (final identity in open.take(cards - 1)) {
      final controller = _controllers[identity];
      if (controller == null || !controller.hasClients) continue;
      final position = controller.position as ScrollPositionWithSingleContext;
      if (position.isScrollingNotifier.value) position.goIdle();
    }
  }

  /// The [content] of card [card] in a scroll view in [style], which takes no
  /// scrolling while another card covers it.
  Widget body(int card, Widget content, GlassMenuStyle style) {
    final controller = _of(card);
    final covered = card < _layer.built.layouts.length - 1;
    return RawScrollbar(
      key: ObjectKey(controller),
      controller: controller,
      thumbColor: style.secondaryColor,
      thickness: MenuLook.scrollThickness,
      radius: const Radius.circular(MenuLook.scrollThickness / 2),
      mainAxisMargin: _layer.motion.cornerRadius / 2,
      crossAxisMargin: MenuLook.scrollInset,
      child: CustomScrollView(
        controller: controller,
        physics: covered ? const NeverScrollableScrollPhysics() : null,
        slivers: [SliverToBoxAdapter(child: content)],
      ),
    );
  }

  /// Releases the scroll controllers.
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _moved.dispose();
  }
}
