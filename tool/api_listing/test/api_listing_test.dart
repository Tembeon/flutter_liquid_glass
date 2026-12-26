import 'dart:io';

import 'package:api_listing/api_listing.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  late Directory temp;
  late Directory sample;

  setUpAll(() {
    temp = copyFixtures();
    sample = Directory('${temp.path}/sample');
  });

  tearDownAll(() => temp.deleteSync(recursive: true));

  test('lists the fixture as the reviewed listing', () async {
    final listing = await listApi(sample);
    final expected = File('test/expected_api.txt').readAsStringSync();
    expect(lineDiff(expected, listing.api), isEmpty);
  });

  test('lists every exported name once, re-exports included', () async {
    final listing = await listApi(sample);
    expect(
      listing.names,
      'Callback\nExtra\nGadget\nMode\nPair\nPanel\nPaneled\nPort\nShown\n'
      'Value\nWidget\ntop\n',
    );
  });

  test('finds the types public signatures leak', () async {
    final listing = await listApi(sample);
    expect(listing.leaks, [
      'Engine in Callback',
      'Engine in Widget.make',
      'Hidden from package:dep in Widget.hidden',
      '_Base in Widget',
    ]);
  });

  test('finds the public parameters with private names', () async {
    final listing = await listApi(sample);
    expect(listing.privateParameters, ['_level in Gadget.tune']);
    expect(
      checkPublicApi(listing).last,
      'A public parameter has a private name: _level in Gadget.tune',
    );
  });

  test(
    'finds the classes an app can implement without being told so',
    () async {
      final listing = await listApi(sample);
      expect(listing.open, ['Extra', 'Gadget', 'Pair', 'Widget']);
      expect(checkPublicApi(listing), contains(contains('  Gadget\n  Pair')));
    },
  );

  test('gives the same texts on every run', () async {
    final first = await listApi(sample);
    final second = await listApi(sample);
    expect(second.api, first.api);
    expect(second.names, first.names);
    expect(second.leaks, first.leaks);
    expect(second.privateParameters, first.privateParameters);
    expect(second.open, first.open);
  });

  test('an allowlist fails on an added and on a fixed entry', () {
    final file = File('${temp.path}/allow.txt');
    file.writeAsStringSync('A in B\nC in D\n');
    String? check(List<String> found, {bool update = false}) =>
        checkAllowlist(file, found, heading: 'Added:', update: update);
    expect(check(['A in B', 'C in D']), isNull);
    final failure = check(['A in B', 'E in F']);
    expect(failure, startsWith('Added:\n'));
    expect(failure, contains('  E in F'));
    expect(failure, contains('  C in D'));
    expect(check(['E in F'], update: true), isNull);
    expect(file.readAsStringSync(), 'E in F\n');
  });

  test('a snapshot fails with a line diff', () {
    final file = File('${temp.path}/snapshot.txt');
    file.writeAsStringSync('a\nb\nc\nd\n');
    final failure = checkSnapshot(file, 'a\nb\nx\nd\n', update: false);
    expect(failure, contains('@@ line 1 @@\n  a\n  b\n- c\n+ x\n  d'));
    expect(checkSnapshot(file, 'a\nb\nc\nd\n', update: false), isNull);
  });
}
