import 'dart:io';

import 'package:api_listing/motion_reads.dart';
import 'package:flutter_test/flutter_test.dart';

/// What no selection asks: hosts and commands of the clock's own do.
const _askedByHosts = {
  // The kernel's own parts.
  'Motion.clock',
  'Motion.now',
  'Motion.restTime',
  'MotionInternal.debugCommands',
  'MotionInternal.muted',
  'MotionInternal.selectPiece',
  'MotionSelect.select',
  // Commands that answer.
  'GlassContainerMotion.take',
  'MotionScroll.handle',
  // What a layout would do, and which row took another's place, asked as they
  // are given.
  'LayoutMotionHosting.keepsLeaving',
  'LayoutMotionHosting.moves',
  'MenuMotionInternal.indexOf',
};

void main() {
  test('every member of a motion that answers from state of its own reads '
      'the time on every way, so that a selection hears it change', () async {
    final missed = {
      for (final read in await unfollowedReads(Directory.current))
        read.split(':').first: read,
    };
    expect(
      [
        for (final MapEntry(key: member, value: read) in missed.entries)
          if (!_askedByHosts.contains(member)) read,
      ],
      isEmpty,
      reason:
          'Read Motion.now first, or wrap the answer in followed() '
          '(lib/src/motion_laws/followed.dart).',
    );
    expect(missed.keys, containsAll(_askedByHosts));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
