import 'package:flutter/widgets.dart';

/// What the reader's settings ask of every text, whatever its own style: the
/// weight of Bold Text, and the line height, letter spacing and word spacing
/// they set; null when they ask nothing.
///
/// [Text] merges the same over its style.
TextStyle? readerTextStyleOf(BuildContext context) {
  final bold = MediaQuery.boldTextOf(context);
  final height = MediaQuery.maybeLineHeightScaleFactorOverrideOf(context);
  final letterSpacing = MediaQuery.maybeLetterSpacingOverrideOf(context);
  final wordSpacing = MediaQuery.maybeWordSpacingOverrideOf(context);
  if (!bold && height == null && letterSpacing == null && wordSpacing == null) {
    return null;
  }
  return TextStyle(
    fontWeight: bold ? FontWeight.bold : null,
    height: height,
    letterSpacing: letterSpacing,
    wordSpacing: wordSpacing,
  );
}
