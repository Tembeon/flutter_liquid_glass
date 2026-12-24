import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/api_listing.dart';

/// The rule for a time in the public API, which the architecture page states:
/// a [Duration] on a `Glass…` name, seconds on a motion's and a law's.
void main() {
  final listing = readApiListing(
    File('test/api/public_api.txt').readAsStringSync(),
  );
  final motion = motionNames(listing);
  // By their sources: other libraries list some laws, and theirs lists the
  // values the laws take.
  final laws = {
    for (final file in Directory('lib/src/motion_laws').listSync())
      if (file is File)
        for (final match in RegExp(
          r'\b(?:class|mixin|enum|type)(?: const)? (\w+)',
        ).allMatches(file.readAsStringSync()))
          match.group(1),
  };
  final written = [
    for (final declaration in listing)
      if (!declaration.byReference && !declaration.reExported) declaration,
  ];
  bool inSeconds(ListedDeclaration declaration) =>
      motion.contains(declaration.declares) ||
      laws.contains(declaration.declares);

  test('a time on a Glass name is a Duration', () {
    // The words a time is named with, as a name or at the end of one.
    final time = RegExp(
      r'\b(?:double|num|int)\??(?: get)? '
      r'((?:\w*(?:D|\bd)(?:elay|uration)|\w*(?:S|\bs)(?:tagger|econds)|'
      r'\w*(?:P|\bp)eriod|\w*(?:T|\bt)ime(?:out)?|\w*(?:H|\bh)old|'
      r'\w*(?:W|\bw)ait|\w*(?:I|\bi)nterval))\b',
    );
    const numbers = {
      // Minutes on a clock's face, not a time that passes.
      'GlassCompactDatePicker.minuteInterval',
      'GlassCountDownPicker.minuteInterval',
      'GlassTimePicker.minuteInterval',
      // Still in seconds, as the law of the islands it is handed to.
      'GlassContainerChange.delay',
    };
    final found = {
      for (final declaration in written)
        if (!inSeconds(declaration))
          for (final line in [declaration.header, ...declaration.lines])
            for (final match in time.allMatches(line))
              '${declaration.declares}.${match.group(1)}',
    };
    expect(found.difference(numbers), isEmpty, reason: 'Take a Duration.');
    expect(numbers.difference(found), isEmpty, reason: 'No longer there.');
  });

  test('a time of a motion or a law is in seconds', () {
    const flutters = {
      // The stamps of the engine's frames and pointer events.
      '  abstract double stamp(Duration timeStamp)',
      '  static Duration Function()? debugEngineNow',
      '  static Duration Function()? debugPointerClockOffset',
      // For `ScrollController.animateTo`, with the curve.
      '  static const Duration duration',
    };
    final found = {
      for (final declaration in written)
        if (inSeconds(declaration))
          for (final line in [declaration.header, ...declaration.lines])
            if (line.contains(RegExp(r'\bDuration\b'))) line,
    };
    expect(found.difference(flutters), isEmpty, reason: 'Take seconds.');
    expect(flutters.difference(found), isEmpty, reason: 'No longer there.');
  });
}
