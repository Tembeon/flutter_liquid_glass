import 'dart:ui' as ui;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/surfaces/clip.dart';
import 'package:apple_liquid_glass/src/surfaces/renderer_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/foundation.dart' show GlassFrame;
export 'package:apple_liquid_glass/motion/animation.dart' show MotionSelection;

/// What a renderer needs to draw a magnifier: what lies under the body of
/// [frame] at the place [lens] maps there, clipped to the body and faded
/// with its [GlassFrame.drawnOpacity].
///
/// UIKit: the content of a text loupe.
///
/// See also:
///
///  * [GlassMagnifier], the widget that asks a renderer for it.
///  * `GlassRenderer.buildMagnifier`, where a renderer draws it.
@immutable
final class const GlassMagnifierDetails({
  /// The frames of the body the magnifier fills.
  required final MotionSelection<GlassFrame> frame,

  /// The magnification, in the coordinates of the view: a point of the
  /// screen goes where it shows in the magnifier.
  required final MotionSelection<Matrix4> lens,

  /// Where the box [frame]'s frames are laid out in lies in the view, which
  /// [lens] counts.
  final Offset origin = Offset.zero,
}) {
  /// Describes a magnifier over the body of [frame] that shows what [lens]
  /// maps there.
  this;

  /// The filter that magnifies and fades what lies under the body now.
  ///
  /// It fades before it magnifies, which comes to the same pixels: Impeller's
  /// color matrix reads what it is given at the nearest pixel
  /// (flutter/flutter#196725), which would step every edge the matrix
  /// enlarged.
  ui.ImageFilter get filter => ui.ImageFilter.compose(
    outer: ui.ImageFilter.matrix(
      lens.value.storage,
      filterQuality: FilterQuality.high,
    ),
    inner: ColorFilter.matrix([
      ...[1, 0, 0, 0, 0],
      ...[0, 1, 0, 0, 0],
      ...[0, 0, 1, 0, 0],
      ...[0, 0, 0, frame.value.drawnOpacity, 0],
    ]),
  );

  /// How far past the body as drawn, in logical pixels, [filter] reads
  /// what lies under it now: the distance from the body to where [lens]
  /// takes its pixels from, both in the view, and the 2 pixels around each
  /// of them it samples.
  double get reach {
    final frame = this.frame.value;
    if (frame.bodyRect == null) return 0;
    final body = GlassBody.of(frame, Size.zero).drawnRect.shift(origin);
    final inverse = Matrix4.tryInvert(lens.value);
    if (inverse == null) return body.longestSide;
    final source = MatrixUtils.transformRect(inverse, body);
    return [
          body.left - source.left,
          source.right - body.right,
          body.top - source.top,
          source.bottom - body.bottom,
          0.0,
        ].reduce((a, b) => a > b ? a : b) +
        _sampled;
  }

  /// How far past a point [filter]'s high quality sampling reads, in
  /// logical pixels: a cubic's two pixels on each side, at a device pixel a
  /// logical one or finer.
  static const _sampled = 2.0;

  /// Clips to the body of [frame], following it.
  CustomClipper<Path> get clipper => GlassFrameClipper(frame);
}

/// What lies under [frame]'s body magnified as [lens] maps it, drawn by the
/// renderer above (`GlassRenderer.buildMagnifier`).
///
/// It shows what is painted before it: lay it over the page and under the
/// glass. [frame] and [lens] are asked before the first layout, so neither may
/// take the size or the place of a render box then.
///
/// See also:
///
///  * [GlassMagnifierDetails], what it hands the renderer.
///  * [FlatGlassMagnifier], the flat renderer's.
///  * [RawMagnifier], Flutter's magnifier, which draws no glass.
class const GlassMagnifier({
  /// The frames of the body.
  required final MotionSelection<GlassFrame> frame,

  /// The magnification, in the coordinates of the view: a point of the page
  /// goes where it shows in the magnifier.
  required final MotionSelection<Matrix4> lens,

  /// Where the box [frame]'s frames are laid out in lies in the view, which
  /// [lens] counts.
  final Offset origin = Offset.zero,
  super.key,
}) extends StatelessWidget {
  /// A magnifier over the body of [frame].
  this;

  @override
  Widget build(BuildContext context) =>
      GlassRendererScope.of(
        context,
      ).buildMagnifier(
        context,
        GlassMagnifierDetails(frame: frame, lens: lens, origin: origin),
      );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<MotionSelection<GlassFrame>>('frame', frame))
      ..add(DiagnosticsProperty<MotionSelection<Matrix4>>('lens', lens))
      ..add(
        DiagnosticsProperty<Offset>(
          'origin',
          origin,
          defaultValue: Offset.zero,
        ),
      );
  }
}

/// The flat renderer's magnifier: a backdrop filter of its own, whose
/// magnification counts from the view's corner wherever it stands, in a row of
/// a list too.
///
/// See also:
///
///  * [GlassMagnifier], which asks the renderer above.
///  * [GlassMagnifierDetails], what it draws.
class const FlatGlassMagnifier({
  /// What to magnify.
  required final GlassMagnifierDetails details,
  super.key,
}) extends StatelessWidget {
  /// The magnifier [details] describes.
  this;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: details.clipper,
    child: _FromView(
      child: MotionDriven(
        // Reads past the renderer: the flat renderer draws no glass, so its
        // loupe reads the backdrop itself, once while it shows.
        template: () => BackdropFilter(filter: details.filter),
        child: const SizedBox.expand(),
      ),
    ),
  );
}

/// Draws its child, a filter that fills the clip around it, as if no layer
/// above had moved: Impeller counts the matrix of a backdrop filter from the
/// view's corner on a canvas that did not move, and from where the filter's
/// pass begins on one that did.
class const _FromView({required super.child})
    extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFromView();
}

class _RenderFromView() extends RenderProxyBox {
  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final layer = switch (this.layer) {
      final _FromViewLayer layer => layer,
      _ => _FromViewLayer(),
    };
    this.layer = layer;
    context.pushLayer(layer, super.paint, Offset.zero);
  }
}

class _FromViewLayer() extends ContainerLayer {
  // A layer above moves without a paint here, as in a list that scrolls.
  @override
  bool get alwaysNeedsAddToScene => true;

  // Where the layers above bring a point of this one, in the coordinates of
  // the root's: its own transform is the view's pixel ratio.
  Matrix4 get _moved {
    final above = <ContainerLayer>[];
    for (var layer = parent; layer?.parent != null; layer = layer.parent) {
      above.add(layer!);
    }
    final moved = Matrix4.identity();
    for (var i = above.length - 1; i >= 0; i--) {
      above[i].applyTransform(i == 0 ? this : above[i - 1], moved);
    }
    return moved;
  }

  @override
  void applyTransform(Layer? child, Matrix4 transform) {
    if (Matrix4.tryInvert(_moved) case final back?) transform.multiply(back);
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    final back = Matrix4.tryInvert(_moved);
    // Nothing shows through a plane that is flat to the eye.
    if (back == null) {
      engineLayer = null;
      return;
    }
    engineLayer = builder.pushTransform(
      back.storage,
      oldLayer: engineLayer as ui.TransformEngineLayer?,
    );
    addChildrenToScene(builder);
    builder.pop();
  }
}
