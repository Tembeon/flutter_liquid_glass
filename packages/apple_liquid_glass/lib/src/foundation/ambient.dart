import 'package:apple_liquid_glass/src/foundation/colors.dart';
import 'package:apple_liquid_glass/src/foundation/theme.dart';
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
