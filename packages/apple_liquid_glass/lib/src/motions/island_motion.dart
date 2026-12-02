import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/src/motions/glass_press.dart';
import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/painting.dart';

/// The laws by which iOS 27 glass comes, goes and morphs by its id
/// (`glassEffectID` and `glassEffectTransition`).
abstract final class GlassIslandMorph {
  /// The part of its size an island grows out of a neighbour from, and
  /// shrinks into one to.
  static const double partnerScale = 0.2;

  /// How much larger a materializing body starts on each side, as a part
  /// of its extent, at most [materializeReach] points.
  static const double materializeGrowth = 0.2;

  /// The most a materializing body starts larger on each side, in points.
  static const double materializeReach = 16;

  /// Where an island laid out at [rest] grows out of the neighbour at
  /// [partner] from: [partnerScale] of its size, at the neighbour's center.
  static Rect grownFrom(Rect rest, Rect partner) => Rect.fromCenter(
    center: partner.center,
    width: rest.width * partnerScale,
    height: rest.height * partnerScale,
  );

  /// The scale a materializing body of [extent] points draws at, at
  /// [presence]: 1 + min(0.2 extent, 16) / extent at 0, falling to 1 at 1.
  static double materializeScale(double extent, double presence) {
    if (extent <= 0) return 1;
    final growth = math.min(materializeGrowth * extent, materializeReach);
    return 1 + (1 - presence.clamp(0.0, 1.0)) * growth / extent;
  }
}

/// The glass of one island: where its body is drawn while its identity
/// flies, its presence while it materializes, and the press of a touch on
/// an interactive island.
final class GlassIslandMotion extends Motion {
  /// Creates the motion of an island of [shape], fully present.
  GlassIslandMotion(this._shape, {super.clock});

  LiquidShape _shape;

  /// The outline of the glass.
  LiquidShape get shape => _shape;
  set shape(LiquidShape value) {
    if (value == _shape) return;
    _shape = value;
    changed();
  }

  /// The island's laid out size, which a materializing body grows from.
  Size size = Size.zero;

  Rect? _placed;

  late final MotionValue<double> _presence = own(
    MotionValue<double>(1, restDistance: () => MotionRest.opacity),
  );

  /// The press of a touch on the island, drawn on its body ([frame]) once
  /// a host feeds it touches.
  late final GlassPress press = own(GlassPress());

  /// The body as it draws now, pressed.
  GlassFrame get frame => press.pressing(_body);

  GlassFrame get _body {
    final p = _presence.valueAt(now);
    if (p >= 1) return GlassFrame(shape: _shape, rect: _placed);
    final extent = _placed?.size ?? size;
    return GlassFrame(
      shape: _shape,
      rect: _placed,
      opacity: p,
      scaleX: GlassIslandMorph.materializeScale(extent.width, p),
      scaleY: GlassIslandMorph.materializeScale(extent.height, p),
    );
  }

  /// Draws the body at [rect] in the island's box, or over the box when
  /// null: where its identity's flight is.
  void place(Rect? rect) {
    if (rect == _placed) return;
    _placed = rect;
    changed();
  }

  /// Materializes the body from nothing at [t] on [spring].
  void materialize(double t, Spring spring) {
    _presence.snap(t, 0);
    _presence.retarget(t, 1, spring: spring);
  }
}

/// The glass of an island that left with no island taking its identity:
/// its container shrinks it into a neighbour, or fades it out growing, then
/// keeps it unseen.
final class GlassIslandLeaveMotion extends Motion {
  /// Creates the motion, unseen.
  GlassIslandLeaveMotion({super.clock});

  late final MotionRect _rect = own(
    MotionRect(Rect.zero, springs: const RectSprings.all(Spring.smooth)),
  );

  late final MotionValue<double> _presence = own(
    MotionValue<double>(0, restDistance: () => MotionRest.opacity),
  );

  LiquidShape _shape = LiquidRoundedSuperellipse.capsule;
  Color? _tint;
  bool _shrinks = false;
  bool _active = false;

  /// Whether a leaving body draws now.
  bool get isActive => _active;

  /// The body as it draws now: unseen while nothing leaves.
  GlassFrame get frame {
    if (!_active) return const GlassFrame(rect: Rect.zero, opacity: 0);
    final t = now;
    final rect = _rect.valueAt(t);
    if (_shrinks) return GlassFrame(shape: _shape, rect: rect, tint: _tint);
    final p = _presence.valueAt(t);
    return GlassFrame(
      shape: _shape,
      rect: rect,
      tint: _tint,
      opacity: p,
      scaleX: GlassIslandMorph.materializeScale(rect.width, p),
      scaleY: GlassIslandMorph.materializeScale(rect.height, p),
    );
  }

  /// Starts a body of [shape] and [tint] leaving at [t] from [from]: into
  /// the rect [into] on [springs], or fading where it is when [into] is
  /// null.
  void leave(
    double t, {
    required Rect from,
    required Rect? into,
    required LiquidShape shape,
    required Color? tint,
    required RectSprings springs,
  }) {
    _shape = shape;
    _tint = tint;
    _shrinks = into != null;
    _active = true;
    _rect.snap(t, from);
    _presence.snap(t, 1);
    if (into != null) {
      _rect.retarget(t, into, springs: springs);
    } else {
      _presence.retarget(t, 0, spring: springs.center);
    }
    changed();
  }

  /// Hides the body once it rests, as of [t].
  void hideAtRest(double t) {
    if (!_active || !restsAt(t)) return;
    stop();
  }

  /// Hides the body now, its springs stopped where they stand.
  void stop() {
    if (!_active) return;
    _active = false;
    final t = now;
    if (!restsAt(t)) {
      _rect.snap(t, _rect.valueAt(t));
      _presence.snap(t, _presence.valueAt(t));
    }
    changed();
  }
}
