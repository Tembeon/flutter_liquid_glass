import 'dart:async';

import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_motion.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_layer_keys.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_layer_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The mouse over an open menu: the row it rests on takes the focus, and
/// leaving an open submenu card for the menu beside it sends the card back.
///
/// On a desktop a submenu row opens [openAfter] the mouse came to rest on it,
/// as the menus there do; elsewhere, as on an iPad, on a click, as it does on a
/// tap. A click opens it at once everywhere.
@internal
class MenuLayerHover(
  final MenuLayerScope _layer, {

  /// The keys, whose zones and choices the mouse uses.
  required final MenuLayerKeys keys,
}) {
  /// Creates the mouse of the layer it is given, which focuses and chooses
  /// through [keys].
  this;

  /// How long the mouse rests on a submenu row before its card opens, in
  /// seconds.
  ///
  /// Not measured: the menus of the desktops take between a tenth of a second
  /// and four tenths.
  static const double openAfter = 0.25;

  static bool get _opensSubmenus => switch (defaultTargetPlatform) {
    TargetPlatform.macOS ||
    TargetPlatform.windows ||
    TargetPlatform.linux => true,
    TargetPlatform.iOS ||
    TargetPlatform.android ||
    TargetPlatform.fuchsia => false,
  };

  bool _cardEntered = false;

  // Where the mouse was last, whether it has moved over the top card, and the
  // row it is on: a card that opens under a mouse that lies still opens no
  // other by itself.
  Offset? _at;
  bool _moved = false;
  int? _row;
  VoidCallback? _cancelWait;

  /// The top card changed: the mouse has not entered the new one yet.
  void cardChanged() {
    _cardEntered = false;
    _moved = false;
    _leaveRow();
  }

  /// The layer goes, and what the mouse waits for with it.
  void dispose() => _leaveRow();

  void _leaveRow() {
    _row = null;
    _cancelWait?.call();
    _cancelWait = null;
  }

  // Opens the submenu row the mouse is on once it has rested there.
  void _await() {
    final row = _row;
    if (row == null || !_moved || _cancelWait != null || !_opensSubmenus) {
      return;
    }
    if (_layer.built.targetAt(keys.ids.targetOf(row))?.kind !=
        MenuTargetKind.submenu) {
      return;
    }
    final clock = _layer.motion.clock;
    _cancelWait = clock.schedule(clock.now + openAfter, (t) {
      _cancelWait = null;
      if (_layer.mounted && _layer.current && _row == row) {
        keys.choose(keys.ids.targetOf(row), pending: -1, at: t);
      }
    });
  }

  /// The mouse rests on zone [id]: the focus moves there, as Flutter's
  /// menu items do; a row scrolled out of the list takes nothing.
  void rowEntered(int id) {
    if (!_layer.current) return;
    final motion = _layer.motion;
    final target = keys.ids.targetOf(id);
    final rect = motion.targetRect(target);
    if (rect == null) return;
    if (!motion.targetClip(target).contains(rect.center)) return;
    keys.zones.requestFocus(id);
    if (_row != id) _leaveRow();
    _row = id;
    _await();
  }

  /// The mouse left zone [id]: if the focus still sits on that row, return it
  /// to the menu node so the row highlight clears while Escape and arrows keep
  /// working.
  void rowExited(int id) {
    if (_row == id) _leaveRow();
    if (!_layer.current) return;
    if (keys.zones.focusedZone != id) return;
    // After what else asks for the focus now: the row the mouse went on to, or
    // a page or an alert that took the row from under it.
    scheduleMicrotask(() {
      if (!_layer.mounted) return;
      FocusManager.instance.applyFocusChangesIfNeeded();
      if (keys.zones.focusedZone != id) return;
      _layer.menuFocus.requestFocus();
    });
  }

  /// The mouse moved to [position] in the overlay: one that leaves an open
  /// submenu card for the menu beside it sends the card back, as a menu on
  /// the Mac closes a submenu when the pointer moves to another item.
  void hovered(Offset position) {
    _moved = _moved || _at != null && position != _at;
    _at = position;
    _await();
    final motion = _layer.motion;
    if (!_layer.current || _layer.built.top == 0) return;
    switch (motion.areaAt(position)) {
      case MenuArea.list || MenuArea.widgetRow:
        _cardEntered = true;
      case MenuArea.beside when _cardEntered:
        _cardEntered = false;
        keys.back(keys: false);
      case _:
    }
  }
}
