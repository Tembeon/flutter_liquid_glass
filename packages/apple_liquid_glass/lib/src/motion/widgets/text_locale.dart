import 'package:flutter/widgets.dart';

/// The locale [Text] and [RichText] pick their fonts by under [context], or
/// null where the platform's own applies.
///
/// Han characters are drawn otherwise in Japanese than in Chinese, and lines
/// are as high as their fonts, so what lays text out by itself, with a
/// [TextPainter], gives it this locale to draw and measure as they do.
///
/// It is the app's ([Localizations.maybeLocaleOf]). From Flutter 3.52 on it is
/// null in an app that chose none.
///
/// See also:
///
///  * `readerTextStyleOf`, what the reader's settings ask of such text.
Locale? textLocaleOf(BuildContext context) {
  final locale = Localizations.maybeLocaleOf(context);
  if (locale != _unchosen) return locale;
  // `Localizations.isDefaultLocaleOf` tells, which Flutter 3.47 does not have.
  // Asked of the widget itself, the answer is right on every version.
  final text = RichText(
    text: const TextSpan(),
    textDirection: TextDirection.ltr,
  ).createRenderObject(context);
  final drawn = text.locale;
  text.dispose();
  return drawn;
}

/// The locale of an app that chose none.
const _unchosen = Locale('en', 'US');
