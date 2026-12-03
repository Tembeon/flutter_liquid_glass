import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/src/raw/selector_values.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// The glass of a selector, the segmented control's and the tab bar's: its
/// body as [role] tinted [background], and, while an item is selected,
/// UIKit's lifted lens ([GlassLens.selection]) tinted [thumb], both resolved
/// in the selector's states.
///
/// The lifted lens shows a segmented track's edges 0.8125 of its height apart,
/// and with the bend of its glass a swollen tab bar's 0.890 (0.886 on the
/// liquid renderer).
///
/// Measured on an iPhone 16 Pro (glass optics passport, "Lifted lens optics").
@internal
class SelectorGlass extends StatelessWidget {
  /// The glass of the selector [details] describes.
  const SelectorGlass({
    required this.details,
    required this.role,
    required this.background,
    required this.thumb,
    super.key,
  });

  /// The selector.
  final GlassSelectorDetails details;

  /// The role of the selector's body: a track or a bar.
  final GlassRole role;

  /// The body's tint, or null for none.
  final WidgetStateProperty<Color?>? background;

  /// The lens's tint, or null for none.
  final WidgetStateProperty<Color?>? thumb;

  @override
  Widget build(BuildContext context) {
    Glass glass(WidgetStateProperty<Color?>? tint) =>
        Glass.regular(tint: tint?.resolve(details.states));

    return Stack(
      children: [
        Positioned.fill(
          child: GlassSurface.live(
            role: role,
            glass: glass(background),
            frame: details.body,
            child: const SizedBox.expand(),
          ),
        ),
        details.items(
          lens: details.selectedIndex == null && role != GlassRole.bar
              ? null
              : GlassSelectorLens(
                  details: details,
                  color: thumb?.resolve(details.states),
                ),
        ),
      ],
    );
  }
}

/// The lens of a glass selector, a part of its look a raw selector's
/// builder may keep: UIKit's lifted lens ([GlassLens.selection]) that a
/// finger drags across the items, where the selector's motion puts it,
/// bending the items under it as the renderer shows content.
///
/// Pass it as the lens of the details' `items`.
///
/// See also:
///
///  * `RawGlassSelector`, whose builder may keep it.
///  * [GlassSelectorDetails.items], which takes it.
class GlassSelectorLens extends StatelessWidget {
  /// Draws the lens of the selector [details] describes.
  const GlassSelectorLens({required this.details, this.color, super.key});

  /// The selector, as its raw core describes it.
  final GlassSelectorDetails details;

  /// The lens's tint, resolved, or null for none.
  final Color? color;

  @override
  Widget build(BuildContext context) => GlassSurface.live(
    role: GlassRole.lens,
    lensContent: details.lensContent,
    glass: Glass.regular(tint: color),
    frame: details.lens,
    child: const SizedBox.expand(),
  );
}
