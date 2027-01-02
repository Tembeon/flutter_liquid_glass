import 'package:apple_liquid_glass/motion_laws.dart';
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
  return _bodyFrame(
    motion,
    tint: tint,
    tintAmount: tintAmount,
    opacity: present,
  );
}

/// The glass of a menu's source where [motion]'s menu is no glass of it: at the
/// source's frame while the menu fades in place ([MenuMotion.fadesInPlace]), in
/// the menu's body where that draws a background of its own
/// (a style's `backgroundBuilder`). It is tinted [sourceTint] and as
/// present as the source's look in a place that shows as [sourceGlass].
@internal
GlassFrame menuSourceFrame(
  MenuMotion motion, {
  Color? sourceTint,
  double sourceGlass = 1,
}) {
  if (motion.fadesInPlace) {
    final blob = motion.buttonBlob;
    return GlassFrame(
      shape: LiquidRoundedRectangle(radius: blob.radius),
      rect: blob.rect,
      tint: sourceTint,
      opacity: motion.buttonLookOpacity * sourceGlass,
    );
  }
  return _bodyFrame(
    motion,
    tint: sourceTint,
    opacity:
        motion.glassOpacity *
        motion.buttonLookOpacity.clamp(0.0, 1.0) *
        sourceGlass,
  );
}

GlassFrame _bodyFrame(
  MenuMotion motion, {
  required double opacity,
  Color? tint,
  double tintAmount = 1,
}) {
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
      opacity: opacity,
    );
  }
  return GlassFrame(
    shape: LiquidRoundedRectangle(radius: shape.tlRadiusX),
    rect: shape.outerRect,
    tint: tint,
    tintAmount: tintAmount,
    glow: glow,
    opacity: opacity,
  );
}

/// What a menu's body lies on, over the body's whole box: [builder]'s widget,
/// given frames of [frameOf] that are read again on every step [live]
/// publishes and on every rebuild.
@internal
class const MenuBackground({
  /// The steps that frame the background again.
  required final MotionSelection<Object?> live,

  /// The background's frame now.
  required final GlassFrame Function() frameOf,

  /// Builds the background that follows the frames it is given.
  required final Widget Function(
    BuildContext context,
    ValueListenable<GlassFrame> frame,
  )
  builder,
  super.key,
}) extends StatelessWidget {
  /// Creates a background framed by [frameOf] as [live] steps.
  this;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: builder(
      context,
      MotionSelection(() {
        live.value;
        return frameOf();
      }, clock: live.clock),
    ),
  );
}
