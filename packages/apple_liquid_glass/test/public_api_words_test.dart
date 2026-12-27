import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/api_listing.dart';

/// One thing has one word in the public API. Each word here was a second one
/// for a thing that has the word beside it.
void main() {
  const instead = {
    r'\bgroupValue\b': 'value',
    r'\bsemanticsLabel\b': 'semanticLabel',
    r'\bString\? label\b': 'semanticLabel',
    r'\bonVeto\b': 'onDismissAttempt',
    r'\bdrainEvents\b': 'onEvent',
    r'\bcompletion\b': 'onComplete',
    r'\bbool\?? selected\b(?! *\})': 'isSelected',
    r'\bbool\?? highlighted\b': 'isHighlighted',
    r'Widget Function\(BuildContext(?:, T)?\)\? preview\b': 'previewBuilder',
    r'\bRoute<.*Function\(\)\? on[A-Z]\w*\b': 'openRoute',
  };

  test('a thing has the word the rest of the API has for it', () {
    // How strongly a pose shows a highlight, of the values a builder is given.
    const kept = {'GlassHighlight', 'PressInteraction'};
    final found = [
      for (final declaration in readApiListing(
        File('test/api/public_api.txt').readAsStringSync(),
      ))
        if (!declaration.reExported && !kept.contains(declaration.name))
          for (final line in [declaration.header, ...declaration.lines])
            for (final MapEntry(key: word, value: own) in instead.entries)
              if (RegExp(word).hasMatch(line))
                '${declaration.name}: ${line.trim()} is $own elsewhere',
    ];
    expect(found, isEmpty);
  });
}
