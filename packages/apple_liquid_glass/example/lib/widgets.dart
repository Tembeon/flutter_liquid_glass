import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/settings_sheet.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';

/// The rounded square icon of an iOS Settings row.
class const SettingsIcon({
  required final IconData icon,
  required final Color color,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: GlassDynamicColor.resolve(color, context),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
    ),
    child: SizedBox.square(
      dimension: 30,
      child: Icon(icon, size: 18, color: const Color(0xFFFFFFFF)),
    ),
  );
}

/// How a plain `PageView` or a row of cards scrolls at [context]: a mouse drags
/// it too, as it does a `GlassPageView`.
ScrollBehavior draggedByMouse(BuildContext context) =>
    ScrollConfiguration.of(context).copyWith(
      scrollbars: false,
      dragDevices: PointerDeviceKind.values.toSet(),
    );

/// The settings item of a page's navigation bar.
GlassBarItem settingsItem(BuildContext context) => GlassBarItem(
  icon: const Icon(CupertinoIcons.gear),
  semanticLabel: 'Settings',
  onPressed: () => showGallerySettings(context),
);

/// The color of what stands on [glass]: the label's own on regular glass,
/// which frosts to the light or the dark under it, and white on clear and on
/// tinted glass, as on the photo itself.
Color inkOn(BuildContext context, Glass? glass) =>
    glass == const Glass.regular()
    ? GlassDynamicColor.resolve(GlassColors.label, context)
    : const Color(0xFFFFFFFF);

/// Text that stays legible on a photo, or on the [glass] over it.
class const PhotoText(
  final String text, {
  final double size = 15,
  final FontWeight? weight,
  final TextAlign align = TextAlign.center,
  final Glass? glass,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ink = inkOn(context, glass);
    return Text(
      text,
      textAlign: align,
      style: TextStyle(
        color: ink,
        fontSize: size,
        fontWeight: weight,
        letterSpacing: size > 24 ? -0.6 : -0.2,
        shadows: [
          // What sets white off a bright photo would only smudge black.
          if (ink.computeLuminance() > 0.5)
            const Shadow(color: Color(0x66000000), blurRadius: 12),
        ],
      ),
    );
  }
}
