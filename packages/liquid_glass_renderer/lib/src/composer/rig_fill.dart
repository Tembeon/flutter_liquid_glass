import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/composer/backdrop_filter_ask.dart';
import 'package:liquid_glass_renderer/src/composer/copy_frost.dart';
import 'package:liquid_glass_renderer/src/composer/copy_read.dart';
import 'package:liquid_glass_renderer/src/composer/finished_glass.dart';
import 'package:liquid_glass_renderer/src/composer/scene_out.dart';
import 'package:liquid_glass_renderer/src/composer/site.dart';
import 'package:liquid_glass_renderer/src/composer/site_placement.dart';
import 'package:liquid_glass_renderer/src/painting/glass_work.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_backdrop_effect.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_pass_work.dart';
import 'package:liquid_glass_renderer/src/painting/rect_scaling.dart';
import 'package:liquid_glass_renderer/src/painting/view_pixels.dart';
import 'package:liquid_glass_renderer/src/plan/copy_place.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';
import 'package:liquid_glass_renderer/src/plan/site_ask.dart';
import 'package:liquid_glass_renderer/src/plan/work.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_rig.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_site.dart';
import 'package:liquid_glass_renderer/src/rendering/held_filters.dart';

/// What the screen shows of a picture in a slot, in the slot's coordinates:
/// what lies inside `within`, if it is given, and beside each rect of
/// `covered`, which leaves out `pixels` of the screen's device pixels.
@internal
typedef PictureCut = ({Rect? within, List<Rect> covered, int pixels});

/// What the frame's composer shows in a [BackdropRig]'s slot: the read of a
/// copy, an image of one, or the rig's own backdrop read.
@internal
class RigFill {
  /// Creates what the composer shows in [rig]'s slot.
  RigFill(this.rig);

  /// The rig.
  final BackdropRig rig;

  final _read = LayerHandle<ReadLayer>();
  final _imageLayer = LayerHandle<PictureLayer>();
  Object? _imageKey;
  final _cutLayer = LayerHandle<PictureLayer>();
  (PictureLayer, PictureCut)? _cutKey;

  /// The glass the picture of an image draws, once it is finished.
  final finished = FinishedGlass();
  Map<LiquidGlassPassKind, LiquidGlassPassWork> _imageWork = const {};
  Map<LiquidGlassPassKind, LiquidGlassPassWork> _backdropWork = const {};
  Map<LiquidGlassPassKind, LiquidGlassPassWork> _standing = const {};

  /// What the layers the slot shows draw every frame the scene holds them.
  Map<LiquidGlassPassKind, LiquidGlassPassWork> get standingWork => _standing;

  /// The layer a read of the scene shows in.
  ReadLayer get readLayer => _read.layer ??= ReadLayer();

  /// The picture [record] draws, kept while [key] stays equal, which does
  /// [work] every frame it is shown.
  PictureLayer imagePicture(
    Object key,
    Rect bounds,
    ui.Picture Function() record, {
    required Map<LiquidGlassPassKind, LiquidGlassPassWork> work,
  }) {
    _imageWork = work;
    final previous = _imageLayer.layer;
    if (previous != null && _imageKey == key) return previous;
    final picture = PictureLayer(bounds)..picture = record();
    _imageLayer.layer = picture;
    _imageKey = key;
    return picture;
  }

  // Its picture holds the image it reads, an atlas other glass may have left.
  void _dropImage() {
    _imageLayer.layer = null;
    _imageKey = null;
    finished.drop();
  }

  /// The picture [imagePicture] last drew.
  ui.Picture? get imageShown => _imageLayer.layer?.picture;

  /// Shows the backdrop read, taken from the backdrop of [group] where the
  /// frame's plan shares one between reads, which does [work] every frame.
  void showBackdrop(
    BackdropKey? group, {
    required Map<LiquidGlassPassKind, LiquidGlassPassWork> work,
  }) {
    _backdropWork = work;
    rig.shareBackdrop(group);
    show(null);
  }

  /// Fills the slot with [served] over [under], or with the backdrop read
  /// without [served].
  ///
  /// A picture shows on the screen as [cut] says. The quad it paints stays
  /// whole, as a copy that holds it draws it ([imageShown]).
  void show(Layer? served, {Layer? under, PictureCut? cut}) {
    assert(under == null || served != null, 'Only a copy covers [under].');
    final finishes = served != null && identical(served, finished.layer);
    if (!finishes && !identical(served, _imageLayer.layer)) _dropImage();
    final child = served ?? rig.clip;
    _standing = switch (served) {
      _ when !rig.hasSlot || child == null => const {},
      null => _backdropWork,
      final ReadLayer read => read.standingWork,
      _ when finishes => finished.work,
      _ => _imageWork,
    };
    if (cut == null) {
      _dropCut();
      rig.fillSlot(child, under: under);
      return;
    }
    _standing = {
      for (final MapEntry(:key, :value) in _standing.entries)
        key: lessPixels(value, cut.pixels),
    };
    rig.fillSlot(_cut(served! as PictureLayer, cut), under: under);
  }

  PictureLayer _cut(PictureLayer served, PictureCut cut) {
    if (_cutKey case (final was, final last)
        when identical(was, served) &&
            last.within == cut.within &&
            listEquals(last.covered, cut.covered)) {
      return _cutLayer.layer!;
    }
    if (!kReleaseMode) GlassWork.pictures++;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    if (cut.within case final within?) {
      canvas.clipRect(within, doAntiAlias: false);
    }
    for (final rect in cut.covered) {
      canvas.clipRect(
        rect,
        clipOp: ui.ClipOp.difference,
        doAntiAlias: false,
      );
    }
    canvas.drawPicture(served.picture!);
    _cutKey = (served, cut);
    return _cutLayer.layer = PictureLayer(served.canvasBounds)
      ..picture = recorder.endRecording();
  }

  void _dropCut() {
    _cutLayer.layer = null;
    _cutKey = null;
  }

  /// Leaves the slot empty: another layer draws this glass.
  void hide() {
    _standing = const {};
    _dropImage();
    _dropCut();
    rig.fillSlot(null);
  }

  /// Leaves the slot empty as its layers left the scene, and has them let go
  /// of what they drew there.
  void leaveScene() {
    hide();
    _read.layer = null;
    if (rig.slot case final slot?) GlassSlotLayer.letGoOfScene(slot);
  }

  /// Releases every layer.
  void dispose() {
    _dropImage();
    _dropCut();
    _read.layer = null;
  }
}

/// What the frame's composer shows in a [FakeBackdropRig]'s slot: the filter
/// the rig last painted, drawn over a copy of what lies under it, in the frame
/// or from an image, in place of what the rig's outline cuts out.
@internal
final class FakeRigFill extends RigFill {
  /// Creates what the composer shows in [rig]'s slot.
  FakeRigFill(FakeBackdropRig super.rig);

  FakeBackdropRig get _fake => rig as FakeBackdropRig;

  final _images = ImageFilterRecorder();
  final _frostFilters = HeldFilters<(FrostSampling, List<double>?)>(
    _heldScenes,
  );
  ui.FragmentShader? _frostShader;
  late SitePlacement _at;
  bool _frosts = false;
  ui.ColorFilter? _color;
  double _devicePixelRatio = 1;
  Object? _sceneKey;

  // How many scenes' filters it keeps: its own, and those of up to three glass
  // reads that draw it again, each at its own place in its copy.
  static const int _heldScenes = 4;

  /// What the filter the rig last painted draws every frame it reads the
  /// backdrop.
  Map<LiquidGlassPassKind, LiquidGlassPassWork> get backdropWork {
    final painted = _fake.painted;
    if (painted == null) return const {};
    return backdropFilterWork(
      painted.clip.size * _devicePixelRatio,
      blurs: blursBackdrop(painted.filter),
    );
  }

  /// What the frame's plan reads of the filter the rig last painted: the
  /// backdrop filter reads the whole backdrop, not the backdrop cut at the
  /// clip, so a filtered copy is filtered over all it holds. [within] holds the
  /// clips between the glass's layer and the rig, in the rig's coordinates.
  SiteAsk ask(ViewPixels view, {Rect? within}) {
    final painted = _fake.painted;
    final anchor = rig.slot;
    _frosts = false;
    _color = null;
    if (anchor == null || painted == null || _fake.clipPathLayer == null) {
      return SiteAsk.none;
    }
    final dpr = _devicePixelRatio = view.devicePixelRatio;
    final at = _at = SitePlacement(siteToScreen(anchor, dpr));
    final ask = backdropFilterAsk(
      clip: painted.clip,
      at: at,
      filter: painted.filter,
      blendMode: BlendMode.src,
      clears: true,
      devicePixelRatio: dpr,
      within: within,
    );
    _frosts = ask.look.need.frostedByShader;
    if (ask.pointwise) {
      _color = colorOverCopy(painted.filter, BlendMode.src, clears: true);
    }
    return ask;
  }

  LiquidGlassFrostFilterEffect? _frostAt(SitePlacement at) =>
      _frosts ? _fake.painted!.filter.frost!.scaledBy(at.scale!) : null;

  // What the rig's outline cuts out of the screen, in whole device pixels: a
  // pixel the outline splits is the outline's to mix.
  Rect get _shownWhole =>
      ViewPixels(_devicePixelRatio).outward(_at.shown(_fake.painted!.clip));

  // The filter over the part [corner] holds, or null where it holds nothing
  // the glass shows.
  ui.ImageFilter? _filterOver(CornerRead corner) {
    if (_color case final color?) return color;
    final frost = _frostAt(_at)!;
    final sampling = corner.frostSampling(_shownWhole, frost.sigma);
    if (sampling == null) return null;
    return _frostFilters.of(
      (sampling, frost.colorMatrix),
      () => frostFilter(
        sampling,
        frost.colorMatrix,
        _frostShader ??= newFrostShader(),
      ),
    );
  }

  // The rig's outline as copies are cut to it.
  //
  // Impeller draws an oval or a rounded rectangle by other corners alone than
  // beside anything else, a sample of four apart in some pixels of its edge.
  // The point beside it draws nothing, and has glass that comes to rest keep
  // its edge from the frame ([_addScene]) to an image.
  Path get _outline {
    final painted = _fake.clipPathLayer!.clipPath!;
    if (_outlineOf case (final of, final outline) when identical(of, painted)) {
      return outline;
    }
    final at = painted.getBounds().center;
    final outline = Path.from(painted)..addRect(at & Size.zero);
    _outlineOf = (painted, outline);
    return outline;
  }

  (Path, Path)? _outlineOf;

  // The rig's outline where it cuts the layer [corner] lies in, which
  // [toLocal] takes from the screen's device pixels to the rig's coordinates.
  //
  // Impeller would cut the layer to the outline's bounds: the fragments a frost
  // reads by would count from there, and a color filter's layer would start and
  // end inside a pixel. A point at two of its corners draws nothing and keeps
  // the bounds at the layer's.
  Path _outlineOver(CornerRead corner, Matrix4 toLocal) {
    final place = corner.place;
    final layer = MatrixUtils.transformRect(
      toLocal,
      place.device.topLeft & place.layerSize,
    );
    return Path.from(_outline)
      ..addRect(layer.topLeft & Size.zero)
      ..addRect(layer.bottomRight & Size.zero);
  }

  // Adds what [corner] holds under [filter] to [builder], in the rig's
  // coordinates, in place of what lies in the outline: a layer composites over
  // what lies under it, so that is cleared first.
  ui.EngineLayer _addScene(
    ui.SceneBuilder builder,
    CornerRead corner,
    ui.ImageFilter filter,
    RetainedLayers retained,
  ) {
    final toLocal = _at.deviceToLocal(_devicePixelRatio);
    final shown = _shownWhole.scaled(_devicePixelRatio);
    final engine = builder.pushClipPath(_outlineOver(corner, toLocal));
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      ..transform(toLocal.storage)
      ..drawRect(
        shown,
        Paint()
          ..blendMode = BlendMode.clear
          ..isAntiAlias = false,
      );
    builder.addPicture(Offset.zero, recorder.endRecording());
    corner.addToScene(builder, filter, toLocal, retained);
    builder.pop();
    return engine;
  }

  /// Fills the slot with the filter of [read] drawn over [corner], the copy
  /// in the frame.
  void showScene(GlassRead read, CornerRead corner) {
    final filter = _filterOver(corner);
    if (filter == null) {
      hide();
      return;
    }
    final key = (
      filter,
      corner.inPlace.filter,
      read.layout.layer,
      _at,
      _fake.painted!.clip,
      _fake.clipPathLayer!.clipPath,
    );
    final layer = readLayer;
    final changed = read.changed || layer.parent == null || key != _sceneKey;
    _sceneKey = key;
    layer.show(
      (builder) => _addScene(builder, corner, filter, layer.retained),
      changed: changed,
    );
    show(layer);
  }

  /// Adds the filter of [read], which the slot shows, to [out], inside a copy
  /// of what lies under the glass over it.
  void addOutput(SceneOut out, CornerRead outer, GlassRead read) {
    if (read.source is ImageRead) {
      if (imageShown case final picture?) out.picture(picture);
      return;
    }
    final corner = outer.cornerOf(read);
    final filter = corner == null ? null : _filterOver(corner);
    if (filter == null) return;
    out.settle();
    _addScene(out.builder, corner!, filter, out.retained);
  }

  /// Fills the slot with the filter of [read] drawn over [pixels]. A frost
  /// that draws the same frame after frame is finished: weighing the copy's
  /// pixels costs many times what showing an image does.
  void showImage(GlassRead read, ImagePixels pixels) {
    final ImagePixels(:copy, :finisher, :stillSince) = pixels;
    final painted = _fake.painted!;
    final outline = _outline;
    final at = SitePlacement(copy.screenOf(read).transform(_at.toScreen));
    final frost = _frostAt(at);
    final color = _color;
    final shown = at.shown(painted.clip).intersect(copy.rect);
    final dpr = _devicePixelRatio;
    final key = (copy.image, copy.placement, shown, at, outline, frost, color);
    final drawn = imagePicture(
      key,
      painted.clip,
      () => color == null
          ? _images.record(
              copy,
              shown,
              at.toLocal(),
              frost: frost,
              outline: outline,
              blendMode: BlendMode.src,
            )
          : _images.recordColored(
              copy,
              shown,
              at.toLocal(),
              color,
              outline: outline,
            ),
      work: {LiquidGlassPassKind.glass: passOver(shown.size * dpr)},
    );
    if (frost == null) {
      show(drawn);
      return;
    }
    final still = finished.ofCopy(
      finisher,
      key,
      copy: copy,
      shown: shown,
      at: at,
      devicePixelRatio: dpr,
      stillSince: stillSince,
      bounds: painted.clip,
      outline: outline,
      blendMode: BlendMode.src,
      record: (shown, screenToCanvas) =>
          _images.record(copy, shown, screenToCanvas, frost: frost),
    );
    show(still ?? drawn);
  }

  @override
  void dispose() {
    super.dispose();
    _images.dispose();
    _frostFilters.clear();
    _frostShader?.dispose();
    _frostShader = null;
  }
}
