import 'dart:io';

import 'package:api_listing/listed_fields.dart';
import 'package:flutter_test/flutter_test.dart';

const _navigation = 'lib/src/widgets/navigation';
const _presentations = 'lib/src/widgets/presentations';

/// Code that compares or copies a value field by field, where a field added
/// later and left out shows as a stale bar or a lost option, not as an error.
typedef _Listing = ({
  String of,
  String declaredIn,
  String by,
  String from,
  String to,
});

const List<_Listing> _listings = [
  (
    of: 'GlassBarDeclaration',
    declaredIn: '$_navigation/bar.dart',
    by: '$_navigation/bar_edits.dart',
    from: '_Edit _editOf(',
    to: '// What changes from each',
  ),
  (
    of: 'GlassBarButton',
    declaredIn: '$_navigation/bar_entry.dart',
    by: '$_navigation/bar_edits.dart',
    from: 'bool _drawnAlike(',
    to: '    if (!same) return false;',
  ),
  (
    of: 'GlassMenuSection',
    declaredIn: '$_presentations/menu_entries.dart',
    by: '$_presentations/pop_up_button.dart',
    from: '            GlassMenuSection(\n',
    to: '          GlassSubmenu(',
  ),
  (
    of: 'GlassSubmenu',
    declaredIn: '$_presentations/menu_entries.dart',
    by: '$_presentations/pop_up_button.dart',
    from: '            GlassSubmenu(\n',
    to: '          _ => entry',
  ),
  (
    of: 'ChromeEdges',
    declaredIn: '$_navigation/chrome.dart',
    by: '$_navigation/chrome.dart',
    from: '    return ChromeEdges(\n',
    to: '    );',
  ),
  (
    of: 'GlassChrome',
    declaredIn: '$_navigation/chrome.dart',
    by: '$_navigation/chrome.dart',
    from: '  GlassChrome withEdges(',
    to: '      );',
  ),
];

String _between(String source, String from, String to) {
  final start = source.indexOf(from);
  expect(start, isNonNegative, reason: from);
  final end = source.indexOf(to, start + from.length);
  expect(end, isNonNegative, reason: to);
  return source.substring(start, end);
}

/// The fields a class works out from those its member names, so that two
/// values equal in the others are equal in them.
const _workedOut = {
  'GlassMaterialContext.==: _opaqueShare',
  'Spring.lerp: isImmediate',
  '_RoleTextScaler.==: factor',
};

void main() {
  test('every class of the package names all its fields where it lists them '
      'by hand', () {
    expect(fieldsLeftOut(Directory('lib')).toSet(), _workedOut);
  });

  for (final (:of, :declaredIn, :by, :from, :to) in _listings) {
    test('$by names every field of $of', () {
      final declared = File(declaredIn).readAsStringSync();
      final head = RegExp('class (?:const )?$of\\b').firstMatch(declared)!;
      final fields = {
        for (final match
            in RegExp(
              r'\bfinal [\w<>?,. ()]+? (\w+)(?: =|,|;)',
            ).allMatches(
              declared.substring(
                head.start,
                declared.indexOf('\n}', head.start),
              ),
            ))
          match[1]!,
      };
      expect(fields, isNotEmpty);
      final listing = _between(File(by).readAsStringSync(), from, to);
      expect([
        for (final field in fields)
          if (!RegExp('\\b$field\\b').hasMatch(listing)) field,
      ], isEmpty);
    });
  }
}
