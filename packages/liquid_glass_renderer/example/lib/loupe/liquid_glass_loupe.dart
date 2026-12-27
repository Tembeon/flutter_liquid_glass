import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

/// Connects a [LiquidGlassLoupe] to the [LiquidGlassLoupeSource] whose
/// content it magnifies.
///
/// Create one per source, like a [LayerLink], and pass it to both widgets.
class LiquidGlassLoupeLink {
  _RenderLiquidGlassLoupeSource? _source;

  /// Whether a [LiquidGlassLoupeSource] is currently attached.
  bool get hasSource => _source != null;
}

/// Marks the content that [LiquidGlassLoupe]s with the same [link] magnify.
///
/// The child becomes a repaint boundary. Loupes must paint after it, for
/// example above it in a [Stack], and must not be inside it.
class LiquidGlassLoupeSource extends SingleChildRenderObjectWidget {
  /// Creates a loupe source for [child].
  const LiquidGlassLoupeSource({
    required this.link,
    required super.child,
    super.key,
  });

  /// The link that loupes use to find this source.
  final LiquidGlassLoupeLink link;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLiquidGlassLoupeSource(link);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderLiquidGlassLoupeSource).link = link;
  }
}

/// A liquid glass magnifier, like the iOS 27 text-selection loupe.
///
/// The loupe re-renders the source content under the lens at
/// [magnification] times the size it has on the screen instead of enlarging
/// the backdrop the glass captured, so text and vector content stay sharp,
/// also where the source is scaled or turned. The
/// glass then refracts and lights that magnified content like any other
/// backdrop.
///
/// This is example code, not part of `liquid_glass_renderer`: it composes the
/// renderer's public [LiquidGlass], on a [LiquidGlassLayer] of its own, with
/// Flutter's layer API ([ContainerLayer.buildScene]). Copy it into an app to
/// use it.
///
/// Only the region under the lens is re-rendered, once per composited frame
/// while the loupe is shown.
///
/// ```dart
/// final link = LiquidGlassLoupeLink();
///
/// Stack(
///   children: [
///     LiquidGlassLoupeSource(link: link, child: content),
///     Positioned(
///       left: x,
///       top: y,
///       child: LiquidGlassLoupe(link: link),
///     ),
///   ],
/// );
/// ```
class LiquidGlassLoupe extends StatelessWidget {
  /// Creates a loupe that magnifies the content of [link]'s source.
  const LiquidGlassLoupe({
    required this.link,
    super.key,
    this.size = const Size(116, 86),
    this.shape,
    this.magnification = 1.25,
    this.focalPointOffset = Offset.zero,
    this.settings = defaultSettings,
    this.child,
  }) : assert(magnification > 0, 'magnification must be positive');

  /// The glass of the iOS 27 loupe (Reduce Motion off): a clear lens with a
  /// narrow bevel (8 pt wide, 34.5 pt at the edge, measured on the magnified
  /// content), slight dispersion that bends blue more than red, no frost,
  /// and a plain face with a hairline rim.
  static const LiquidGlassSettings defaultSettings = LiquidGlassSettings.custom(
    colorModel: LiquidGlassColorModel.direct(contourStrength: 0.08),
    refractionHeight: 8,
    refractionAmount: 34.5,
    lens: LiquidGlassLens(dispersion: -0.06),
    blur: 0,
  );

  /// The source whose content is magnified.
  final LiquidGlassLoupeLink link;

  /// The size of the lens. The iOS 27 loupe measures 116 × 86.
  final Size size;

  /// The lens shape. Defaults to a capsule, as on iOS 27.
  final LiquidShape? shape;

  /// How much the source content is enlarged beyond its size on the screen.
  /// The iOS 27 loupe measures `1.25`.
  final double magnification;

  /// Offset from the lens center to the source point shown at the center,
  /// as in [RawMagnifier.focalPointOffset]. The iOS 27 loupe floats above
  /// the touch point and shows it: `Offset(0, 75)` there.
  final Offset focalPointOffset;

  /// The glass of the lens, drawn at the slider's Clear end: the iOS 27
  /// loupe is identical at every Liquid Glass slider position.
  final LiquidGlassSettings settings;

  /// Optional foreground painted above the glass.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final lensShape =
        shape ?? LiquidRoundedRectangle(radius: size.shortestSide / 2);
    return SizedBox.fromSize(
      size: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _LoupeContent(
            link: link,
            shape: lensShape,
            magnification: magnification,
            focalPointOffset: focalPointOffset,
            devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
          ),
          LiquidGlassTheme.merge(
            sliderPosition: 0,
            child: LiquidGlassLayer(
              settings: settings,
              child: LiquidGlass(
                shape: lensShape,
                child: child ?? const SizedBox.expand(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RenderLiquidGlassLoupeSource extends RenderProxyBox {
  _RenderLiquidGlassLoupeSource(this._link);

  LiquidGlassLoupeLink get link => _link;
  LiquidGlassLoupeLink _link;
  set link(LiquidGlassLoupeLink value) {
    if (identical(value, _link)) return;
    if (attached && identical(_link._source, this)) _link._source = null;
    _link = value;
    if (attached) _link._source = this;
  }

  @override
  bool get isRepaintBoundary => true;

  OffsetLayer? get sourceLayer => layer as OffsetLayer?;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _link._source = this;
  }

  @override
  void detach() {
    if (identical(_link._source, this)) _link._source = null;
    super.detach();
  }
}

class _LoupeContent extends LeafRenderObjectWidget {
  const _LoupeContent({
    required this.link,
    required this.shape,
    required this.magnification,
    required this.focalPointOffset,
    required this.devicePixelRatio,
  });

  final LiquidGlassLoupeLink link;
  final LiquidShape shape;
  final double magnification;
  final Offset focalPointOffset;
  final double devicePixelRatio;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLoupeContent(
    link: link,
    shape: shape,
    magnification: magnification,
    focalPointOffset: focalPointOffset,
    devicePixelRatio: devicePixelRatio,
  );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLoupeContent renderObject,
  ) {
    renderObject
      ..link = link
      ..shape = shape
      ..magnification = magnification
      ..focalPointOffset = focalPointOffset
      ..devicePixelRatio = devicePixelRatio;
  }
}

class _RenderLoupeContent extends RenderBox {
  _RenderLoupeContent({
    required this._link,
    required this._shape,
    required this._magnification,
    required this._focalPointOffset,
    required this._devicePixelRatio,
  });

  LiquidGlassLoupeLink get link => _link;
  LiquidGlassLoupeLink _link;
  set link(LiquidGlassLoupeLink value) {
    if (identical(value, _link)) return;
    _link = value;
    markNeedsPaint();
  }

  LiquidShape get shape => _shape;
  LiquidShape _shape;
  set shape(LiquidShape value) {
    if (value == _shape) return;
    _shape = value;
    markNeedsPaint();
  }

  double get magnification => _magnification;
  double _magnification;
  set magnification(double value) {
    if (value == _magnification) return;
    _magnification = value;
    markNeedsPaint();
  }

  Offset get focalPointOffset => _focalPointOffset;
  Offset _focalPointOffset;
  set focalPointOffset(Offset value) {
    if (value == _focalPointOffset) return;
    _focalPointOffset = value;
    markNeedsPaint();
  }

  double get devicePixelRatio => _devicePixelRatio;
  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  final _layerHandle = LayerHandle<_LoupeContentLayer>();

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final source = _link._source;
    if (source == null || !source.attached || !source.hasSize) {
      _layerHandle.layer = null;
      return;
    }
    assert(
      !_isDescendantOf(source),
      'A LiquidGlassLoupe cannot magnify a LiquidGlassLoupeSource that '
      'contains it.',
    );
    final lens = offset & size;
    context.addLayer(
      (_layerHandle.layer ??= _LoupeContentLayer(this))
        ..source = source
        ..lens = lens
        ..clip = _shape.getOuterPath(lens)
        ..pixelRatio = _devicePixelRatio,
    );
  }

  /// Maps [source] to where the lens shows it, or null where the loupe is
  /// squeezed flat.
  Matrix4? _toLens(RenderBox source) {
    // Not source.getTransformTo(this): that is right only for an ancestor.
    final toLoupe = Matrix4.tryInvert(getTransformTo(null));
    if (toLoupe == null) return null;
    final center = size.center(Offset.zero);
    final focalPoint = center + _focalPointOffset;
    return Matrix4.translationValues(center.dx, center.dy, 0)
      ..scaleByDouble(_magnification, _magnification, 1, 1)
      ..translateByDouble(-focalPoint.dx, -focalPoint.dy, 0, 1)
      ..multiply(toLoupe)
      ..multiply(source.getTransformTo(null));
  }

  bool _isDescendantOf(RenderObject ancestor) {
    for (var node = parent; node != null; node = node.parent) {
      if (identical(node, ancestor)) return true;
    }
    return false;
  }

  @override
  void dispose() {
    _layerHandle.layer = null;
    super.dispose();
  }
}

/// Re-renders the source region under the lens when the scene is built, so
/// the content is complete and current for this frame, and lies where the
/// frame shows it: the source can move without the loupe painting.
class _LoupeContentLayer extends Layer {
  _LoupeContentLayer(this._loupe);

  final _RenderLoupeContent _loupe;
  _RenderLiquidGlassLoupeSource? source;
  Rect lens = Rect.zero;
  Path clip = Path();
  double pixelRatio = 1;

  ui.Image? _image;
  ui.Picture? _picture;

  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  void addToScene(ui.SceneBuilder builder) {
    final source = this.source;
    final sourceLayer = source?.sourceLayer;
    if (source == null ||
        !source.attached ||
        !_loupe.attached ||
        sourceLayer == null ||
        !sourceLayer.attached ||
        lens.isEmpty) {
      return;
    }
    final toLens = _loupe._toLens(source);
    if (toLens == null) return;
    final toImage = Matrix4.diagonal3Values(pixelRatio, pixelRatio, 1)
      ..multiply(toLens)
      ..translateByDouble(-sourceLayer.offset.dx, -sourceLayer.offset.dy, 0, 1);
    final scene = sourceLayer.buildScene(
      ui.SceneBuilder()..pushTransform(toImage.storage),
    );
    final image = scene.toImageSync(
      (lens.width * pixelRatio).ceil(),
      (lens.height * pixelRatio).ceil(),
    );
    scene.dispose();
    final pixels = Size(image.width.toDouble(), image.height.toDouble());
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      ..clipPath(clip)
      ..drawImageRect(
        image,
        Offset.zero & pixels,
        lens.topLeft & pixels / pixelRatio,
        Paint()..filterQuality = FilterQuality.low,
      );
    final picture = recorder.endRecording();
    builder.addPicture(Offset.zero, picture);
    _release();
    _image = image;
    _picture = picture;
  }

  void _release() {
    _picture?.dispose();
    _image?.dispose();
    _picture = null;
    _image = null;
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }
}
