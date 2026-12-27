import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A picture of a menu's source that fades on its own, where what it stands in
/// does not ([MenuMotion.sourceOpacity]), as the capsule of an item that leaves
/// the bar.
@internal
abstract interface class MenuFadingLook() {
  /// How present the source is in its place now, from 0 to 1.
  double get presence;

  /// How present the glass is there, from 0 to 1: that of a capsule still on
  /// its way in, whose items come on their own, is fainter than [presence].
  double get glassPresence;
}

/// Tells a picture of a menu's source what the menu that draws it has of that
/// source: the picture lies in the middle of its shape, whatever has become of
/// the source since.
@internal
class const MenuLookScope({
  /// What the menu grows out of, or closes into.
  required final ValueListenable<MenuSource> source,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Tells the pictures below of [source].
  this;

  /// The source of the menu that draws [context], or null where none does.
  static ValueListenable<MenuSource>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MenuLookScope>()?.source;

  @override
  bool updateShouldNotify(MenuLookScope oldWidget) =>
      source != oldWidget.source;
}

/// The menu's glass in [motion]'s frame.
///
/// A tinted source's color, [sourceTint], stays on the glass, fused body
/// included, until its look has faded. The glass of a source the menu
/// draws whole, [drawsSourceWhole], which has no glass of its own, appears
/// as the source fades and goes as it comes back. A menu that fades in
/// place ([MenuMotion.fadesInPlace]) is its own untinted glass, its source
/// on glass of its own ([menuSourceFrame]).
///
/// As the glass becomes its source's it is as present as the place of that
/// source, [sourceGlass], so that nothing goes at once where the menu ends.
@internal
GlassFrame menuFrame(
  MenuMotion motion, {
  Color? sourceTint,
  bool drawsSourceWhole = false,
  double sourceGlass = 1,
  double opacity = 1,
}) {
  final morphs = motion.drawsSource && !motion.fadesInPlace;
  final tint = morphs ? sourceTint : null;
  final tintAmount = tint == null ? 1.0 : motion.buttonLookOpacity;
  final stays = drawsSourceWhole ? 0.0 : sourceGlass;
  final present = morphs
      ? opacity * (1 - motion.buttonLookOpacity.clamp(0.0, 1.0) * (1 - stays))
      : opacity;
  final MenuBody(:shape, :outline) = motion.rootBody;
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
/// [sourceTint], as present as the source's look in a place that shows as
/// [sourceGlass].
@internal
GlassFrame menuSourceFrame(
  MenuMotion motion, {
  Color? sourceTint,
  double sourceGlass = 1,
}) {
  final blob = motion.buttonBlob;
  return GlassFrame(
    shape: LiquidRoundedRectangle(radius: blob.radius),
    rect: blob.rect,
    tint: sourceTint,
    opacity: motion.buttonLookOpacity * sourceGlass,
  );
}

/// A menu's glass over its whole box, whose frame is [frameOf], read again
/// on every step [live] publishes and on every rebuild.
@internal
class const MenuLiveGlass({
  /// The steps that frame the glass again.
  required final MotionSelection<Object?> live,

  /// The glass's frame now.
  required final GlassFrame Function() frameOf,

  /// The glass's own tint, which a frame's takes the place of, or null for
  /// none.
  final Color? tint,
  super.key,
}) extends StatelessWidget {
  /// Creates glass framed by [frameOf] as [live] steps.
  this;

  @override
  Widget build(BuildContext context) => GlassSurface.live(
    role: GlassRole.panel,
    glass: Glass.regular(tint: tint),
    frame: MotionSelection(() {
      live.value;
      return frameOf();
    }, clock: live.clock),
    child: const SizedBox.expand(),
  );
}
