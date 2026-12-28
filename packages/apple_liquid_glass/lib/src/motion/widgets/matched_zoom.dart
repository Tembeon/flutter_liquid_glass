import 'package:apple_liquid_glass/src/motion/widgets/copy.dart';
import 'package:apple_liquid_glass/src/motion/widgets/matched.dart';
import 'package:apple_liquid_glass/src/motion/widgets/matched_identity.dart';
import 'package:apple_liquid_glass/src/motion/widgets/source.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Which part of a zoom a [MatchedZoomScope] holds.
enum MatchedZoomPart() {
  /// The source, in its place on the page below.
  source,

  /// The source's look, which the zoom draws while it turns into the page.
  look,

  /// What the source zooms into.
  page,
}

/// The parts a zoom's source and its page share, such as a cover and a title:
/// each `Matched` of the [MatchedZoomPart.look] and the one of the same
/// identity in the [MatchedZoomPart.page] stand at one place, [progress] of
/// the way from the first to the second.
///
/// They follow the zoom wherever it is: on its springs, under a finger, and
/// back. The zoom's own cross-fade turns one into the other.
///
/// See also:
///
///  * [MatchedZoomScope], which puts the parts of a zoom in one.
final class MatchedZoom({
  /// How far the zoom has come: 0 at the source and 1 at the page, from
  /// where on the parts of the page stand where they are laid out.
  required final ValueListenable<double> progress,
}) {
  /// The shared parts of the zoom that stands at [progress].
  this;

  final Map<(MotionNamespace, Object), Set<RenderMatched>> _parts = {};
}

/// What a zoom does with the [RenderMatched] parts in it.
@internal
extension MatchedZoomInternal on MatchedZoom {
  /// [part] of the zoom comes in.
  void join(RenderMatched part) {
    (_parts[part.identity] ??= {}).add(part);
    _stir(part);
  }

  /// [part], which had [identity], goes.
  void leave(RenderMatched part, (MotionNamespace, Object) identity) {
    final parts = _parts[identity];
    if (parts == null || !parts.remove(part)) return;
    if (parts.isEmpty) _parts.remove(identity);
    _stir(part);
  }

  void _stir(RenderMatched part) {
    for (final other in _parts[part.identity] ?? const <RenderMatched>{}) {
      if (!identical(other, part)) other.scheduleResolve();
    }
  }

  /// Whether the zoom is on its way, so that its parts pair.
  bool get moves => progress.value < 1;

  /// Where [part] and the one it pairs with stand now, in global coordinates;
  /// null where it has none, or the zoom rests at the page.
  SourceGeometry? placeOf(RenderMatched part) {
    if (!moves) return null;
    final others = _parts[part.identity];
    if (others == null || others.length < 2) return null;
    RenderMatched? look;
    RenderMatched? page;
    for (final other in others) {
      if (!other.attached || !other.hasSize || other.absent) continue;
      other.zoomPart == MatchedZoomPart.look ? look = other : page = other;
    }
    if (look == null || page == null) return null;
    if (!identical(part, look) && !identical(part, page)) return null;
    final from = look.restGeometry();
    final to = page.restGeometry();
    final t = progress.value.clamp(0.0, 1.0);
    return SourceGeometry(
      rect: Rect.lerp(from.rect, to.rect, t)!,
      borderRadius: BorderRadius.lerp(from.borderRadius, to.borderRadius, t)!,
    );
  }
}

/// Puts [child] in a zoom out of [source], as the [part] it is.
///
/// A `Matched` in the source and one of the same identity in the page never
/// fly between the two by themselves: with a [zoom] they follow it, and each
/// is drawn in its own place once it rests.
///
/// `GlassZoomSource`, `GlassPageRoute`, `showGlassFullScreen` and
/// `showGlassSheet` have one around each part; a presentation of your own that
/// draws the look of its source puts them there itself. The look is a
/// [MotionCopy] of the source by that.
class const MatchedZoomScope({
  /// What the zoom grows out of.
  required final MotionSource source,

  /// Which part of the zoom [child] is.
  required final MatchedZoomPart part,

  /// The source, what is drawn of it, or the page.
  required final Widget child,

  /// The zoom, for the look and the page of one; null for the source.
  final MatchedZoom? zoom,
  super.key,
}) extends StatelessWidget {
  /// Puts [child] in the zoom as its [part].
  this
    : assert(
        part == MatchedZoomPart.source || zoom != null,
        'the look and the page of a zoom follow it',
      );

  /// The scope around [context], or null outside a zoom.
  static MatchedZoomScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ZoomPartScope>()?.scope;

  @override
  Widget build(BuildContext context) => _ZoomPartScope(
    scope: this,
    child: part == MatchedZoomPart.look ? MotionCopy(child: child) : child,
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<MotionSource>('source', source))
      ..add(EnumProperty<MatchedZoomPart>('part', part));
  }
}

class const _ZoomPartScope({
  required final MatchedZoomScope scope,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_ZoomPartScope oldWidget) =>
      !identical(scope.source, oldWidget.scope.source) ||
      !identical(scope.zoom, oldWidget.scope.zoom) ||
      scope.part != oldWidget.scope.part;
}
