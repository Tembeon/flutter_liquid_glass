import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

export 'package:apple_liquid_glass/motion/animation.dart'
    show MotionAnimation, MotionPose;

/// How a list row that is deleted leaves, and one that is inserted
/// arrives, while the rows around them make room: one of iOS's ways, or poses
/// of the app's own ([GlassListRowAnimation.pose]).
///
/// UIKit: `UITableView.RowAnimation`. SwiftUI: a `List`'s default
/// transitions, and `transition` on a row. Flutter: `SliverAnimatedList`'s
/// builders.
///
/// See also:
///
///  * `ListRowPlanner`, which plans the rows' changes with one.
///  * `LayoutPlanner.flip`, the same poses for a layout of any kind.
@immutable
final class GlassListRowAnimation {
  const GlassListRowAnimation._(this._kind)
    : insert = MotionPose.identity,
      remove = null,
      animation = null,
      stagger = Duration.zero,
      appears = false;

  /// Rows come in from the pose [insert] and leave into [remove], or into
  /// [insert] when it is null, while the others make room, all of them on
  /// [animation].
  ///
  /// ```dart
  /// GlassListSection(
  ///   ids: [for (final trip in trips) trip.id],
  ///   rowAnimation: const GlassListRowAnimation.pose(
  ///     insert: MotionPose(offsetFraction: Offset(0.4, 0), opacity: 0),
  ///     stagger: Duration(milliseconds: 40),
  ///     appears: true,
  ///   ),
  ///   children: [for (final trip in trips) TripRow(trip)],
  /// )
  /// ```
  ///
  /// An `offsetFraction` is of the row's own size, and an offset across goes
  /// with the reading direction: a positive one is toward the trailing side.
  /// Under Reduce Motion a row wears only the opacity.
  const GlassListRowAnimation.pose({
    required this.insert,
    this.remove,
    this.animation,
    this.stagger = Duration.zero,
    this.appears = false,
  }) : _kind = ListRowAnimationKind.pose;

  /// [bottom] for a deleted row and [top] for an inserted one, as UIKit's
  /// `.automatic`; [fade] for both where a row would show through the one it
  /// goes under, on the glass of a sheet.
  static const automatic = GlassListRowAnimation._(
    ListRowAnimationKind.automatic,
  );

  /// The row fades out, or in, where it stands.
  static const fade = GlassListRowAnimation._(ListRowAnimationKind.fade);

  /// The row slides off to the right edge, or in from it, and fades.
  static const right = GlassListRowAnimation._(ListRowAnimationKind.right);

  /// The row slides off to the left edge, or in from it, and fades.
  static const left = GlassListRowAnimation._(ListRowAnimationKind.left);

  /// A deleted row slides up one row with the rows below it, which cover
  /// it; an inserted one slides down from one row up.
  static const top = GlassListRowAnimation._(ListRowAnimationKind.top);

  /// A deleted row stays and the rows below slide up over it, or slides up
  /// under the row above where none is below it, as the last; an inserted one
  /// slides up from one row down.
  static const bottom = GlassListRowAnimation._(ListRowAnimationKind.bottom);

  /// The row moves half a row up and fades, or comes from half a row up
  /// and fades in.
  static const middle = GlassListRowAnimation._(ListRowAnimationKind.middle);

  /// The row goes or comes at once; the others still move.
  static const none = GlassListRowAnimation._(ListRowAnimationKind.none);

  final ListRowAnimationKind _kind;

  /// The pose a row comes in from ([GlassListRowAnimation.pose]).
  final MotionPose insert;

  /// The pose a row leaves into, or null for [insert].
  final MotionPose? remove;

  /// What the rows of a change move on, those that come, go and make room, and
  /// the card and the sections below with them; null for the one spring of
  /// iOS's tables, critically damped with a response of 0.3 seconds.
  ///
  /// The change still needs a `withSpring` around it, whose own spring the list
  /// does not take: outside of one it jumps.
  final MotionAnimation? animation;

  /// The time between two rows that come in at once; many of them share 600
  /// milliseconds.
  final Duration stagger;

  /// Whether the rows the list starts with come in too, and those that come
  /// into an empty one, without a `withSpring` around the change.
  final bool appears;

  @override
  bool operator ==(Object other) =>
      other is GlassListRowAnimation &&
      other._kind == _kind &&
      other.insert == insert &&
      other.remove == remove &&
      other.animation == animation &&
      other.stagger == stagger &&
      other.appears == appears;

  @override
  int get hashCode =>
      Object.hash(_kind, insert, remove, animation, stagger, appears);

  @override
  String toString() => _kind == ListRowAnimationKind.pose
      ? 'GlassListRowAnimation.pose(insert: $insert, remove: $remove, '
            'animation: $animation, stagger: $stagger, appears: $appears)'
      : 'GlassListRowAnimation.${_kind.name}';
}

/// The ways of a [GlassListRowAnimation].
@internal
enum ListRowAnimationKind() {
  automatic,
  fade,
  right,
  left,
  top,
  bottom,
  middle,
  none,
  pose,
}

/// Package-internal members of [GlassListRowAnimation].
@internal
extension GlassListRowAnimationInternal on GlassListRowAnimation {
  /// Which way this is.
  ListRowAnimationKind get kind => _kind;

  /// This animation with the poses of the app's own across the list as
  /// [direction] reads.
  GlassListRowAnimation readIn(TextDirection direction) =>
      direction == TextDirection.ltr || _kind != ListRowAnimationKind.pose
      ? this
      : GlassListRowAnimation.pose(
          insert: insert.mirrored,
          remove: remove?.mirrored,
          animation: animation,
          stagger: stagger,
          appears: appears,
        );
}

/// A pose from right to left.
@internal
extension MotionPoseMirrored on MotionPose {
  /// This pose seen in a mirror that stands upright.
  MotionPose get mirrored => MotionPose(
    offset: Offset(-offset.dx, offset.dy),
    offsetFraction: Offset(-offsetFraction.dx, offsetFraction.dy),
    scale: scale,
    rotation: -rotation,
    opacity: opacity,
    blur: blur,
  );
}
