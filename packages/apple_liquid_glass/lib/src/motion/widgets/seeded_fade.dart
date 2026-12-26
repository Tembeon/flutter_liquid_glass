/// @docImport 'package:flutter/widgets.dart';
library;

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// Whether a fade starts on a copy of what lies under it where something in
/// it reads its backdrop ([SeededFade]): on Skia, which the web draws
/// with. On Impeller the glass of this package reads past the fade by itself.
@visibleForTesting
bool debugSeedsFades = kIsWeb || !ui.ImageFilter.isShaderFilterSupported;

// A filter that leaves what it reads as it is. The native engine draws none
// for a matrix that moves nothing, and the web's disposes the native filter
// of a bare color filter at the next garbage collection, then reads nothing.
final ui.ImageFilter _identity = kIsWeb
    ? ui.ImageFilter.matrix(Matrix4.identity().storage)
    : const ui.ColorFilter.matrix([
        1, 0, 0, 0, 0, //
        0, 1, 0, 0, 0, //
        0, 0, 1, 0, 0, //
        0, 0, 0, 1, 0, //
      ]);

/// The pass a fade draws in where what it holds reads its backdrop: it starts
/// on a copy of what lies under it, where [ui.SceneBuilder.pushOpacity]'s
/// starts transparent and glass in it finds nothing to read, so that it would
/// show its content alone and its body all at once when the fade ends.
///
/// What the pass holds over the copy keeps the fade's share and lies over
/// what the copy was taken of: the same as a fade of the content alone where
/// that is opaque.
@internal
final class SeededFade() {
  ui.Picture? _erase;
  int? _erases;

  /// Whether the fade [layer] draws needs the seed: something in it reads
  /// its backdrop, and nothing reads past the fade ([debugSeedsFades]).
  static bool neededIn(ContainerLayer layer) =>
      debugSeedsFades && _readsBackdrop(layer);

  static bool _readsBackdrop(ContainerLayer layer) {
    for (var at = layer.firstChild; at != null; at = at.nextSibling) {
      if (at is BackdropFilterLayer) return true;
      if (at is ContainerLayer && _readsBackdrop(at)) return true;
    }
    return false;
  }

  /// Adds the pass, holding what [content] adds at [alpha] of 255.
  void add(ui.SceneBuilder builder, int alpha, VoidCallback content) {
    // Reads past the renderer: only on Skia, where no composer plans a copy.
    builder.pushBackdropFilter(_identity);
    content();
    // Kept until the next one: the web draws the scene's own picture.
    if (alpha != _erases) {
      dispose();
      _erase = _recordErase(alpha);
      _erases = alpha;
    }
    builder
      ..addPicture(Offset.zero, _erase!)
      ..pop();
  }

  static ui.Picture _recordErase(int alpha) {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(
      ui.Color.fromARGB(255 - alpha, 0, 0, 0),
      BlendMode.dstOut,
    );
    return recorder.endRecording();
  }

  /// Releases what it drew the last fade with.
  void dispose() {
    _erase?.dispose();
    _erase = null;
    _erases = null;
  }
}
