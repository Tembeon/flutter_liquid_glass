import 'dart:io';

import 'package:api_listing/api_listing.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/api_listing.dart';

void main() {
  final classes = {
    for (final declaration in readApiListing(
      File('test/api/public_api.txt').readAsStringSync(),
    ))
      if (declaration.kind == 'class' && !declaration.byReference)
        declaration.name!: declaration,
  };

  Set<String> overridesOf(ListedDeclaration declaration) => {
    for (final member in declaration.members)
      if (member.first.startsWith('  overrides:'))
        for (final name
            in member.join(' ').substring('  overrides:'.length).split(','))
          name.trim(),
  };

  bool describesItself(ListedDeclaration? declaration) {
    if (declaration == null) return false;
    final overrides = overridesOf(declaration);
    return declaration.header.contains('Diagnosticable') ||
        overrides.contains('toString') ||
        overrides.contains('debugFillProperties') ||
        describesItself(classes[declaration.superclass]);
  }

  test('every public class with value equality says what it holds, but the '
      'ones test/api/equality_without_to_string.txt lists', () {
    final found = [
      for (final declaration in classes.values)
        if (overridesOf(declaration).contains('==') &&
            !describesItself(declaration))
          declaration.name!,
    ]..sort();
    final file = File('test/api/equality_without_to_string.txt');
    if (updateRequested) {
      file.writeAsStringSync(found.isEmpty ? '' : '${found.join('\n')}\n');
      return;
    }
    final listed = [
      for (final line in file.readAsLinesSync())
        if (line.trim().isNotEmpty) line.trim(),
    ];
    expect(
      found,
      listed,
      reason:
          'A public class that overrides == also overrides toString or '
          'mixes in Diagnosticable (dart-flutter.md section 2). The list only '
          'shrinks: give a new class a toString, and drop a fixed one from '
          '${file.path} (or regenerate it with UPDATE_API=1).',
    );
  });

  test('every raw core widget fills its diagnostics', () {
    expect([
      for (final declaration in classes.values)
        if (declaration.name!.startsWith('RawGlass') &&
            (declaration.superclass?.endsWith('Widget') ?? false) &&
            !overridesOf(declaration).contains('debugFillProperties'))
          declaration.name,
    ], isEmpty);
  });
}
