import 'dart:async' show unawaited;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Where a screen reader was as a presentation came, which it goes back to
/// where the presentation takes away what it was on.
///
/// A reader whose element goes looks for another by itself, and starts at the
/// top of the page. Flutter's navigator sends it back too, for a route alone
/// and once the route is gone, to where it is by then: here the page is read
/// from the moment the presentation leaves, and the reader is at its top
/// already.
///
/// UIKit gives the focus of VoiceOver back as well. NEAR, not measured: to
/// which element, and when.
@internal
final class ReaderFocus() {
  static final List<ReaderFocus> _shown = [];

  // The elements it was on, the nearest first: the one that had it as the
  // presentation came, then those that the ones shown already hold for their
  // own end. A sheet opened from a menu's row goes back to the menu's control.
  List<int> _from = const [];
  bool _returns = false;
  bool _ended = false;

  static ValueListenable<int?> get _focus =>
      ServicesBinding.instance.accessibilityFocus;

  /// The presentation comes.
  void start() {
    _shown.remove(this);
    final focus = _focus.value;
    _from = focus == null
        ? const []
        : [focus, for (final other in _shown.reversed) ...other._from];
    _returns = false;
    _ended = false;
    _shown.add(this);
  }

  /// The presentation leaves, on [clock]: what it holds goes from the screen
  /// reader now or by its [end].
  void giveBack(MotionClock clock) {
    if (_returns || _from.isEmpty) return;
    _returns = true;
    _look(clock);
  }

  /// The presentation is back before its end.
  void keep() => _returns = false;

  /// The presentation is gone.
  void end() {
    _ended = true;
    _shown.remove(this);
  }

  void _look(MotionClock clock) {
    final last = _ended;
    // After the frame: the semantics that tell what is read are made last in
    // it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_returns) return;
      final read = _read;
      if (read.contains(_focus.value)) {
        if (!last) _look(clock);
        return;
      }
      _returns = false;
      for (final id in _from) {
        if (read.contains(id)) return _goTo(id, clock);
      }
    }, debugLabel: 'ReaderFocus');
  }

  // Android looks for another element first, and hears of none meanwhile, as
  // Flutter's navigator has it.
  static const double _androidLooks = 0.3;

  static void _goTo(int id, MotionClock clock) {
    void go() => unawaited(
      SystemChannels.accessibility.send(
        const FocusSemanticEvent().toMap(nodeId: id),
      ),
    );
    if (defaultTargetPlatform != TargetPlatform.android) return go();
    clock.schedule(clock.now + _androidLooks, (_) => go());
  }

  // What a screen reader finds now.
  static Set<int> get _read {
    final ids = <int>{};
    bool visit(SemanticsNode node) {
      ids.add(node.id);
      node.visitChildren(visit);
      return true;
    }

    for (final view in RendererBinding.instance.renderViews) {
      final root = view.owner?.semanticsOwner?.rootSemanticsNode;
      if (root != null) visit(root);
    }
    return ids;
  }
}
