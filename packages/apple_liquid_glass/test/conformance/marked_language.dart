import 'package:apple_liquid_glass/foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Loads a language whose every word is marked, for the locale [name], and
/// English for any other.
class const MarkedLanguage() extends LocalizationsDelegate<GlassLocalizations> {
  static const name = 'qaa';

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<GlassLocalizations> load(Locale locale) => SynchronousFuture(
    locale.languageCode == name
        ? const _MarkedLocalizations()
        : const DefaultGlassLocalizations(),
  );

  @override
  bool shouldReload(MarkedLanguage old) => false;
}

// Each string is its own name, so one that is added is marked as well.
final class const _MarkedLocalizations() extends GlassLocalizations {
  @override
  int get firstDayOfWeek => DateTime.monday;

  // The harness knows an open calendar by its month.
  @override
  String monthYear(DateTime month) =>
      const DefaultGlassLocalizations().monthYear(month);

  @override
  String noSuchMethod(Invocation invocation) =>
      '~${'${invocation.memberName}'.split('"')[1]}';
}
