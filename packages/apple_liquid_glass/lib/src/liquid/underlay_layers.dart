import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:meta/meta.dart';

bool _taught = false;

/// Installs the renderer's composer for this package's glass, so it draws
/// from copies of what lies under it, and teaches the copies how kinesis
/// layers draw: pages and controls move on them, and what lies under a
/// copy's glass or scroll edge is drawn again only from layers the renderer
/// knows.
@internal
void useLiquidComposer() {
  installLiquidGlassComposer();
  if (_taught) return;
  _taught = true;
  LiquidGlassUnderlay.registerLayer<MotionTransitionLayer>(
    (layer) => LiquidGlassUnderlayEffects(
      transform: layer.total,
      clip: layer.clip,
      alpha: layer.alpha,
      blurSigma: layer.blur,
    ),
  );
}
