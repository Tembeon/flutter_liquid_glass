import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:meta/meta.dart';

/// The shape a clip keeps, in its own coordinates.
///
/// Shapes compare by value, a path by identity: a new path each frame would
/// add the clip again and break every copy signed over it.
@internal
@immutable
sealed class ClipShape {
  const ClipShape();

  // Whether a convex shape that [contains] each corner of [rect], but for
  // what moving it here rounded off, holds all of it.
  static bool _holdsCorners(Rect rect, bool Function(Offset point) contains) {
    final inside = rect.deflate(moveSlack);
    return contains(inside.topLeft) &&
        contains(inside.topRight) &&
        contains(inside.bottomLeft) &&
        contains(inside.bottomRight);
  }

  // How much further than its radius a corner may bend the sides it joins: a
  // superellipse leaves them later than a circle does.
  static const _bends = [1.0, 1.25, 1.5];

  // How far off a side its corners keep the outline past the last of [_bends],
  // in their radii: 1 / 295 at most, on Flutter's superellipses of any size.
  static const _bent = 1 / 250;

  // The larger rect inside [rect], [inset] off the edges of [bounds], that the
  // shape in them holds, whose corners reach [corner] at most along each side:
  // all of it, or as wide or as tall as it is without what lies between two
  // corners.
  //
  // It asks the shape about nothing that its corners do not reach: a
  // superellipse makes a native object for each point it is asked of.
  Rect? _heldBetween(Rect rect, Rect bounds, Size corner, double inset) {
    final outer = bounds.deflate(inset);
    final within = rect.intersect(outer);
    if (within.isEmpty) return null;
    final Size(width: dx, height: dy) = corner;
    final sides = inset >= math.max(dx, dy) * _bent
        ? EdgeInsets.symmetric(
            horizontal: dx * _bends.last,
            vertical: dy * _bends.last,
          ).deflateRect(outer)
        : null;
    bool keeps(Rect part) =>
        sides != null &&
            (part.left >= sides.left && part.right <= sides.right ||
                part.top >= sides.top && part.bottom <= sides.bottom) ||
        holds(part);
    if (keeps(within)) return within;
    double area(Rect part) => part.width * part.height;
    Rect? least(double dx, double dy, {Rect? over}) {
      for (final bend in _bends) {
        final part = within.intersect(
          Rect.fromLTRB(
            outer.left + dx * bend,
            outer.top + dy * bend,
            outer.right - dx * bend,
            outer.bottom - dy * bend,
          ),
        );
        if (part.isEmpty || over != null && area(part) <= area(over)) {
          return null;
        }
        if (keeps(part)) return part;
      }
      return null;
    }

    final wide = least(0, dy);
    return least(dx, 0, over: wide) ?? wide;
  }

  static Size _largest(Iterable<Radius> corners) => Size(
    corners.map((corner) => corner.x).reduce(math.max),
    corners.map((corner) => corner.y).reduce(math.max),
  );

  /// The rect around what the clip keeps, which ends to every side
  /// ([finiteRect]).
  Rect get bounds;

  /// Whether the clip cuts nothing off [rect], as far as the shape tells: a
  /// path never does.
  bool holds(Rect rect);

  /// A rect inside [rect] that the clip [holds], [inset] off the edges of its
  /// [bounds], as large as the shape tells of, or null where it tells of none:
  /// a path never does.
  Rect? heldIn(Rect rect, double inset);

  /// Pushes the clip with [behavior] onto [builder], reusing [oldLayer] where
  /// it is a layer of the same kind.
  ui.EngineLayer push(
    ui.SceneBuilder builder,
    Clip behavior, {
    ui.EngineLayer? oldLayer,
  });

  /// Clips [context]'s canvas with [behavior] around [painter].
  void clipAndPaint(ClipContext context, Clip behavior, VoidCallback painter);
}

/// A clip to [rect].
@internal
final class RectClip extends ClipShape {
  /// A clip to [rect].
  const RectClip(this.rect);

  /// What the clip keeps.
  final Rect rect;

  @override
  Rect get bounds => finiteRect(rect);

  @override
  bool holds(Rect rect) => encloses(this.rect.inflate(moveSlack), rect);

  @override
  Rect? heldIn(Rect rect, double inset) {
    final held = rect.intersect(this.rect.deflate(inset));
    return held.isEmpty ? null : held;
  }

  @override
  ui.EngineLayer push(
    ui.SceneBuilder builder,
    Clip behavior, {
    ui.EngineLayer? oldLayer,
  }) => builder.pushClipRect(
    rect,
    clipBehavior: behavior,
    oldLayer: oldLayer is ui.ClipRectEngineLayer ? oldLayer : null,
  );

  @override
  void clipAndPaint(ClipContext context, Clip behavior, VoidCallback painter) =>
      context.clipRectAndPaint(rect, behavior, rect, painter);

  @override
  bool operator ==(Object other) => other is RectClip && other.rect == rect;

  @override
  int get hashCode => rect.hashCode;
}

/// A clip to [rrect].
@internal
final class RRectClip extends ClipShape {
  /// A clip to [rrect].
  const RRectClip(this.rrect);

  /// What the clip keeps.
  final RRect rrect;

  @override
  Rect get bounds => finiteRect(rrect.outerRect);

  @override
  bool holds(Rect rect) => ClipShape._holdsCorners(rect, rrect.contains);

  @override
  Rect? heldIn(Rect rect, double inset) => _heldBetween(
    rect,
    rrect.outerRect,
    ClipShape._largest([
      rrect.tlRadius,
      rrect.trRadius,
      rrect.blRadius,
      rrect.brRadius,
    ]),
    inset,
  );

  @override
  ui.EngineLayer push(
    ui.SceneBuilder builder,
    Clip behavior, {
    ui.EngineLayer? oldLayer,
  }) => builder.pushClipRRect(
    rrect,
    clipBehavior: behavior,
    oldLayer: oldLayer is ui.ClipRRectEngineLayer ? oldLayer : null,
  );

  @override
  void clipAndPaint(ClipContext context, Clip behavior, VoidCallback painter) =>
      context.clipRRectAndPaint(rrect, behavior, rrect.outerRect, painter);

  @override
  bool operator ==(Object other) => other is RRectClip && other.rrect == rrect;

  @override
  int get hashCode => rrect.hashCode;
}

/// A clip to [rsuperellipse].
@internal
final class RSuperellipseClip extends ClipShape {
  /// A clip to [rsuperellipse].
  const RSuperellipseClip(this.rsuperellipse);

  /// What the clip keeps.
  final RSuperellipse rsuperellipse;

  @override
  Rect get bounds => finiteRect(rsuperellipse.outerRect);

  @override
  bool holds(Rect rect) =>
      ClipShape._holdsCorners(rect, rsuperellipse.contains);

  @override
  Rect? heldIn(Rect rect, double inset) => _heldBetween(
    rect,
    rsuperellipse.outerRect,
    ClipShape._largest([
      rsuperellipse.tlRadius,
      rsuperellipse.trRadius,
      rsuperellipse.blRadius,
      rsuperellipse.brRadius,
    ]),
    inset,
  );

  @override
  ui.EngineLayer push(
    ui.SceneBuilder builder,
    Clip behavior, {
    ui.EngineLayer? oldLayer,
  }) => builder.pushClipRSuperellipse(
    rsuperellipse,
    clipBehavior: behavior,
    oldLayer: oldLayer is ui.ClipRSuperellipseEngineLayer ? oldLayer : null,
  );

  @override
  void clipAndPaint(ClipContext context, Clip behavior, VoidCallback painter) =>
      context.clipRSuperellipseAndPaint(
        rsuperellipse,
        behavior,
        rsuperellipse.outerRect,
        painter,
      );

  @override
  bool operator ==(Object other) =>
      other is RSuperellipseClip && other.rsuperellipse == rsuperellipse;

  @override
  int get hashCode => rsuperellipse.hashCode;
}

/// A clip to the oval inside [rect], pushed as a path, as [RenderClipOval]
/// pushes it.
@internal
final class OvalClip extends ClipShape {
  /// A clip to the oval inside [rect].
  OvalClip(this.rect);

  /// The rect the oval fills.
  final Rect rect;

  /// The oval, one path for the life of the clip.
  late final Path path = Path()..addOval(rect);

  @override
  Rect get bounds => finiteRect(rect);

  @override
  bool holds(Rect rect) => ClipShape._holdsCorners(rect, path.contains);

  @override
  Rect? heldIn(Rect rect, double inset) =>
      holds(rect.inflate(inset)) ? rect : null;

  @override
  ui.EngineLayer push(
    ui.SceneBuilder builder,
    Clip behavior, {
    ui.EngineLayer? oldLayer,
  }) => builder.pushClipPath(
    path,
    clipBehavior: behavior,
    oldLayer: oldLayer is ui.ClipPathEngineLayer ? oldLayer : null,
  );

  @override
  void clipAndPaint(ClipContext context, Clip behavior, VoidCallback painter) =>
      context.clipPathAndPaint(path, behavior, rect, painter);

  @override
  bool operator ==(Object other) => other is OvalClip && other.rect == rect;

  @override
  int get hashCode => rect.hashCode;
}

/// A clip to [path].
@internal
final class PathClip extends ClipShape {
  /// A clip to [path].
  const PathClip(this.path);

  /// What the clip keeps.
  final Path path;

  static final _bounds = Expando<Rect>();

  @override
  Rect get bounds => _bounds[path] ??= finiteRect(path.getBounds());

  @override
  bool holds(Rect rect) => false;

  @override
  Rect? heldIn(Rect rect, double inset) => null;

  @override
  ui.EngineLayer push(
    ui.SceneBuilder builder,
    Clip behavior, {
    ui.EngineLayer? oldLayer,
  }) => builder.pushClipPath(
    path,
    clipBehavior: behavior,
    oldLayer: oldLayer is ui.ClipPathEngineLayer ? oldLayer : null,
  );

  @override
  void clipAndPaint(ClipContext context, Clip behavior, VoidCallback painter) =>
      context.clipPathAndPaint(path, behavior, bounds, painter);

  @override
  bool operator ==(Object other) =>
      other is PathClip && identical(other.path, path);

  @override
  int get hashCode => identityHashCode(path);
}
