import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// The locale [RichText], and with it [Text], picks its fonts by under
/// [context], which text laid out by itself has to pick its own by: Han
/// characters are drawn otherwise under another.
///
/// It is the app's ([Localizations.maybeLocaleOf]). From Flutter 3.52 on it is
/// null in an app that chose none, where the platform's own applies
/// (`Localizations.isDefaultLocaleOf`, which 3.47 does not have): asked of
/// [RichText] itself, the answer is the same on every version.
@internal
Locale? textLocaleOf(BuildContext context) {
  final text = RichText(
    text: const TextSpan(),
    textDirection: TextDirection.ltr,
  ).createRenderObject(context);
  final locale = text.locale;
  text.dispose();
  return locale;
}
