import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:meta/meta.dart';

/// Lightens what lies under a rect, its red, green and blue by one amount, with
/// no read of the backdrop: painted into the pass that holds it.
///
/// It darkens nothing. No blend that the GPU has a fixed function for takes an
/// amount away, and one that reads what its pass has drawn costs more than a
/// read of the backdrop: a Mali-G78 stops its tiles for each such paint, about
/// a third of a millisecond however small it is, and a list of ten cards took
/// 3.7 ms a frame more than their ten reads of one held image.
@internal
final class ColorShift {
  /// How far it lightens them, in levels of 255, or null for what does not.
  double? levels;

  /// Whether it [paints] instead of a read of the backdrop, as [place] had it.
  bool get paints => _paints;
  bool _paints = false;

  /// Says whether it lies [inPass] with all that lies under it, where it may
  /// paint, and answers whether what it [paints] changed.
  bool place({required bool inPass}) {
    final paints = inPass && levels != null;
    if (paints == _paints) return false;
    _paints = paints;
    return true;
  }

  ui.Picture? _picture;
  (Rect, double)? _painted;

  /// What shifts by [levels] all that lies under [rect], which it takes for
  /// opaque. This holds it until the next one.
  ui.Picture over(Rect rect) {
    final levels = this.levels!;
    if (_picture case final picture? when _painted == (rect, levels)) {
      return picture;
    }
    _picture?.dispose();
    _painted = (rect, levels);
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      rect,
      Paint()
        ..color = const Color(
          0xFFFFFFFF,
        ).withValues(alpha: math.min(levels / 255, 1))
        ..blendMode = BlendMode.plus,
    );
    return _picture = recorder.endRecording();
  }

  /// Lets go of what this painted.
  void dispose() {
    _picture?.dispose();
    _picture = null;
  }
}
