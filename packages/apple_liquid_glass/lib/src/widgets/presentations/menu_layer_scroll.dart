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
      // A card opened again on its way back is still scrolled as it was.
      final controller = ScrollController(
        initialScrollOffset: _layer.motion.scrollOf(identity),
      );
      controller.addListener(() {
        if (controller.hasClients) _heard(identity, controller.offset);
      });
      return controller;
    });
  }

  void _heard(Object identity, double offset) {
    if (!_layer.mounted) return;
    // A scroll is heard twice: from the controller, and from the metrics that
    // moved with it.
    if (_layer.motion.scrollCard(identity, offset)) _moved.value++;
  }

  // Rows that leave pull a list back into its range without a scroll its
  // controller would tell of.
  bool _measured(ScrollMetricsNotification notification, int card) {
    if (notification.depth == 0 && card < _layer.motion.cards.length) {
      _heard(_layer.motion.cardIdentity(card), notification.metrics.pixels);
    }
    return false;
  }

  /// Whether card [card] still scrolls though the menu has grown to hold all of
  /// its rows: until a finger that pulled them lets go and they are back at
  /// their place.
  bool returns(int card) {
    final controller = _controllers[_layer.motion.cardIdentity(card)];
    return controller != null &&
        controller.hasClients &&
        controller.offset.abs() > 0.5;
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

  /// The menu now has a card for each of [scrolls], which says whether it
  /// scrolls: a scroll under way in one the last covers stops where it is, and
  /// those gone, or with room for all of their rows, let go of theirs.
  void cover(List<bool> scrolls) {
    final motion = _layer.motion;
    final open = [
      for (var i = 0; i < scrolls.length; i++) motion.cardIdentity(i),
    ];
    _controllers.removeWhere((identity, controller) {
      final card = open.indexOf(identity);
      if (card >= 0 && scrolls[card]) return false;
      motion.scrollCard(identity, 0);
      controller.dispose();
      return true;
    });
    for (final identity in open.take(scrolls.length - 1)) {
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
    return NotificationListener<ScrollMetricsNotification>(
      key: ObjectKey(controller),
      onNotification: (notification) => _measured(notification, card),
      child: RawScrollbar(
        controller: controller,
        // No thumb comes to a list that is only growing to its height.
        thumbColor: _layer.motion.cardScrolls(card)
            ? style.secondaryColor
            : const Color(0x00000000),
        thickness: MenuLook.scrollThickness,
        radius: const Radius.circular(MenuLook.scrollThickness / 2),
        mainAxisMargin: _layer.motion.cornerRadius / 2,
        crossAxisMargin: MenuLook.scrollInset,
        // The page around the anchor would lay its own indicator over this one.
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(
            _layer.context,
          ).copyWith(scrollbars: false),
          child: CustomScrollView(
            controller: controller,
            physics: covered ? const NeverScrollableScrollPhysics() : null,
            slivers: [SliverToBoxAdapter(child: content)],
          ),
        ),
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
