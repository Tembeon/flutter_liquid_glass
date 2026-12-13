import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'kinesis_api.dart';

/// Members of exported classes that may name `Spring`, each with its reason.
const _allowed = {
  // The app's own springs for a menu, over the measured law the menu keeps
  // in its tuning.
  'GlassMenuMotionStyle.GlassMenuMotionStyle',
  'GlassMenuMotionStyle.close',
  'GlassMenuMotionStyle.copyWith',
  'GlassMenuMotionStyle.highlight',
  'GlassMenuMotionStyle.open',
  'GlassMenuMotionStyle.submenu',
  // The app's own springs for a sheet, over the measured law the sheet
  // keeps in its tuning, and the law that takes them.
  'GlassSheetMotionStyle.GlassSheetMotionStyle',
  'GlassSheetMotionStyle.copyWith',
  'GlassSheetMotionStyle.flingSpring',
  'GlassSheetMotionStyle.spring',
  'SheetMotion.SheetMotion',
  'SheetMotion.SheetMotion.presented',
  // The app's own choice of spring for its theme change.
  'GlassScope.GlassScope',
  'GlassScope.themeSpring',
  // The spring of the app's own `withSpring` around a change of the items,
  // which the selector reads as its layout spring and hands on.
  'LensMotion.reslot',
  // The spring of the app's own `withSpring` around an island's arrival,
  // which the identity layer hands on.
  'GlassIslandMotion.materialize',
  'GlassIslandMotion.fadeIn',
  'GlassIslandMotion.fadeInFrom',
  // The spring of the app's own `withSpring` around a change of an island's
  // tint, which its container's resolve hands on.
  'GlassIslandMotion.tintTo',
  // The spring of the app's own `withSpring` around a union member's arrival
  // or leave, which its container's resolve hands on.
  'GlassIslandMotion.showContent',
  'GlassIslandMotion.leaveContent',
  // The app's own variant of the container law: the spring its islands move
  // on, and the springs of the partner's swell and push.
  'GlassContainerVariant.GlassContainerVariant',
  'GlassContainerVariant.spring',
  'GlassPartnerTuning.GlassPartnerTuning',
  'GlassPartnerTuning.kickBack',
  'GlassPartnerTuning.kickOut',
  'GlassPartnerTuning.pulseHeightDown',
  'GlassPartnerTuning.pulseUp',
  'GlassPartnerTuning.pulseWidthDown',
};

final _classHeader = RegExp(
  r'^(?:(?:abstract|final|sealed|base|interface|mixin)\s+)*'
  r'(?:class|mixin|enum|extension type|extension)\s+(\w+)',
);
final _spring = RegExp(r'\bSpring\b');
final _name = RegExp(r'(\w+)\s*(?:[({=]|$)');

String _memberName(String first, String owner) {
  final head = first
      .replaceAll(RegExp(r'@\w+\s+'), '')
      .replaceAll(RegExp(r'^(?:const|factory)\s+'), '')
      .trim();
  if (head.startsWith('$owner(') || head.startsWith('$owner.')) {
    return RegExp(r'^[\w.]+').firstMatch(head)!.group(0)!;
  }
  return _name.firstMatch(head)?.group(1) ?? head;
}

/// Lists `Class.member` for every member of an exported class in [listing]
/// whose signature names `Spring` and whose first line is not `@internal`,
/// leaving out the classes of [engine].
List<String> springMembers(String listing, {Set<String> engine = const {}}) {
  final offenders = <String>[];
  String? owner;
  List<String>? member;

  void close() {
    final lines = member;
    member = null;
    if (owner == null || lines == null) return;
    if (!lines.any(_spring.hasMatch)) return;
    if (lines.first.trimLeft().startsWith('@internal')) return;
    offenders.add('$owner.${_memberName(lines.first.trim(), owner)}');
  }

  for (final line in listing.split('\n')) {
    if (line.trim().isEmpty) continue;
    if (!line.startsWith(' ')) {
      close();
      final declared = _classHeader.firstMatch(line)?.group(1);
      owner = engine.contains(declared) ? null : declared;
      continue;
    }
    final continues =
        line.startsWith('   ') ||
        line.trimLeft().startsWith('}') ||
        line.trimLeft().startsWith(')');
    if (continues) {
      member?.add(line);
    } else {
      close();
      member = [line];
    }
  }
  close();
  return offenders;
}

void main() {
  test("the exported API names Spring only for the app's own settings", () {
    final listing = File('test/api/public_api.txt').readAsStringSync();
    final offenders = springMembers(
      listing,
      engine: kinesisNames(listing.split('\n')),
    ).where((member) => !_allowed.contains(member)).toList();
    expect(
      offenders,
      isEmpty,
      reason:
          'A law keeps its springs in its @internal tuning class; these '
          'exported members name Spring:\n${offenders.join('\n')}',
    );
  });

  test('the parser finds a spring in a constructor and skips @internal', () {
    const listing = '''
class A extends Motion
  A({
    Spring spring = ...,
  })
  final double x
  @internal static const Spring hidden
  static const Spring shown
function f (see package:x/x.dart)
re-exported from package:x:
  Spring
''';
    expect(springMembers(listing), ['A.A', 'A.shown']);
  });
}
