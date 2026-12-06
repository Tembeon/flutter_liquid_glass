import 'dart:math' as math;

import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/src/motions/menu_motion.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_layer_scope.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_style.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_zone_ids.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The highlight of an open menu's cards: which row it shows on, from the
/// focus or the motion, and where, painted as they move.
@internal
class MenuLayerHighlight {
  /// Creates the highlight of the layer it is given, whose top card's rows
  /// are the zones of [zones] under [ids].
  MenuLayerHighlight(this._layer, {required this.zones, required this.ids});

  final MenuLayerScope _layer;

  /// The zones of the top card's rows.
  final InputZonesController<int> zones;

  /// The ids of those zones.
  final MenuZoneIds ids;

  final _slides = <int, _HighlightSlide>{};

  /// Aims the highlight of every card at the row it shows on now: one that
  /// changes rows starts sliding from one to the other on the tuning's
  /// `highlightSpring`, and one that appears or whose row is laid out again
  /// stands there at once. Called where the motion's frames, the structure
  /// or the focus change, never from paint.
  void refresh() {
    final layouts = _layer.built.layouts;
    _slides.removeWhere((card, _) => card >= layouts.length);
    final spring = _layer.motion.tuning.highlightSpring;
    for (var card = 0; card < layouts.length; card++) {
      final slide = _slides[card] ??= _HighlightSlide(_layer.motion.clock);
      slide.aim(rrectOf(card, layouts[card]), lit(card), spring);
    }
  }

  /// Where the highlight of [card] shows now, or null for none.
  RRect? shownOf(int card) => _slides[card]?.now;

  /// The values the highlight of [card] moves on, to repaint on.
  Listenable slidingOf(int card) => Listenable.merge(
    (_slides[card] ??= _HighlightSlide(_layer.motion.clock)).values,
  );

  /// The target of [card] the highlight shows on now: the focused row of
  /// the top card while the keyboard or the mouse is in use, else the row
  /// the motion highlights (under the finger, or the one chosen).
  int? lit(int card) {
    final motion = _layer.motion;
    final built = _layer.built;
    final focused = zones.focusedZone;
    if (focused != null &&
        card == built.top &&
        _layer.current &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional) {
      return ids.targetOf(focused);
    }
    if (motion.highlightedCard != card) return null;
    final index = motion.highlighted;
    final targets = built.layouts[card].targets;
    if (index == null || index >= targets.length) return null;
    // A tapped submenu row gives way to its card at once.
    return switch (targets[index].kind) {
      MenuTargetKind.back => null,
      MenuTargetKind.submenu when !motion.isSliding => null,
      _ => index,
    };
  }

  /// The highlight of [card], painted from the motion and the focus as they
  /// move: a row changing hands repaints it and rebuilds nothing.
  Widget of(MenuLayout layout, GlassMenuStyle style, int card) =>
      Positioned.fill(
        child: CustomPaint(
          painter: _HighlightPainter(
            highlight: this,
            card: card,
            layout: layout,
            color: style.highlightColor!,
          ),
        ),
      );

  /// Where the highlight of [card] shows in its content, with its corner
  /// radius, or null for none.
  RRect? rrectOf(int card, MenuLayout layout) {
    if (card >= _layer.built.layouts.length) return null;
    final index = lit(card);
    if (index == null || index >= layout.targets.length) return null;
    final target = layout.targets[index];
    final element = target.element < 0 ? null : layout.elements[target.element];
    final cell = switch (element?.kind) {
      MenuPlacedKind.palette ||
      MenuPlacedKind.small ||
      MenuPlacedKind.medium => true,
      _ => false,
    };
    const inset = MenuLook.highlightInset;
    final rect = cell
        ? target.rect
        : Rect.fromLTRB(
            target.rect.left + inset,
            target.rect.top,
            target.rect.right - inset,
            target.rect.bottom,
          );
    return RRect.fromRectAndRadius(
      rect,
      Radius.circular(
        cell
            ? MenuLook.cellHighlightRadius
            : math.min(rect.height / 2, _layer.motion.rowHeight / 2),
      ),
    );
  }
}

/// Paints the highlight of one card where the layer says it is now.
class _HighlightPainter extends CustomPainter {
  _HighlightPainter({
    required this.highlight,
    required this.card,
    required this.layout,
    required this.color,
  }) : super(
         repaint: Listenable.merge([
           highlight._layer.frames,
           highlight.zones,
           highlight.slidingOf(card),
         ]),
       );

  final MenuLayerHighlight highlight;
  final int card;
  final MenuLayout layout;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (!highlight._layer.mounted) return;
    final rrect = highlight.shownOf(card);
    if (rrect == null) return;
    final paint = Paint();
    paint.color = color;
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_HighlightPainter oldDelegate) =>
      !identical(oldDelegate.layout, layout) ||
      oldDelegate.card != card ||
      oldDelegate.color != color;
}

// The highlight of one card on its way between rows.
final class _HighlightSlide {
  _HighlightSlide(this._clock)
    : _left = MotionValue<double>(0, clock: _clock),
      _top = MotionValue<double>(0, clock: _clock),
      _right = MotionValue<double>(0, clock: _clock),
      _bottom = MotionValue<double>(0, clock: _clock);

  final MotionClock _clock;
  final MotionValue<double> _left;
  final MotionValue<double> _top;
  final MotionValue<double> _right;
  final MotionValue<double> _bottom;
  RRect? _target;
  int? _row;

  List<MotionValue<double>> get values => [_left, _top, _right, _bottom];

  void aim(RRect? target, int? row, Spring spring) {
    if (target == _target && row == _row) return;
    final slides = _target != null && target != null && row != _row;
    _target = target;
    _row = row;
    if (target == null) return;
    final t = _clock.now;
    void place(MotionValue<double> value, double to) =>
        slides ? value.retarget(t, to, spring: spring) : value.snap(t, to);
    place(_left, target.left);
    place(_top, target.top);
    place(_right, target.right);
    place(_bottom, target.bottom);
  }

  RRect? get now {
    final target = _target;
    if (target == null) return null;
    return RRect.fromLTRBR(
      _left.value,
      _top.value,
      _right.value,
      _bottom.value,
      target.tlRadius,
    );
  }
}
