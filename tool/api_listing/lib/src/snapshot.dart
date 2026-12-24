import 'dart:io';

import 'package:api_listing/src/diff.dart';
import 'package:api_listing/src/listing.dart';

/// Whether the environment asks the snapshot files to be rewritten:
/// `UPDATE_API=1`.
bool get updateRequested => Platform.environment['UPDATE_API'] == '1';

/// The command that rewrites the snapshot files, run from the package root.
const regenerateCommand = 'UPDATE_API=1 flutter test test/public_api_test.dart';

/// Holds [listing] to the reviewed files under `test/api/` of the package in
/// the working directory: its declarations to `public_api.txt`, its names to
/// `public_names.txt`, the types its signatures leak to
/// `internal_in_signatures.txt` and the classes it leaves open to
/// `open_classes.txt`; and a public parameter may not have a private name.
///
/// Returns what does not hold, empty where all of it does. Where
/// [updateRequested], it writes the files instead.
List<String> checkPublicApi(ApiListing listing) => [
  ?checkSnapshot(
    File('test/api/public_api.txt'),
    listing.api,
    update: updateRequested,
  ),
  ?checkSnapshot(
    File('test/api/public_names.txt'),
    listing.names,
    update: updateRequested,
  ),
  ?checkAllowlist(
    File('test/api/internal_in_signatures.txt'),
    listing.leaks,
    heading: _leakHeading,
    update: updateRequested,
  ),
  ?checkAllowlist(
    File('test/api/open_classes.txt'),
    listing.open,
    heading: _openHeading,
    update: updateRequested,
  ),
  for (final parameter in listing.privateParameters)
    'A public parameter has a private name: $parameter',
];

/// Holds [actual] to the reviewed text in [file].
///
/// Returns null when they are equal, or a message with a line diff when they
/// differ. With [update] it writes [actual] to [file] instead and returns
/// null.
String? checkSnapshot(File file, String actual, {required bool update}) {
  if (update) {
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(actual);
    return null;
  }
  final expected = file.existsSync() ? file.readAsStringSync() : '';
  if (expected == actual) return null;
  return '${file.path} differs from the generated listing '
      '(- reviewed file, + generated now):\n'
      '${lineDiff(expected, actual)}\n'
      'Review the change, then regenerate from the package root:\n'
      '  $regenerateCommand';
}

const _leakHeading =
    'Public signatures name types that no public library exports; export '
    'the type, or mark the member @internal:';

const _openHeading =
    'An app can implement these classes, and each member added to one later '
    'breaks that app. Say what an app may do with it: final for a value, base '
    'for a class it extends, abstract interface for one it implements:';

/// Holds [found] to the allowlist in [file], one entry per line.
///
/// Returns null when they hold the same entries, or a message naming the
/// entries [found] adds, under [heading], and the listed entries it no longer
/// has: the list only shrinks, so a fixed entry leaves the file in the same
/// change. With [update] it writes [found] to [file] instead and returns
/// null.
String? checkAllowlist(
  File file,
  List<String> found, {
  required String heading,
  required bool update,
}) {
  final sorted = found.toSet().toList();
  sorted.sort();
  if (update) {
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(sorted.isEmpty ? '' : '${sorted.join('\n')}\n');
    return null;
  }
  final listed = file.existsSync()
      ? {
          for (final line in file.readAsLinesSync())
            if (line.trim().isNotEmpty) line.trim(),
        }
      : <String>{};
  final added = [
    for (final entry in sorted)
      if (!listed.contains(entry)) entry,
  ];
  final fixed = [
    for (final entry in listed)
      if (!sorted.contains(entry)) entry,
  ];
  fixed.sort();
  if (added.isEmpty && fixed.isEmpty) return null;
  return [
    if (added.isNotEmpty) ...[
      heading,
      for (final entry in added) '  $entry',
    ],
    if (fixed.isNotEmpty) ...[
      'These entries of ${file.path} no longer occur; remove them:',
      for (final entry in fixed) '  $entry',
    ],
  ].join('\n');
}
