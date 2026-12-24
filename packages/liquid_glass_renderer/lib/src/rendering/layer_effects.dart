import 'package:flutter/rendering.dart';
import 'package:meta/meta.dart';

/// What a layer of an app's own type, or of another package's, adds to the
/// scene around its children, as `LiquidGlassUnderlay.registerLayer` was
/// told, outermost first: a transform, a rounded clip in the transformed
/// coordinates, an opacity from 0 to 255 and a blur.
@internal
typedef LayerEffects = ({
  Matrix4 transform,
  RRect? clip,
  int? alpha,
  double blurSigma,
});

/// What the layers of each registered type add, by exactly that type.
@internal
final registeredLayers = <Type, LayerEffects Function(Layer layer)>{};

/// What [layer] adds around its children, or null for one of a type nobody
/// registered.
@internal
LayerEffects? layerEffectsOf(Layer layer) =>
    registeredLayers[layer.runtimeType]?.call(layer);
