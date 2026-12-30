import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/composer/copy_read.dart';
import 'package:liquid_glass_renderer/src/composer/frame_clock.dart';
import 'package:liquid_glass_renderer/src/composer/site_placement.dart';
import 'package:liquid_glass_renderer/src/painting/glass_work.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_pass_work.dart';
import 'package:liquid_glass_renderer/src/painting/rect_scaling.dart';
import 'package:liquid_glass_renderer/src/painting/view_pixels.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/plan/work.dart';
import 'package:liquid_glass_renderer/src/rendering/filter_pass_transform.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_filter.dart';

/// Finishes the glass, scroll edge bands and frosts of one view that draw the
/// same frame after frame over an image: what their shader draws goes once
/// into an image at the screen's pixels, and the scene shows that.
///
/// A scene is drawn whole whatever moved in it, so glass at rest over an
/// image runs its shader over all of its copy again in every frame: a sheet
/// in each frame of a slider dragged under it. On the Pixel 6a the finished
/// sheet of the gallery's slider page took 160 mW off the 790 the page drew.
///
/// NEAR: the image holds 8 bits a channel of premultiplied color, so where
/// glass is see-through, as along its edge, it lies up to a channel level
/// off what the shader draws. In the Pixel's screenshots of three gallery
/// pages two pixels of a bar's rim lay four levels off, and nothing else that
/// held still lay more than one.
@internal
final class GlassFinisher {
  late PlanPolicy _policy;
  late FrameClock _clock;
  late double _room;
  int _pass = 0;
  bool _drew = false;
  double _held = 0;
  final _finished = <FinishedGlass>{};

  // The glass that waits: the frame its image pays from, and the frame that
  // last changed it.
  final _waiting = <({int pays, int stillSince})>[];

  int get _frame => _clock.frame;

  /// Whether glass that drew the same since it was last shown is finished in
  /// the frame [clock] stands at.
  bool isDue(FrameClock clock) => _waiting.any(
    (glass) => clock.frame >= glass.pays && _isStill(glass.stillSince, clock),
  );

  /// How long after the frame [clock] stands at each glass that waits is
  /// finished, if nothing changes before then and a texture shows.
  Iterable<Duration> settlesIn(FrameClock clock) => _waiting.map((glass) {
    final pays = clock.until(glass.pays);
    final still = _policy.finishAfter - clock.since(glass.stillSince);
    return pays > still ? pays : still;
  });

  bool _isStill(int since, FrameClock clock) =>
      clock.since(since) >= _policy.finishAfter;

  /// Begins showing the glass of the frame [clock] stands at under [basis]:
  /// every glass over an image is shown again. What the last pass did not
  /// show, as the glass of a page another covered, is let go of: it would be
  /// drawn again as it comes back, and holds room for what shows.
  void begin(FrameClock clock, PlanBasis basis) {
    _policy = basis.policy;
    _clock = clock;
    final screen = basis.screen.size * basis.devicePixelRatio;
    _room = _policy.finishedShare * screen.width * screen.height;
    for (final glass in _finished.toList()) {
      if (glass._pass != _pass) glass.drop();
    }
    _pass++;
    _drew = false;
    _waiting.clear();
  }

  /// Lets go of all it holds finished.
  void dispose() {
    for (final glass in _finished.toList()) {
      glass.drop();
    }
    _waiting.clear();
  }
}

/// Draws the part of a copy that shows in a rect of the screen's logical pixels
/// into the coordinates the matrix takes those to.
@internal
typedef RecordCopy = ui.Picture Function(Rect shown, Matrix4 screenToCanvas);

/// One glass, or a band or frost, a [GlassFinisher] finishes.
@internal
final class FinishedGlass {
  GlassFinisher? _finisher;
  Object? _key;
  int _pass = -1;
  int _keyedAt = 0;
  int _misses = 0;
  int _drawnAt = 0;
  double _pixels = 0;
  ui.Image? _image;
  final _layer = LayerHandle<PictureLayer>();

  /// The layer that shows the finished glass, or null while its shader draws.
  PictureLayer? get layer => _layer.layer;

  /// What showing it does in every frame.
  Map<LiquidGlassPassKind, LiquidGlassPassWork> get work => {
    LiquidGlassPassKind.finished: LiquidGlassPassWork(
      pixels: _pixels.round(),
      reads: _pixels.round(),
    ),
  };

  /// The finished glass where [finisher] holds it or draws it this frame,
  /// null where the shader draws.
  ///
  /// [key] is equal while the shader draws the same pixels, whose frames
  /// count from [stillSince], what last changed them: an image bought for
  /// glass at rest changes the key and none of its pixels. [draw] draws the
  /// glass in the screen's device pixels, of which the image holds [device],
  /// and [show] records the picture of [bounds] that lays the image out again.
  ///
  /// [shown] is the part of [device] the shader paints, where that ends inside
  /// a pixel: Impeller covers some samples of such a pixel, and an image that
  /// held it faded would lie over all of them alike, up to 25 levels off along
  /// the edge of a frost over a row's end (ground_ride_test).
  ///
  /// The image composites over what lies under the glass by [blendMode], as
  /// the shader does.
  PictureLayer? of(
    GlassFinisher finisher,
    Object key, {
    required int stillSince,
    required DeviceBox device,
    required Rect bounds,
    required void Function(Canvas canvas) draw,
    required ui.Picture Function(void Function(Canvas canvas) image) show,
    required Rect? shown,
    BlendMode blendMode = BlendMode.srcOver,
  }) {
    // Shown in every pass, glass that draws the same binds the same atlas. A
    // page is drawn over once no glass holds it, so glass back after a pass
    // without it may bind the same place of a page with other shapes in it.
    if (!identical(_finisher, finisher) ||
        _pass != finisher._pass - 1 ||
        _key != key ||
        finisher._held > finisher._room) {
      drop();
      _finisher = finisher;
      _key = key;
      _keyedAt = finisher._frame;
    }
    _pass = finisher._pass;
    if (layer case final held?) return held;
    final policy = finisher._policy;
    final pixels = device.width * device.height;
    if (device.isEmpty || finisher._held + pixels > finisher._room) return null;
    final pays = [
      stillSince + (policy.finishRent(pixels) << _misses),
      _keyedAt + 1,
      if (finisher._drew) finisher._frame + 1,
    ].reduce(math.max);
    if (finisher._frame < pays ||
        !finisher._isStill(stillSince, finisher._clock)) {
      finisher._waiting.add((pays: pays, stillSince: stillSince));
      return null;
    }
    finisher
      .._drew = true
      .._held += pixels
      .._finished.add(this);
    _pixels = pixels;
    _drawnAt = finisher._frame;
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder)..translate(-device.left, -device.top));
    final picture = recorder.endRecording();
    final image = _image = picture.toImageSync(
      device.width.round(),
      device.height.round(),
    );
    picture.dispose();
    if (!kReleaseMode) {
      GlassWork.addPass(LiquidGlassPassKind.glass, passOver(device.size));
    }
    return _layer.layer = PictureLayer(bounds)
      ..picture = show(
        (canvas) => canvas.drawImageRect(
          image,
          (shown ?? device.rect).shift(-device.topLeft),
          shown ?? device.rect,
          ui.Paint()
            ..blendMode = blendMode
            ..filterQuality = ui.FilterQuality.none
            ..isAntiAlias = false,
        ),
      );
  }

  /// [of] for what [record] draws of [shown], a rect of the screen's logical
  /// pixels, from [copy], into the coordinates its matrix takes those to: a
  /// frost or a band, which lies at [at] on the screen, in its [outline] if it
  /// has one, composited by [blendMode].
  PictureLayer? ofCopy(
    GlassFinisher finisher,
    Object key, {
    required ImageCopy copy,
    required Rect shown,
    required SitePlacement at,
    required double devicePixelRatio,
    required int stillSince,
    required Rect bounds,
    required RecordCopy record,
    Path? outline,
    BlendMode blendMode = BlendMode.srcOver,
  }) {
    final dpr = devicePixelRatio;
    final device = copy.place.coveredBy(shown);
    return of(
      finisher,
      key,
      stillSince: stillSince,
      device: device,
      bounds: bounds,
      shown: shown.scaled(dpr),
      blendMode: blendMode,
      draw: (canvas) {
        final picture = record(
          copy.place.logical(device),
          Matrix4.diagonal3Values(dpr, dpr, 1),
        );
        canvas.drawPicture(picture);
        picture.dispose();
      },
      show: (image) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        if (outline != null) canvas.clipPath(outline);
        canvas.transform(at.deviceToLocal(dpr).storage);
        image(canvas);
        return recorder.endRecording();
      },
    );
  }

  /// Has a filter above take all of [device], as it does where the shader
  /// paints that: a blur halves what it takes from where that begins, and what
  /// is drawn over less of it comes out blurred otherwise. A pixel that shows
  /// nothing at two corners does, as in [drawPassCorner].
  static void holdOpen(Canvas canvas, Rect device) {
    for (final corner in [
      device.topLeft,
      device.bottomRight - const Offset(1, 1),
    ]) {
      canvas.drawImage(transparentPixel, corner, Paint());
    }
  }

  /// Lets go of the finished glass: the shader draws what is shown next.
  void drop() {
    _key = null;
    final finisher = _finisher;
    if (_image == null || finisher == null) return;
    // Glass that changed before its image paid for itself waits longer for
    // the next.
    final paid =
        finisher._frame - _drawnAt >= finisher._policy.finishRent(_pixels);
    _misses = paid ? 0 : math.min(_misses + 1, PlanPolicy.maxWaitDoublings);
    finisher
      .._held -= _pixels
      .._finished.remove(this);
    _pixels = 0;
    _layer.layer = null;
    _image?.dispose();
    _image = null;
  }
}
