import 'package:apple_liquid_glass/motion/animation.dart'
    show PresentedProgress;
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/motion/presentation/route.dart'
    show PresentationRouteMixin, motionOf;
import 'package:apple_liquid_glass/src/motion/presentation/shell.dart'
    show topRouteOf;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/animation.dart' show SourceGeometry;

/// A render object that draws a page in an outline of its own as the page comes
/// and goes, such as the card of one that slides or the container of one that
/// grows.
///
/// What shows from the page below goes under the page that comes, also where it
/// shows on an overlay above both, as the menu of a page in a tab does: it is
/// cut along [solid] and as faint as [faded] says. A page whose render objects
/// tell of no outline covers what it fills, wherever its transition moves it,
/// and one that is drawn by its motion alone, by how far a [PresentedProgress]
/// is.
///
/// See also:
///
///  * `PresentationPortal`, which asks for it.
///  * `PresentationPageRoute`, the route of a page that moves by itself.
///  * [MotionVeil], what fades a child on the way.
abstract interface class const PresentationOutline() {
  /// Creates an outline.
  this;

  /// Where the page hides all that lies below it now, with its corners, in the
  /// coordinates of this render object; null where it does so nowhere, as one
  /// that fades in.
  SourceGeometry? get solid;

  /// How far the page has faded in beside [solid], from 0, where it fades over
  /// nothing there, to 1.
  double get faded;
}

/// Cuts what a portal shows along the pages that come over the portal's own.
///
/// The portal shows over all pages of a navigator inside the one of its
/// overlay, as each tab has one. A page that comes there over the portal's own
/// lies under what the portal shows, and the close of a menu would play on top
/// of it.
@internal
class const UnderPages({
  /// The pages the portal stands in, each the top one of its navigator as the
  /// portal presented.
  required final ValueGetter<Iterable<ModalRoute<Object?>>> pages,

  /// The portal's place, null once it has gone and what showed fades out.
  required final ValueGetter<RenderObject?> place,

  /// The overlay the portal shows on, which holds [child] too.
  required final ValueGetter<RenderObject?> overlay,
  super.child,
  super.key,
}) extends SingleChildRenderObjectWidget {
  /// Puts [child] under the pages that come over [pages].
  this;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderUnderPages(pages, place, overlay);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    final under = renderObject as _RenderUnderPages;
    under.pages = pages;
    under.place = place;
    under.overlay = overlay;
  }
}

class _RenderUnderPages(
  var ValueGetter<Iterable<ModalRoute<Object?>>> pages,
  var ValueGetter<RenderObject?> place,
  var ValueGetter<RenderObject?> overlay,
) extends RenderProxyBox with MotionResolveHost {
  final List<_PageOver> _over = [];
  List<_Cover> _covers = const [];

  // Whether what comes over each of the pages lies below the overlay, as it was
  // found with the portal's place in the page.
  final Map<ModalRoute<Object?>, bool> _below = {};

  final _fade = LayerHandle<MotionTransitionLayer>();
  final _clip = LayerHandle<ClipPathLayer>();

  @override
  bool get resolvesEveryFrame => !listEquals(_look(), _covers);

  @override
  void resolve() {
    final composited = alwaysNeedsCompositing;
    _covers = _look();
    if (alwaysNeedsCompositing != composited) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  List<_Cover> _look() {
    _over.removeWhere((over) => over.isGone);
    for (final page in pages()) {
      if (!_isBelow(page)) continue;
      final over = _pageOver(page);
      if (over == null || _over.any((it) => identical(it.page, over))) continue;
      _over.add(_PageOver(over));
    }
    return [for (final over in _over) ?over.coverIn(this, overlay())];
  }

  // A page on its way stays over [page] as it is popped, and as another comes
  // over both: the navigator tells of the top one alone.
  static PageRoute<Object?>? _pageOver(ModalRoute<Object?> page) {
    final navigator = page.navigator;
    if (navigator == null || page.isCurrent) return null;
    final top = topRouteOf(navigator);
    if (top is! PageRoute<Object?> || !top.opaque) return null;
    // Where [page] was popped, the page it uncovers is on top.
    final popped = switch (page.animation?.status) {
      AnimationStatus.reverse || AnimationStatus.dismissed => true,
      _ => false,
    };
    return popped && top.animation?.status != AnimationStatus.forward
        ? null
        : top;
  }

  // Not where the place is not drawn in [page], as that of a bar over all
  // pages, and not in a navigator whose pages cover the overlay by themselves:
  // the one that has it, and those around it.
  bool _isBelow(ModalRoute<Object?> page) {
    if (_below[page] case final below?) return below;
    final overlay = this.overlay();
    var at = place();
    if (at == null || overlay == null || !page.isActive) return false;
    bool rises(RenderObject? to) {
      while (at != null && !identical(at, to)) {
        at = at!.parent;
      }
      return at != null;
    }

    return _below[page] =
        rises(page.subtreeContext?.findRenderObject()) &&
        rises(page.navigator?.overlay?.context.findRenderObject()) &&
        !identical(at, overlay) &&
        rises(overlay);
  }

  // How much of the child the pages that fade in leave to be seen, in the whole
  // of it.
  //
  // NEAR: under such a page it would go where the page comes in alone, and what
  // iOS shows beside it is not measured.
  double get _left {
    var left = 1.0;
    for (final cover in _covers) {
      left *= 1 - cover.faded;
    }
    return left;
  }

  // Null where nothing covers the child.
  Path? get _uncovered {
    Path? uncovered;
    final stage = Offset.zero & size;
    for (final (:solid, faded: _, :within) in _covers) {
      if (solid == null) continue;
      final seen = solid.rect.intersect(stage);
      if (!seen.overlaps(within)) continue;
      final page = Path()
        ..addRSuperellipse(solid.borderRadius.toRSuperellipse(solid.rect));
      uncovered = Path.combine(
        PathOperation.difference,
        uncovered ?? (Path()..addRect(stage)),
        within.expandToInclude(seen) == within
            ? page
            : Path.combine(
                PathOperation.intersect,
                page,
                Path()..addRect(within),
              ),
      );
    }
    return uncovered;
  }

  @override
  bool get alwaysNeedsCompositing {
    final left = _left;
    return left > 0 && left < 1;
  }

  @override
  bool paintsChild(RenderBox child) => _left > 0;

  @override
  void dispose() {
    _fade.layer = null;
    _clip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final left = _left;
    if (left <= 0) {
      _fade.layer = null;
      _clip.layer = null;
      return;
    }
    if (left >= 1) {
      _fade.layer = null;
      return _paintUncovered(context, offset);
    }
    final fade = _fade.layer ??= MotionTransitionLayer();
    fade.update(transform: null, clip: null, opacity: left, blur: 0);
    context.pushLayer(fade, _paintUncovered, offset);
  }

  void _paintUncovered(PaintingContext context, Offset offset) {
    final uncovered = _uncovered;
    if (uncovered == null) {
      _clip.layer = null;
      return super.paint(context, offset);
    }
    _clip.layer = context.pushClipPath(
      needsCompositing,
      offset,
      Offset.zero & size,
      uncovered,
      super.paint,
      oldLayer: _clip.layer,
    );
  }
}

/// What a page covers, as its [PresentationOutline] tells, and the bounds of
/// the navigator that shows it.
typedef _Cover = ({SourceGeometry? solid, double faded, Rect within});

/// A page that came over the portal's, until it has gone.
final class _PageOver(final PageRoute<Object?> page) {
  // One that came in as a whole by degrees has taken over all that lay below,
  // also what lies beside it once it is there.
  bool _fades = false;

  // Held, as the page leaves the tree a frame before its context tells.
  RenderObject? _content;

  bool get isGone => !page.isActive && !(_content?.attached ?? false);

  // What it covers of [stage], which [overlay] holds as it holds the page.
  _Cover? coverIn(RenderBox stage, RenderObject? overlay) {
    final content = _content ??= page.subtreeContext?.findRenderObject();
    if (content is! RenderBox || !content.attached || !content.hasSize) {
      return null;
    }
    final ground = page.navigator?.overlay?.context.findRenderObject();
    if (ground is! RenderBox) return null;
    final onStage = stage.getTransformTo(overlay);
    if (onStage.invert() == 0) return null;
    var opacity = 1.0;
    RenderObject child = content;
    for (
      var at = content.parent;
      at != null && !identical(at, ground);
      at = at.parent
    ) {
      opacity *= MotionVeil.fadeBy(at, child);
      child = at;
    }
    var box = content;
    // The page of any other route is what its transition moves.
    if (page is PresentationRouteMixin) {
      while (box is! PresentationOutline) {
        final inner = _filling(box);
        if (inner == null) break;
        opacity *= MotionVeil.fadeBy(box, inner);
        box = inner;
      }
    }
    if (opacity < 1) _fades = true;
    final (solid, faded) = switch (box) {
      _ when _fades => (null, opacity),
      final PresentationOutline outlined => (outlined.solid, outlined.faded),
      _ when _comes && box.getTransformTo(content).isIdentity() => (
        null,
        _progress,
      ),
      _ => (SourceGeometry(rect: Offset.zero & box.size), 0.0),
    };
    return (
      solid: solid?.transformed(
        onStage.multiplied(box.getTransformTo(overlay)),
      ),
      faded: faded,
      within: MatrixUtils.transformRect(
        onStage.multiplied(ground.getTransformTo(overlay)),
        Offset.zero & ground.size,
      ),
    );
  }

  // Whether the page is on its way by a motion its content draws.
  bool get _comes =>
      page is PresentationRouteMixin &&
      page.animation?.status != AnimationStatus.completed;

  double get _progress => switch (page) {
    final PresentationRouteMixin<Object?> route => switch (motionOf(route)) {
      final PresentedProgress motion => motion.opacity,
      _ => 0,
    },
    _ => 0,
  };

  // The one child of [box], where it fills it.
  static RenderBox? _filling(RenderBox box) {
    final children = <RenderObject>[];
    box.visitChildren(children.add);
    return switch (children) {
      [final RenderBox child] when child.hasSize && child.size == box.size =>
        child,
      _ => null,
    };
  }
}
