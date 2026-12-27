import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:apple_liquid_glass/src/widgets/controls/text_empty_builder.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// What an empty text input shows where its text will stand: hidden from
/// screen readers, which read it as the input's hint, and gone at the first
/// letter.
@internal
class const TextPlaceholder({
  /// The input's text.
  required final TextEditingController controller,

  /// The words.
  required final String text,

  /// The style of the input's text in the placeholder's color, resolved at
  /// [scale].
  required final TextStyle style,

  /// The scale the input's text draws at.
  required final GlassTextScale scale,

  /// How the input's text aligns.
  required final TextAlign textAlign,

  /// The most lines the input shows, or null for any number.
  required final int? maxLines,
  super.key,
}) extends StatelessWidget {
  /// Shows [text] while the text of [controller] is empty.
  this;

  /// The placeholder: 60, 60, 67 at 0.298 in light (UIKit's
  /// placeholderText), whatever the contrast.
  static const color = GlassDynamicColor.withBrightness(
    color: Color(0x4C3C3C43),
    darkColor: Color(0x4CEBEBF5),
  );

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TextEmptyBuilder(
      controller: controller,
      builder: (context, {required empty}) => Visibility(
        visible: empty,
        child: Text(
          text,
          style: style.alone,
          // The line the typed text stands on, whatever the script.
          strutStyle: maxLines == 1
              ? StrutStyle.fromTextStyle(style, forceStrutHeight: true)
              : null,
          textScaler: scale.scaler,
          textAlign: textAlign,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ),
  );
}
