import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

/// What the scene of [root] showed when it was built, under [transform], for
/// an image taken once that scene is disposed; the caller disposes it.
///
/// The scene ends on a read of one pixel, which it draws back as it is. The
/// engine draws a scene that reads its backdrop into a texture, and goes over
/// to the image itself at the last read, if that lies in no other's pass. If it
/// does, the engine copies the texture into the image once the scene is drawn,
/// on Vulkan by a draw tested against a depth buffer nobody cleared: images
/// flutter_tester took lacked other parts each time it ran
/// (https://github.com/flutter/flutter/issues/199338).
ui.Scene wholeScene(ui.EngineLayer root, {Matrix4? transform}) {
  final builder = ui.SceneBuilder()
    ..pushTransform((transform ?? Matrix4.identity()).storage)
    ..addRetained(root)
    ..pop();
  // Impeller's alone: Skia keeps no such buffer.
  if (ui.ImageFilter.isShaderFilterSupported) {
    builder
      ..pushClipRect(const Rect.fromLTWH(0, 0, 1, 1))
      ..pushBackdropFilter(_asItIs, blendMode: BlendMode.src);
  }
  return builder.build();
}

const _asItIs = ui.ColorFilter.matrix([
  1, 0, 0, 0, 0, //
  0, 1, 0, 0, 0, //
  0, 0, 1, 0, 0, //
  0, 0, 0, 1, 0, //
]);

/// The image [OffsetLayer.toImage] takes of what [layer] draws inside
/// [bounds], but whole ([wholeScene]).
Future<ui.Image> wholeImage(
  OffsetLayer layer,
  Rect bounds, {
  double pixelRatio = 1,
}) async {
  final transform = Matrix4.diagonal3Values(pixelRatio, pixelRatio, 1)
    ..translateByDouble(
      -(bounds.left + layer.offset.dx),
      -(bounds.top + layer.offset.dy),
      0,
      1,
    );
  final built = layer.buildScene(
    ui.SceneBuilder()..pushTransform(transform.storage),
  );
  // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member, for a test's image
  final root = layer.engineLayer!;
  final scene = wholeScene(root, transform: transform);
  built.dispose();
  try {
    return await scene.toImage(
      (pixelRatio * bounds.width).ceil(),
      (pixelRatio * bounds.height).ceil(),
    );
  } finally {
    scene.dispose();
  }
}
