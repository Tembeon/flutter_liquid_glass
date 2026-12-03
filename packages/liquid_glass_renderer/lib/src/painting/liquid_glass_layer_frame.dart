import 'package:flutter/foundation.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_settings.dart';

/// One frame of a live `LiquidGlassLayer`: its glass, where its shapes form
/// one body that body's field, and the blur over all it draws. A lifted lens
/// writes its lift here every frame.
///
/// Compares by value: a live layer writes nothing for a frame equal to the
/// last.
@immutable
final class LiquidGlassLayerFrame {
  /// A frame of [settings], shading [field] where given, blurred by [blur].
  const LiquidGlassLayerFrame({
    required this.settings,
    this.field,
    this.blur = 0,
  }) : assert(blur >= 0, 'A blur has no negative sigma.');

  /// The layer's glass this frame.
  final LiquidGlassSettings settings;

  /// The distance field of the one body the layer's shapes form, as
  /// `LiquidGlassLayer.field`.
  final LiquidGlassField? field;

  /// The sigma, in logical pixels, of a Gaussian blur over the layer's glass
  /// and its child together, as glass that appears in place blurs on iOS;
  /// zero for none.
  ///
  /// The layer blurs where its glass reads a copy of what lies under it,
  /// which the frame's composer (`installLiquidGlassComposer`) draws: glass
  /// that reads its backdrop inside a blur would read the blur's empty
  /// layer, so there the layer draws unblurred.
  final double blur;

  @override
  bool operator ==(Object other) =>
      other is LiquidGlassLayerFrame &&
      other.settings == settings &&
      other.field == field &&
      other.blur == blur;

  @override
  int get hashCode => Object.hash(settings, field, blur);

  @override
  String toString() =>
      'LiquidGlassLayerFrame($settings'
      '${field == null ? '' : ', field: $field'}'
      '${blur == 0 ? '' : ', blur: $blur'})';
}
