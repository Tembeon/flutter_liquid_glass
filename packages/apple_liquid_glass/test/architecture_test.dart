import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/api_listing.dart';

final _motionValueMember = RegExp(
  r'^ +(?:late )?(?:final )?MotionValue<.*> (?:get )?\w+$',
);

void main() {
  // The events are `abstract final`, so that one more breaks no switch of an
  // app's; what an exhaustive switch would say of our own hosts is said here.
  test('the host of a motion law takes every event the law tells it', () {
    const hosts = {
      'LensEvent': 'raw/selector.dart',
      'MenuEvent': 'widgets/presentations/menu_anchor.dart',
      'PageControlEvent': 'raw/page_control.dart',
      'SheetEvent': 'raw/sheet_view.dart',
      'SliderEvent': 'raw/slider.dart',
      'SwitchEvent': 'raw/switch.dart',
    };
    final declared = readApiListing(
      File('test/api/public_api.txt').readAsStringSync(),
    ).where((declaration) => !declaration.byReference);
    final events = {
      for (final declaration in declared)
        if (declaration.header.startsWith('abstract final class') &&
            declaration.name!.endsWith('Event'))
          declaration.name!,
    };
    expect(events, hosts.keys.toSet());
    for (final MapEntry(key: event, value: host) in hosts.entries) {
      final source = File('lib/src/$host').readAsStringSync();
      final kinds = [
        for (final declaration in declared)
          if (declaration.superclass == event) declaration.name!,
      ];
      expect(kinds, isNotEmpty, reason: event);
      expect(
        kinds.where(
          (kind) => !RegExp('(?:case|[|]) $kind\\(').hasMatch(source),
        ),
        isEmpty,
        reason: '$host has a case for each $event',
      );
    }
  });

  test('a motion law shows how far it is and lets nobody move it but by its '
      'commands: no member of one is a MotionValue', () {
    final writable = [
      for (final declaration in readApiListing(
        File('test/api/public_api.txt').readAsStringSync(),
      ))
        if (declaration.library.endsWith('/motion_laws.dart') &&
            declaration.hasMembers)
          for (final member in declaration.members)
            if (_motionValueMember.hasMatch(member.first))
              '${declaration.name}: ${member.first.trim()}',
    ];
    expect(writable, isEmpty);
  });

  group('public libraries', () {
    final export = RegExp(
      r'''export\s+'([^']+)'\s*(show\s+([^;]*))?;''',
      multiLine: true,
    );
    final libraries = [
      for (final folder in ['lib', 'lib/motion'])
        ...Directory(folder).listSync().whereType<File>().where(
          (file) => file.path.endsWith('.dart'),
        ),
    ];

    test('export their own files by show lists only', () {
      final offenders = <String>[];
      for (final library in libraries) {
        for (final match in export.allMatches(library.readAsStringSync())) {
          final uri = match.group(1)!;
          final source = uri.startsWith('src/') || uri.startsWith('../src/');
          final whole = !source && !uri.startsWith('package:');
          if (whole) continue;
          // The controls take the renderer's shapes and fields.
          final foreign =
              uri.startsWith('package:') &&
              uri != 'package:liquid_glass_renderer/painting.dart';
          if (foreign || match.group(2) == null) {
            offenders.add('${library.path}: $uri');
          }
        }
      }
      expect(offenders, isEmpty);
    });

    test('show no internal name', () {
      final offenders = <String>[];
      for (final library in libraries) {
        for (final match in export.allMatches(library.readAsStringSync())) {
          final names = match.group(3);
          if (names == null || match.group(1)!.startsWith('package:')) continue;
          final source = File(
            '${library.parent.path}/${match.group(1)}',
          ).readAsStringSync();
          for (final name in names.split(',').map((name) => name.trim())) {
            final declared = RegExp(
              r'((?:^@\w+(?:\([^)]*\))?\n)*)^[^\n/]*?'
              r'(?:class|enum|typedef|mixin|extension)\s+(?:const\s+)?'
              '$name\\b',
              multiLine: true,
            ).firstMatch(source);
            if (declared?.group(1)?.contains('@internal') ?? false) {
              offenders.add('${library.path}: $name');
            }
          }
        }
      }
      expect(offenders, isEmpty);
    });
  });
}
