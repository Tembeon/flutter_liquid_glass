import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

/// The menu's glass in [motion]'s frame.
///
/// A tinted source's color, [sourceTint], stays on the glass, fused body
/// included, until its look has faded. The glass of a source the menu
/// draws whole, [drawsSourceWhole], which has no glass of its own, appears
/// as the source fades and goes as it comes back. A menu that fades in
/// place ([MenuMotion.fadesInPlace]) is its own untinted glass, its source
/// on glass of its own ([menuSourceFrame]).
@internal
GlassFrame menuFrame(
  MenuMotion motion, {
  Color? sourceTint,
  bool drawsSourceWhole = false,
  double opacity = 1,
}) {
  final morphs = motion.drawsSource && !motion.fadesInPlace;
  final tint = morphs ? sourceTint : null;
  final tintAmount = tint == null ? 1.0 : motion.buttonLookOpacity;
  final present = morphs && drawsSourceWhole
      ? opacity * (1 - motion.buttonLookOpacity.clamp(0.0, 1.0))
      : opacity;
  final (:shape, :outline) = motion.rootBody;
  final glow = motion.rootGlow?.shift(
    -(outline?.bounds.topLeft ?? shape.outerRect.topLeft),
  );
  if (outline != null) {
    return GlassFrame(
      outline: outline,
      tint: tint,
      tintAmount: tintAmount,
      glow: glow,
      opacity: present,
    );
  }
  return GlassFrame(
    shape: LiquidRoundedRectangle(radius: shape.tlRadiusX),
    rect: shape.outerRect,
    tint: tint,
    tintAmount: tintAmount,
    glow: glow,
    opacity: present,
  );
}

/// The source's own glass while [motion]'s menu fades in place
/// ([MenuMotion.fadesInPlace]): at the source's frame, tinted
/// [sourceTint], as present as the source's look.
@internal
GlassFrame menuSourceFrame(MenuMotion motion, {Color? sourceTint}) {
  final blob = motion.buttonBlob;
  return GlassFrame(
    shape: LiquidRoundedRectangle(radius: blob.radius),
    rect: blob.rect,
    tint: sourceTint,
    opacity: motion.buttonLookOpacity,
  );
}

/// A menu's glass over its whole box, whose frame is [frameOf], read again
/// on every step [live] publishes and on every rebuild.
@internal
class MenuLiveGlass extends StatelessWidget {
  /// Creates glass framed by [frameOf] as [live] steps.
  const MenuLiveGlass({required this.live, required this.frameOf, super.key});

  /// The steps that frame the glass again.
  final MotionSelection<Object?> live;

  /// The glass's frame now.
  final GlassFrame Function() frameOf;

  @override
  Widget build(BuildContext context) => GlassSurface.live(
    role: GlassRole.panel,
    frame: MotionSelection(() {
      live.value;
      return frameOf();
    }, clock: live.clock),
    child: const SizedBox.expand(),
  );
}
