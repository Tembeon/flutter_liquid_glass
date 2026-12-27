import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:meta/meta.dart';

/// Moves the red, green and blue of what lies under a rect by one amount, with
/// no read of the backdrop: painted into the pass that holds it.
@internal
final class ColorShift {
  ui.Picture? _picture;
  (Rect, double)? _painted;

  // The pixel a shift toward black is painted out of ([_cover]).
  ui.Image? _pixel;
  int? _level;

  /// What shifts by [levels] of 255 all that lies under [rect], which it takes
  /// for opaque. This holds it until the next one.
  ui.Picture over(Rect rect, double levels) {
    if (_picture case final picture? when _painted == (rect, levels)) {
      return picture;
    }
    _picture?.dispose();
    _painted = (rect, levels);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    levels > 0 ? _lighten(canvas, rect, levels) : _darken(canvas, rect, levels);
    return _picture = recorder.endRecording();
  }

  /// Lets go of what this painted.
  void dispose() {
    _picture?.dispose();
    _picture = null;
    _pixel?.dispose();
    _pixel = null;
    _level = null;
  }

  // Whether the GPU blends a paint with what its pass has drawn before
  // without leaving the pass, or null while it is not known.
  static bool? _blendsInPass;

  /// What a test has the GPU do ([draws]), or null for what it does.
  @visibleForTesting
  static bool? debugBlendsInPass;

  /// Whether [over] shifts by [levels] of 255 with no read.
  ///
  /// A shift toward white adds a color, which every GPU does. One toward black
  /// needs a blend mode that takes what the pass has drawn before
  /// ([ui.BlendMode.colorBurn]). A GPU that keeps a pass in its own memory has
  /// it at hand there; for any other Impeller ends the pass at such a paint and
  /// goes on in another over a copy of it, dearer than a read of a part of the
  /// backdrop.
  static bool draws(double levels) =>
      levels > 0 || (debugBlendsInPass ?? _blendsInPass ?? false);

  /// Finds out whether the GPU blends inside a pass ([draws]): nothing says
  /// so but what it draws.
  ///
  /// The answer comes from the raster thread, so nothing that glass needs
  /// waits for it: until then a shift toward black reads the backdrop.
  static Future<void> learn() => _blendsInPass != null
      ? Future.value()
      : _learning ??= Zone.root.run(_learn).whenComplete(() {
          _learning = null;
        });

  // The try that runs, in the root zone: a widget test's own stands still once
  // the test is over.
  static Future<void>? _learning;

  // Inside a pass the blend takes the mean of a pixel's samples, past it their
  // color in the 8 bits of a copy. Black that covers a part of a pixel with one
  // level of 255 has a mean between the two, and a dodge by all but one level
  // stretches that level over all 255: a gray stands for the mean, black or
  // white for a copy's.
  static Future<void> _learn() async {
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)
        ..drawColor(const Color(0xFF000000), BlendMode.src);
      for (var row = 0; row < _probed; row++) {
        canvas.drawRect(
          Rect.fromLTWH(0, 2.0 * row, 1, 1 + row / _probed),
          Paint()..color = _gray(1),
        );
      }
      final pixel = _pixelOf(254);
      _cover(
        canvas,
        const Rect.fromLTWH(0, 0, 1, 2.0 * _probed),
        pixel,
        BlendMode.colorDodge,
      );
      pixel.dispose();
      final picture = recorder.endRecording();
      final image = picture.toImageSync(1, 2 * _probed);
      picture.dispose();
      final bytes = await image.toByteData();
      image.dispose();
      if (bytes == null) return;
      _blendsInPass = [
        for (var row = 0; row < 2 * _probed; row++) bytes.getUint8(row * 4),
      ].any((level) => level > 16 && level < 239);
    } on Object {
      // Not known: a shift toward black reads the backdrop.
    }
  }

  static const _probed = 4;

  static void _lighten(Canvas canvas, Rect rect, double levels) =>
      canvas.drawRect(
        rect,
        Paint()
          ..color = const Color(
            0xFFFFFFFF,
          ).withValues(alpha: math.min(levels / 255, 1))
          ..blendMode = BlendMode.plus,
      );

  void _darken(Canvas canvas, Rect rect, double levels) {
    // A burn by what is left of white takes [levels] and stretches the rest
    // back over all 255, which the last paint undoes: level for level what the
    // matrix gives (host).
    final left = 255 - math.min(-levels, 255).round();
    if (left == 255) return;
    if (left != _level) {
      _pixel?.dispose();
      _pixel = _pixelOf(left);
      _level = left;
    }
    canvas
      ..save()
      ..clipRect(rect);
    _cover(canvas, rect, _pixel!, BlendMode.colorBurn);
    canvas
      ..restore()
      ..drawRect(
        rect,
        Paint()
          ..color = _gray(left)
          ..blendMode = BlendMode.modulate,
      );
  }

  // Paints the color of [pixel] over [rect] with [mode].
  //
  // Impeller draws such a paint as two triangles, and a pixel on their common
  // side twice, the second time over some of the first: up to 3 levels off
  // for a shift by 15 (host). So [rect] lies in the first of them, the common
  // side past its corner. Out of an image of one pixel the paint takes its
  // color as it is, where a color would first be drawn into an image as large
  // as [rect].
  static void _cover(
    Canvas canvas,
    Rect rect,
    ui.Image pixel,
    BlendMode mode,
  ) => canvas.drawImageRect(
    pixel,
    const Rect.fromLTWH(0, 0, 1, 1),
    (rect.topLeft - const Offset(1, 1)) & (rect.size * 2 + const Offset(8, 8)),
    Paint()..blendMode = mode,
  );

  static ui.Image _pixelOf(int level) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(_gray(level), BlendMode.src);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(1, 1);
    picture.dispose();
    return image;
  }

  static Color _gray(int level) => Color.fromARGB(255, level, level, level);
}
