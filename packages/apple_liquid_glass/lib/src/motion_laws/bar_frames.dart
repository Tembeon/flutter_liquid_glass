import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart' show MotionPose;
import 'package:apple_liquid_glass/src/motion_laws/bar_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Where one item of a bar sits in a [GlassBarCapsuleLayout].
@immutable
final class const GlassBarItemLayout(
  /// The identity of the item across layouts.
  final Object id,

  /// The item's box in the bar's coordinates.
  final Rect rect,
) {
  /// Creates an item layout.
  this;

  @override
  bool operator ==(Object other) =>
      other is GlassBarItemLayout && other.id == id && other.rect == rect;

  @override
  int get hashCode => Object.hash(id, rect);

  @override
  String toString() => 'GlassBarItemLayout($id, $rect)';
}

/// One glass capsule of a bar layout: a group of items that share one piece
/// of glass, as [layoutGlassBar] lays them out.
///
/// An app that draws its own bar can stand a `GlassIsland` per item at its
/// slice of the capsule, with the capsule's [id] as the islands' `union`.
@immutable
final class const GlassBarCapsuleLayout(
  /// The identity of the capsule across layouts.
  final Object id,

  /// The capsule's box in the bar's coordinates.
  final Rect rect, {

  /// The items in the capsule, in the bar's coordinates.
  final List<GlassBarItemLayout> items = const [],

  /// The side of the bar the capsule belongs to, such as its leading or
  /// trailing groups; null puts every such capsule on one side.
  ///
  /// A capsule changes only into a capsule of its own segment: an [id]
  /// found in another segment is a new capsule, and a newborn grows out of
  /// a capsule of its segment that stays only. When a segment keeps no
  /// capsule through the change, its capsules appear and leave in place.
  final Object? segment,

  /// Whether the capsule has no identity of its own, as a group without an
  /// id: it then continues the capsule without one of its segment whose
  /// center lies nearest, as UIKit's bar groups carry no identity across a
  /// push.
  ///
  /// Measured on an iPhone 16 Pro (bars passport, "Spec - the birth and
  /// death law").
  final bool anonymous = false,
}) {
  /// Creates a capsule layout.
  this;

  @override
  bool operator ==(Object other) =>
      other is GlassBarCapsuleLayout &&
      other.id == id &&
      other.rect == rect &&
      listEquals(other.items, items) &&
      other.segment == segment &&
      other.anonymous == anonymous;

  @override
  int get hashCode =>
      Object.hash(id, rect, Object.hashAll(items), segment, anonymous);

  @override
  String toString() =>
      'GlassBarCapsuleLayout($id, $rect, items: $items, segment: $segment, '
      'anonymous: $anonymous)';
}

/// A capsule of a bar's items' motion in one frame: where its items stand
/// and swell, not the glass the bar draws.
@internal
@immutable
class const BarCapsuleFrame(
  /// The identity of the capsule.
  final Object id,

  /// The capsule's box, swell included.
  final Rect rect, {

  /// The size the capsule is laid out at, or was before it left: [rect]'s once
  /// it rests.
  required final Size laidOutSize,

  /// Whether the capsule is on its way out.
  required final bool leaving,

  /// The segment of the capsule's layout.
  final Object? segment,

  /// How present the capsule's glass is, 0 to 1.
  final double opacity = 1,

  /// Whether the capsule appears or leaves in place: UIKit draws it in a
  /// glass container of its own, so it never fuses with the other
  /// capsules of the bar.
  final bool apart = false,
}) {
  /// Creates a frame.
  this;
}

/// How far an item of a bar is on its way in or out, for a look of its own on
/// that way ([BarItemFrame.wearing]).
@internal
typedef BarItemWay = ({
  // From 0 gone to 1 there; past them as its spring overshoots.
  double progress,
  // Whether the way began with its coming, whichever way it now goes.
  bool comes,
  // Its center on the way of its layout, the lean of its capsule included.
  Offset place,
  // The swell of its capsule.
  double swell,
});

/// An item of a bar in one frame.
@internal
@immutable
class const BarItemFrame(
  /// The identity of the item.
  final Object id, {

  /// The center of the item.
  required final Offset center,

  /// The item's laid-out size; [scale] applies on top.
  required final Size size,

  /// The size the item's box stands at now: [size], but while a change
  /// resizes the box, as it does a field that fills its capsule.
  required final Size drawn,

  /// The scale the item is drawn at.
  required final double scale,

  /// How present the item is, 0 gone and 1 fully there; UIKit draws it at
  /// this opacity.
  required final double presence,

  /// The blur the item is drawn with, in logical pixels.
  required final double blur,

  /// Whether the item is on its way out.
  required final bool leaving,

  /// How far the item is on its way in or out, or null where it goes with its
  /// capsule alone or shows whole.
  final BarItemWay? way,

  /// How far the item is turned about its center, in radians.
  final double rotation = 0,

  /// How far [center] is from the middle of the item's box, for one whose box
  /// is wider or narrower than it now.
  final Offset aside = Offset.zero,
}) {
  /// Creates a frame.
  this;

  /// [aside] in the item's own coordinates, which [scale] applies on.
  Offset get asideInItem => scale > 0 ? aside / scale : Offset.zero;

  /// This frame in the look an app gives what comes and goes, [poseAt], in
  /// place of the bar's own (`BarItemMotion.inOwnLook`): the item stands in
  /// its place, and its pose does the rest. One that turns back on its way goes
  /// back in the look it came in.
  BarItemFrame wearing(
    MotionPose Function(double progress, {required bool incoming}) poseAt,
  ) {
    final way = this.way;
    if (way == null) return this;
    final pose = way.comes
        ? poseAt(way.progress, incoming: true)
        : poseAt(1 - way.progress, incoming: false);
    return BarItemFrame(
      id,
      center:
          way.place +
          pose.offset +
          Offset(
            pose.offsetFraction.dx * size.width,
            pose.offsetFraction.dy * size.height,
          ),
      size: size,
      drawn: drawn,
      scale: math.max(0, way.swell * pose.scale),
      presence: pose.opacity.clamp(0.0, 1.0),
      // The bar draws half of it as the sigma.
      blur: 2 * pose.blur,
      leaving: leaving,
      rotation: pose.rotation,
      aside: aside,
    );
  }

  /// Where in [capsule] the item's box lies.
  Alignment alignmentIn(Rect capsule) {
    double along(double offset, double room) =>
        room > 0 ? (offset / room).clamp(-1.0, 1.0) : 0;
    final offset = center - capsule.center;
    return Alignment(
      along(offset.dx, (capsule.width - size.width) / 2),
      along(offset.dy, (capsule.height - size.height) / 2),
    );
  }

  /// The item out of the bar for good: it shows no more, and its place is the
  /// one at [alignment] in [capsule].
  BarItemFrame goneFrom(Rect capsule, Alignment alignment) => BarItemFrame(
    id,
    center: alignment.inscribe(size, capsule).center,
    size: size,
    drawn: size,
    scale: 1,
    presence: 0,
    blur: 0,
    leaving: true,
  );

  /// This frame with its [center] moved by [offset], for a box whose
  /// origin is not the bar's, and by [aside] in the item's box.
  BarItemFrame movedBy(
    Offset offset, {
    Offset aside = Offset.zero,
  }) {
    final by = offset + aside;
    return BarItemFrame(
      id,
      center: center + by,
      size: size,
      drawn: drawn,
      scale: scale,
      presence: presence,
      blur: blur,
      leaving: leaving,
      way: switch (way) {
        final way? => (
          progress: way.progress,
          comes: way.comes,
          place: way.place + by,
          swell: way.swell,
        ),
        null => null,
      },
      rotation: rotation,
      aside: this.aside + aside,
    );
  }
}

/// The identity a capsule on its way out takes when a capsule of the new
/// layout carries the id it had.
@internal
class GlassBarDepartedId(
  /// The id the capsule had.
  final Object id,
) {
  /// Wraps the [id] a leaving capsule had.
  this;

  @override
  String toString() => 'GlassBarDepartedId($id)';
}
