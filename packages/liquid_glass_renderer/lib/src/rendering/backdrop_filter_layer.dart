import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/frost_dissolve.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_backdrop_effect.dart';
import 'package:liquid_glass_renderer/src/painting/rect_scaling.dart';
import 'package:liquid_glass_renderer/src/painting/view_pixels.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_frames.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_site.dart';
import 'package:liquid_glass_renderer/src/rendering/held_clips.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_filter.dart';

/// A backdrop filter of [effect] over [clip].
///
/// Without the frame's composer it reads its backdrop as a
/// [BackdropFilterLayer] does. Where the app installed the composer
/// (`installLiquidGlassComposer`, from `composer.dart`), it filters a copy of
/// what is painted under it wherever the composer can draw those layers
/// again, so a frame whose backdrop effects all draw from copies keeps clear
/// of the offscreen pass Impeller renders a whole frame in for any backdrop
/// filter, and of its split at every read. A frost the shader can draw
/// ([LiquidGlassFilterEffect.frost] or a band), composited with
/// [BlendMode.srcOver], is drawn over the copy unblurred in the frame itself
/// and frosted as it is drawn; an app's shader
/// ([LiquidGlassFilterEffect.shader]) or color filter (a [ui.ColorFilter]
/// as [LiquidGlassFilterEffect.image]), composited the same way, filters the
/// copy in the frame while what lies under it moves and an image of it while
/// it rests; any other copy is drawn into a small image, filtered as the
/// backdrop would be, which serves later frames while those layers are
/// unchanged. Under a texture, a platform view, a backdrop filter
/// or a layer type the copy cannot draw (see `LiquidGlassUnderlay`) it reads
/// the backdrop.
///
/// The filter applies to the screen-aligned backdrop: under a transform that
/// scales or turns the layer, it reads the backdrop.
///
/// A shader of the app's ([LiquidGlassFilterEffect.shader]) is given the
/// clip on the screen as its rect wherever it reads the backdrop, the
/// backdrop's fragments taken as the screen's device pixels; the layer is
/// added again whenever that rect moves.
///
/// The render object that holds the layer mixes in
/// [LiquidGlassBackdropFilterHost].
class LiquidGlassBackdropFilterLayer extends ContainerLayer {
  /// Creates the layer that draws [effect] over what lies under [clip],
  /// composited by [blendMode].
  LiquidGlassBackdropFilterLayer({
    required this._effect,
    required this._clip,
    this._blendMode = BlendMode.srcOver,
  }) {
    _resolve();
  }

  /// What the layer does to what lies under [clip].
  ///
  /// Where the frame's composer is installed, the children of a band
  /// ([LiquidGlassFrostBand]) are left out of the frames in which glass over
  /// the band draws it in its own filter.
  LiquidGlassBackdropEffect get effect => _effect;
  LiquidGlassBackdropEffect _effect;
  set effect(LiquidGlassBackdropEffect value) {
    if (value == _effect) return;
    final dissolve = _dissolve;
    final leftBackdrop = _leavesBackdrop;
    _effect = value;
    final changed = _resolve() || _dissolve != dissolve;
    // A layer that leaves its backdrop adds its children alone, whatever
    // fade its band steps through.
    if (changed && !(leftBackdrop && _leavesBackdrop)) markNeedsAddToScene();
  }

  /// How the filtered backdrop composites over the backdrop, as
  /// [BackdropFilterLayer.blendMode] does.
  ///
  /// A band's frost dissolves only with [BlendMode.srcOver]. Where the frame's
  /// composer is installed, glass draws a band in its own filter only with
  /// it too, and a copy drawn in the filter's place holds the backdrop's own
  /// alpha and composites as [BlendMode.srcOver]: under a fractional
  /// opacity, whose pass starts empty, the filter's mode would find nothing
  /// to draw over.
  BlendMode get blendMode => _blendMode;
  BlendMode _blendMode;
  set blendMode(BlendMode value) {
    if (value == _blendMode) return;
    _blendMode = value;
    markNeedsAddToScene();
  }

  /// The backdrop this layer's read shares with every other read of the
  /// key, as [BackdropFilterLayer.backdropKey] shares one: Impeller takes the
  /// backdrop once, at the first read of the key in the frame, so a later
  /// read of it does not see what was painted after that one. Null for a
  /// backdrop of its own.
  ///
  /// Where the frame's composer is installed, its plan decides which reads
  /// share a backdrop, and this key goes unused.
  BackdropKey? get backdropKey => _backdropKey;
  BackdropKey? _backdropKey;
  set backdropKey(BackdropKey? value) {
    if (value == _backdropKey) return;
    _backdropKey = value;
    if (_standIn == null) markNeedsAddToScene();
  }

  // The backdrop the composer's plan has the read share this frame.
  BackdropKey? _plannedKey;

  void _sharePlannedBackdrop(BackdropKey? key) {
    if (key == _plannedKey) return;
    _plannedKey = key;
    markNeedsAddToScene();
  }

  // The read of the backdrop, which only a [BackdropFilterLayer] can key.
  final _read = LayerHandle<_BackdropRead>();

  // Under the read, where a band's mask narrows its blur: reads of the same
  // backdrop blurred by finer shares of the band's sigma ([_stops]), finest
  // first, which the reads over each mix with row by row.
  final _narrowReads = <LayerHandle<_BackdropRead>>[];

  // The backdrop the reads share where the layer has none to share.
  BackdropKey? _sharedKey;

  // The narrow reads' filters, the shares of the sigma they blur by, the
  // whole last, and what they were made for.
  List<ui.ImageFilter?> _narrowFilters = const [];
  List<double> _stops = const [1];
  Object? _narrowKey;

  /// Where the filter applies, in this layer's coordinates.
  Rect get clip => _clip;
  Rect _clip;
  set clip(Rect value) {
    if (value == _clip) return;
    _clip = value;
    markNeedsAddToScene();
  }

  double _devicePixelRatio = 1;

  // The filter that reads the backdrop: an app's shader is made for where
  // the layer lies on the screen, which [_prepare] takes.
  ui.ImageFilter get _imageFilter {
    if (_effect case final LiquidGlassShaderFilterEffect shader) {
      assert(
        _shaderRect != null,
        "A shader filter layer is prepared by its view's GlassFrames before "
        'it is added to a scene.',
      );
      return _shaderFilter.of(shader, _shaderRect!);
    }
    return _resolved!.filter;
  }

  // What [effect] comes to at this view's pixel ratio: the filter that reads
  // the backdrop, the frost a shader may draw over a copy instead, and how
  // far past its clip a filter with no such frost reads; null for an app's
  // shader.
  ResolvedBackdropFilter? _resolved;

  // An app's shader over the backdrop, and the clip on the screen, in device
  // pixels, it was last given.
  final _shaderFilter = ShaderEffectFilter();
  Rect? _shaderRect;

  Rect _screenRectOf(Matrix4 toScreen) =>
      MatrixUtils.transformRect(toScreen, _clip).scaled(_devicePixelRatio);

  // Whether what the filter comes to changed.
  bool _resolve() {
    final dpr = _devicePixelRatio;
    final frost = backdropFrostOf(_effect, devicePixelRatio: dpr);
    if (frost != null && frost == _resolved?.frost) return false;
    _resolved = resolveBackdropEffect(_effect, devicePixelRatio: dpr);
    return true;
  }

  // Whether the layer leaves its backdrop as it was, so reads none.
  bool get _leavesBackdrop =>
      _blendMode == BlendMode.srcOver && backdropEffectLeavesBackdrop(_effect);

  LiquidGlassFrostBand? get _band => switch (_effect) {
    final LiquidGlassFrostBand band => band,
    _ => null,
  };

  // Where the frost dissolves into what lies under it, in this layer's rows:
  // where a soft band's fade over it does, and down to a hard band's floor.
  FrostDissolve get _dissolve => switch (_band) {
    final band? when _blendMode == BlendMode.srcOver => frostDissolveOf(
      band,
      _clip,
    ),
    _ => FrostDissolve.none,
  };

  // The mask of each read, by its place among the reads, and what it was
  // drawn for.
  final _masks = <({Object key, ui.Picture picture})?>[];

  late final _site = _FilterSite(this);

  void _markStandInChanged() => markNeedsAddToScene();

  SceneStandIn? _standIn;

  // The clips other than rects that the layers above add, outermost first,
  // which the backdrop read adds again around itself (see [HeldClip]).
  List<HeldClip> _heldClips = const [];

  void _prepare(ViewPixels view, SiteWalk? walk) {
    final dpr = view.devicePixelRatio;
    if (dpr != _devicePixelRatio) {
      _devicePixelRatio = dpr;
      if (_band != null && _resolve()) markNeedsAddToScene();
    }
    final held = _leavesBackdrop
        ? const <HeldClip>[]
        : heldClipsAround(this, parent);
    if (!listEquals(held, _heldClips)) {
      _heldClips = held;
      markNeedsAddToScene();
    }
    if (_effect is! LiquidGlassShaderFilterEffect) {
      _shaderRect = null;
      return;
    }
    final rect = _screenRectOf(siteToScreen(this, dpr, walk: walk));
    if (rect == _shaderRect) return;
    _shaderRect = rect;
    markNeedsAddToScene();
  }

  @override
  void updateSubtreeNeedsAddToScene() {
    planUnlessPlanned(this);
    super.updateSubtreeNeedsAddToScene();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<LiquidGlassBackdropEffect>('effect', _effect))
      ..add(DiagnosticsProperty<Rect>('clip', _clip))
      ..add(EnumProperty<BlendMode>('blendMode', _blendMode))
      ..add(
        DiagnosticsProperty<BackdropKey>(
          'backdropKey',
          _backdropKey,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<SceneStandIn>(
          'standIn',
          _standIn,
          defaultValue: null,
        ),
      );
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    if (_standIn case final standIn? when standIn.addTo(builder)) {
      if (standIn.drawsChildren) addChildrenToScene(builder);
      return;
    }
    if (_leavesBackdrop ||
        _effect is LiquidGlassShaderFilterEffect && !FullGlass.shaderFilters) {
      addChildrenToScene(builder);
      return;
    }
    final (:pushed, outermost: _) = pushHeldClips(builder, _heldClips);
    builder.pushClipRect(_clip, clipBehavior: Clip.hardEdge);
    final planned = _standIn == null ? _backdropKey : _plannedKey;
    final narrow = _narrowFiltersNow;
    final key = narrow.isEmpty
        ? planned
        : planned ?? (_sharedKey ??= BackdropKey());
    while (_narrowReads.length > narrow.length) {
      _narrowReads.removeLast().layer = null;
    }
    for (final (i, filter) in narrow.indexed) {
      if (i == _narrowReads.length) _narrowReads.add(LayerHandle());
      final handle = _narrowReads[i];
      if (filter == null) {
        handle.layer = null;
        continue;
      }
      (handle.layer ??= _BackdropRead(this, stop: i))
        ..filter = filter
        ..blendMode = _blendMode
        ..backdropKey = key
        ..addToScene(builder);
    }
    (_read.layer ??= _BackdropRead(this, stop: null))
      ..filter = _imageFilter
      ..blendMode = _blendMode
      ..backdropKey = key
      ..addToScene(builder);
    builder.pop();
    for (var i = 0; i < pushed; i++) {
      builder.pop();
    }
  }

  // Whether the layer's band's mask narrows its blur over the backdrop:
  // where shader filters run, whose backdrop reads share a backdrop by key.
  // Elsewhere the frost shows by the mask over the sharp content, the color
  // matrix with it.
  bool get _narrows =>
      _band != null && !_dissolve.isNone && FullGlass.shaderFilters;

  // The filters of the reads under the layer's own where its band's mask
  // narrows the blur, finest first; null for one that would leave the
  // backdrop as it is. None where the mask does not narrow the blur.
  List<ui.ImageFilter?> get _narrowFiltersNow {
    final band = _band;
    if (band == null || !_narrows) {
      _narrowKey = null;
      _stops = const [1];
      return _narrowFilters = const [];
    }
    final dissolve = _dissolve;
    final key = (
      band.sigma,
      band.colorMatrix,
      dissolve.taper,
      dissolve.floor,
      dissolve.fadesOut,
      _devicePixelRatio,
    );
    if (key != _narrowKey) {
      _narrowKey = key;
      _stops = dissolve.blurStops();
      _narrowFilters = [
        for (final share in _stops.take(_stops.length - 1))
          narrowBackdropFilterOf(
            band,
            share,
            devicePixelRatio: _devicePixelRatio,
          ),
      ];
    }
    return _narrowFilters;
  }

  // What a read of the backdrop holds: what its band's mask keeps of it,
  // then, in the layer's own read, the children. Where the mask narrows the
  // blur, each read shows its blur over the finer ones by the share that
  // mixes them to the variance the mask asks; else the frost shows by the
  // mask. [stop] is the read's place among the narrow reads, null for the
  // layer's own.
  void _addFiltered(ui.SceneBuilder builder, {required int? stop}) {
    final dissolve = _dissolve;
    if (!dissolve.isNone) {
      final narrows = _narrows;
      final stops = _stops;
      final at = stop ?? stops.length - 1;
      final key = (_clip, dissolve, narrows, stops, at);
      final masks = _masks;
      while (masks.length <= at) {
        masks.add(null);
      }
      var held = masks[at];
      if (held == null || held.key != key) {
        held?.picture.dispose();
        final recorder = ui.PictureRecorder();
        paintFrostMask(
          Canvas(recorder),
          _clip,
          dissolve,
          narrows
              ? (mask) => dissolve.blurShareAt(stops, at, mask)
              : (mask) => mask,
        );
        held = masks[at] = (key: key, picture: recorder.endRecording());
      }
      builder.addPicture(Offset.zero, held.picture);
    }
    if (stop == null) addChildrenToScene(builder);
  }

  @override
  void dispose() {
    _standIn?.dispose();
    _standIn = null;
    for (final mask in _masks) {
      mask?.picture.dispose();
    }
    _masks.clear();
    _read.layer = null;
    for (final read in _narrowReads) {
      read.layer = null;
    }
    _narrowReads.clear();
    _shaderFilter.dispose();
    super.dispose();
  }
}

/// A render object that holds a [LiquidGlassBackdropFilterLayer].
///
/// While attached it is registered with its view's [GlassFrames], which then
/// plans each frame's scene before it is built, as it does for glass, and
/// lives until the last render object registered with it detaches. A view
/// whose backdrop filter layers are held by no such render object fails an
/// assertion in a debug build.
///
/// Where the app installed the frame's composer
/// (`installLiquidGlassComposer`, from `composer.dart`), the layer shares
/// copies of what lies under it as glass does; without it, the layer reads
/// its backdrop every frame.
mixin LiquidGlassBackdropFilterHost on RenderObject {
  /// The [LiquidGlassBackdropFilterLayer] this render object holds, or null
  /// while it holds none.
  LiquidGlassBackdropFilterLayer? get backdropFilterLayer;

  @mustCallSuper
  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    GlassFrames.host(owner, this);
  }

  @mustCallSuper
  @override
  void detach() {
    GlassFrames.unhost(owner!, this);
    super.detach();
  }
}

/// What the package and its tests read of a
/// [LiquidGlassBackdropFilterLayer].
@internal
extension ComposedBackdropFilterLayer on LiquidGlassBackdropFilterLayer {
  /// What every planner tells this layer of a frame.
  FrameSite get site => _site;

  /// What an image filter, a frost or a band comes to at the layer's pixel
  /// ratio; null for an app's shader.
  ResolvedBackdropFilter? get resolved => _resolved;

  /// Whether the layer leaves its backdrop as it was: it reads none, and its
  /// children are all it adds.
  bool get leavesBackdrop => _leavesBackdrop;

  /// The band the filter draws, if it is one.
  LiquidGlassFrostBand? get band => _band;

  /// Where the frost dissolves into what lies under it, in this layer's
  /// rows.
  FrostDissolve get dissolve => _dissolve;

  /// The pixel ratio of the view the layer was last prepared in.
  double get devicePixelRatio => _devicePixelRatio;

  /// The clip on the screen, in device pixels, that an app's shader over the
  /// backdrop was last given as its rect, or null for any other effect.
  Rect? get shaderRect => _shaderRect;

  /// What the view's planner adds in the layer's place, if it draws it.
  SceneStandIn? get standIn => _standIn;
  set standIn(SceneStandIn? value) => _standIn = value;

  /// Has the layer added to the scene again: what its [standIn] adds
  /// changed.
  void markStandInChanged() => _markStandInChanged();

  /// Has the layer's read of the backdrop, where it reads one this frame,
  /// share the backdrop of [key], or take its own without one, as the
  /// composer's plan says.
  void sharePlannedBackdrop(BackdropKey? key) => _sharePlannedBackdrop(key);
}

// The layer's read of the backdrop, kept out of the layer tree: it holds
// what the layer adds in it.
final class _BackdropRead extends BackdropFilterLayer {
  _BackdropRead(this._owner, {required this.stop});

  final LiquidGlassBackdropFilterLayer _owner;

  // Its place among the reads under the layer's own (see
  // [LiquidGlassBackdropFilterLayer._narrowReads]), null for the layer's
  // own.
  final int? stop;

  @override
  void addChildrenToScene(ui.SceneBuilder builder) =>
      _owner._addFiltered(builder, stop: stop);
}

final class _FilterSite implements FrameSite {
  _FilterSite(this._layer);

  final LiquidGlassBackdropFilterLayer _layer;

  @override
  void prepare(ViewPixels view, {SiteWalk? walk}) =>
      _layer._prepare(view, walk);

  @override
  void endFrame() {}
}
