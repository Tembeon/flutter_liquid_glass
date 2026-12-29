import 'package:apple_liquid_glass/motion/animation.dart'
    show Presented, PresentedProgress, Sourced;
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
/// cut along [solid] and as faint as [faded] says. Its dim lies over the whole
/// overlay, the page and the bars above it included, and goes by itself. Only
/// the [container] of a page whose motion is [Sourced] stays clear of it: that
/// one begins as what the menu lifted, above the dim.
///
/// A page whose render objects tell of no outline covers what it fills,
/// wherever its transition moves it, and one that is drawn by its motion alone,
/// by how far a [PresentedProgress] is.
///
/// See also:
///
///  * `PresentationPortal`, which asks for it.
///  * `PresentationPageRoute`, the route of a page that moves by itself.
///  * [MotionVeil], what fades a child on the way.
abstract interface class const PresentationOutline() {
  /// Creates an outline.
  this;

  /// Where the page is now, with its corners, in the coordinates of this render
  /// object; null where nothing sets it apart, as one that fades in in its
  /// place.
  SourceGeometry? get container;

  /// The part of [container] where the page hides all that lies below it now;
  /// null where it does so nowhere.
  SourceGeometry? get solid;

  /// How far the page has faded in beside [solid], from 0, where it fades over
  /// nothing there, to 1.
  double get faded;
}

/// Shows the [content] of a portal over its [dim], and puts it under the pages
/// that come over the portal's own.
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

  /// The overlay the portal shows on, which holds this too.
  required final ValueGetter<RenderObject?> overlay,

  /// What the portal shows over the dim, and takes every touch with.
  required final Widget content,

  /// What dims the page, or null for nothing.
  final Widget? dim,
  super.key,
}) extends SlottedMultiChildRenderObjectWidget<PortalPart, RenderBox> {
  /// Puts [content] under the pages that come over [pages].
  this;

  @override
  Iterable<PortalPart> get slots => PortalPart.values;

  @override
  Widget? childForSlot(PortalPart slot) => switch (slot) {
    PortalPart.dim => dim,
    PortalPart.content => content,
  };

  @override
  SlottedContainerRenderObjectMixin<PortalPart, RenderBox> createRenderObject(
    BuildContext context,
  ) => _RenderUnderPages(pages, place, overlay);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    final under = renderObject as _RenderUnderPages;
    under.pages = pages;
    under.place = place;
    under.overlay = overlay;
  }
}

/// The parts of what a portal shows, from the back.
@internal
enum PortalPart() {
  /// What dims the page.
  dim,

  /// What shows over the dim.
  content,
}

class _RenderUnderPages(
  var ValueGetter<Iterable<ModalRoute<Object?>>> pages,
  var ValueGetter<RenderObject?> place,
  var ValueGetter<RenderObject?> overlay,
) extends RenderBox
    with
        SlottedContainerRenderObjectMixin<PortalPart, RenderBox>,
        MotionResolveHost {
  final List<_PageOver> _over = [];
  List<_Cover> _covers = const [];

  // Whether what comes over each of the pages lies below the overlay, as it was
  // found with the portal's place in the page.
  final Map<ModalRoute<Object?>, bool> _below = {};

  final _fade = LayerHandle<MotionTransitionLayer>();
  final _clip = LayerHandle<ClipPathLayer>();
  final _dimClip = LayerHandle<ClipPathLayer>();

  @override
  Iterable<RenderBox> get children => [
    for (final part in PortalPart.values) ?childForSlot(part),
  ];

  @override
  bool get resolvesEveryFrame => !listEquals(_look(), _covers);

  @override
  void resolve() {
    _covers = _look();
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

  // How much of the content the pages that fade in leave to be seen, in the
  // whole of it.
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

  // What the part of each page that [of] tells leaves of this box, or null
  // where that is all of it.
  Path? _beside(SourceGeometry? Function(_Cover cover) of) {
    Path? beside;
    final stage = Offset.zero & size;
    for (final cover in _covers) {
      final page = of(cover);
      if (page == null) continue;
      final within = cover.within;
      final seen = page.rect.intersect(stage);
      if (!seen.overlaps(within)) continue;
      final outline = Path()
        ..addRSuperellipse(page.borderRadius.toRSuperellipse(page.rect));
      beside = Path.combine(
        PathOperation.difference,
        beside ?? (Path()..addRect(stage)),
        within.expandToInclude(seen) == within
            ? outline
            : Path.combine(
                PathOperation.intersect,
                outline,
                Path()..addRect(within),
              ),
      );
    }
    return beside;
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    for (final child in children) {
      child.layout(BoxConstraints.tight(size));
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      childForSlot(PortalPart.content)?.hitTest(result, position: position) ??
      false;

  // The portal paints in its overlay's layer, where each frame of a motion
  // would paint all that lies there again, the app's ground included, and all
  // glass would read it anew.
  @override
  bool get isRepaintBoundary => true;

  @override
  bool paintsChild(RenderBox child) =>
      child == childForSlot(PortalPart.dim) || _left > 0;

  @override
  void dispose() {
    _fade.layer = null;
    _clip.layer = null;
    _dimClip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (childForSlot(PortalPart.dim) case final dim?) {
      _paintBeside(context, offset, dim, _dimClip, (cover) => cover.grown);
    }
    final content = childForSlot(PortalPart.content);
    final left = _left;
    if (content == null || left <= 0) {
      _fade.layer = null;
      _clip.layer = null;
      return;
    }
    void uncovered(PaintingContext context, Offset offset) => _paintBeside(
      context,
      offset,
      content,
      _clip,
      (cover) => cover.solid,
    );
    if (left >= 1) {
      _fade.layer = null;
      return uncovered(context, offset);
    }
    final fade = _fade.layer ??= MotionTransitionLayer();
    fade.update(transform: null, clip: null, opacity: left, blur: 0);
    context.pushLayer(fade, uncovered, offset);
  }

  void _paintBeside(
    PaintingContext context,
    Offset offset,
    RenderBox child,
    LayerHandle<ClipPathLayer> clip,
    SourceGeometry? Function(_Cover cover) of,
  ) {
    void whole(PaintingContext context, Offset offset) =>
        context.paintChild(child, offset);
    final beside = _beside(of);
    if (beside == null) {
      clip.layer = null;
      return whole(context, offset);
    }
    clip.layer = context.pushClipPath(
      needsCompositing,
      offset,
      Offset.zero & size,
      beside,
      whole,
      oldLayer: clip.layer,
    );
  }
}

/// What a page covers, as its [PresentationOutline] tells, all of it where it
/// grows out of a source, and the bounds of the navigator that shows it.
typedef _Cover = ({
  SourceGeometry? grown,
  SourceGeometry? solid,
  double faded,
  Rect within,
});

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
    final (grown, solid, faded) = switch (box) {
      _ when _fades => (null, null, opacity),
      final PresentationOutline outlined => (
        _grows ? outlined.container : null,
        outlined.solid,
        outlined.faded,
      ),
      _ when _comes && box.getTransformTo(content).isIdentity() => (
        null,
        null,
        _progress,
      ),
      _ => (null, SourceGeometry(rect: Offset.zero & box.size), 0.0),
    };
    final placed = onStage.multiplied(box.getTransformTo(overlay));
    return (
      grown: grown?.transformed(placed),
      solid: solid?.transformed(placed),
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

  Presented? get _motion => switch (page) {
    final PresentationRouteMixin<Object?> route => motionOf(route),
    _ => null,
  };

  bool get _grows => _motion is Sourced;

  double get _progress => switch (_motion) {
    final PresentedProgress motion => motion.opacity,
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
