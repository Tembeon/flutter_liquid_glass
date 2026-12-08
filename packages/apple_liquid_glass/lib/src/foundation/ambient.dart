import 'package:apple_liquid_glass/src/foundation/colors.dart';
import 'package:apple_liquid_glass/src/foundation/theme.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// [child] with its default text and icons in the label color of its
/// traits: `Text` and `Icon` resolve no dynamic color, so a subtree whose
/// brightness, contrast or level differs from its parent's would draw the
/// parent's label without it.
@internal
class const GlassAmbientStyle({required final Widget child, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final label = GlassDynamicColor.resolve(
      GlassTheme.labelColorOf(context),
      context,
    );
    return IconTheme.merge(
      data: IconThemeData(color: label),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: label),
        child: child,
      ),
    );
  }
}

/// [child] with the default text and icons of a place: the body role in the
/// label color of its traits.
///
/// The root puts it over the app's own default text. A presentation's
/// boundary [replaces] the text style around it, which a portal's content
/// would otherwise inherit from the control it opened from, such as a
/// button's single bold line.
@internal
class const GlassPlaceStyle({
  required final Widget child,
  final bool replaces = false,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final place = GlassDefaultTextStyle(
      role: GlassTextRole.body,
      child: GlassAmbientStyle(child: child),
    );
    if (!replaces) return place;
    return DefaultTextStyle(style: const TextStyle(), child: place);
  }
}

/// [child] with a component's own text [style] over the default text of its
/// place, its dynamic color resolved and its size on the text scale; [child]
/// as it is where [style] is null.
@internal
class const GlassLookText({
  required final TextStyle? style,
  required final Widget child,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final style = this.style;
    if (style == null) return child;
    final color = style.color;
    return DefaultTextStyle.merge(
      style: GlassTextScale.of(context).resolve(
        color == null
            ? style
            : style.copyWith(color: GlassDynamicColor.resolve(color, context)),
      ),
      child: child,
    );
  }
}
