import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/api_listing.dart';

/// `dart fix` applies a change to a file that imports one of the libraries the
/// change names, and leaves every other file as it is without a word.
void main() {
  test('a change of the dart fix data names every library that shows its '
      'class', () {
    final shownBy = <String, Set<String>>{};
    for (final declaration in readApiListing(
      File('test/api/public_api.txt').readAsStringSync(),
    )) {
      if (declaration.declares case final name?) {
        (shownBy[name] ??= {}).add(
          declaration.library.replaceFirst('package:apple_liquid_glass/', ''),
        );
      }
    }
    final changes = File('lib/fix_data.yaml')
        .readAsStringSync()
        .split(RegExp('^ {2}- title: ', multiLine: true))
        .skip(1);
    final silent = [
      for (final change in changes)
        if (_missing(change, shownBy) case final libraries
            when libraries.isNotEmpty)
          '${change.split('\n').first}: ${libraries.join(', ')}',
    ];
    expect(changes, hasLength(greaterThan(200)));
    expect(silent, isEmpty);
  });
}

Set<String> _missing(String change, Map<String, Set<String>> shownBy) {
  final [element, changed, ...] = change.split('    changes:');
  final named = RegExp(
    r"^ +(?:in)?(\w+): '(\w+)'$",
    multiLine: true,
  ).allMatches(element).toList();
  // The class of a member, or what has a name of its own.
  final own = named.last;
  // One that is renamed itself shows by its new name.
  final renamed = own[0]!.contains(' in')
      ? null
      : RegExp(r"newName: '(\w+)'").firstMatch(changed)?[1];
  final uris = RegExp(r'uris:([^\]]+)\]').firstMatch(element)![1]!;
  return {...?shownBy[renamed ?? own[2]]}
    ..removeAll(RegExp("'([^']+)'").allMatches(uris).map((uri) => uri[1]));
}
