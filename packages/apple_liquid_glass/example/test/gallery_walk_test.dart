// Walks every page of the gallery as a hand uses it, and holds it to motion:
// whatever is dragged, pressed, let go of or caught on its way, nothing a page
// draws jumps.
//
// A failure names its page, its seed, the frame and what was done before it.
// The suite takes one short walk a page, of the seed that is its place in the
// gallery, so each look, direction and setting comes up; the jumps longer walks
// found are held in gallery_continuity_test.dart. To walk on, when hunting:
// --dart-define=GALLERY_SEEDS=8, from another seed with GALLERY_FROM, or those
// of GALLERY_LIST=9003,9018, on the pages of GALLERY_PAGE=Player,Pads.
// GALLERY_STEPS is the length of a walk, GALLERY_OUT a file that gets what each
// finds, and GALLERY_TRACE=240-250 prints what those frames drew.
// GALLERY_RENDERER=liquid walks in real glass: what stands on the glass is held
// as in the suite, and no canvas draws the glass itself.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/gallery_walk.dart';

const _seeds = int.fromEnvironment('GALLERY_SEEDS');
const _from = int.fromEnvironment('GALLERY_FROM');
const _list = String.fromEnvironment('GALLERY_LIST');
const _pages = String.fromEnvironment('GALLERY_PAGE');
const _short = _seeds == 0 && _list == '';
const _steps = int.fromEnvironment(
  'GALLERY_STEPS',
  defaultValue: _short ? 2 : 12,
);
const _out = String.fromEnvironment('GALLERY_OUT');

void main() {
  for (final (index, page) in walkedPages.indexed) {
    if (_pages.isNotEmpty && !_pages.split(',').contains(page.name)) continue;
    for (final seed
        in _list.isNotEmpty
            ? [for (final seed in _list.split(',')) int.parse(seed)]
            : _seeds > 0
            ? [for (var i = 0; i < _seeds; i++) _from + i]
            : [index]) {
      testWidgets('nothing jumps on ${page.name} ($seed)', (tester) async {
        final found = await walkPage(tester, page, seed, steps: _steps);
        if (_out.isNotEmpty) {
          File(_out).writeAsStringSync(
            '==== ${page.name} $seed\n${found.join('\n')}\n',
            mode: FileMode.append,
          );
        }
        if (found.isNotEmpty) {
          fail('${found.length} jumps:\n${found.join('\n')}');
        }
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }
  }
}
