// The toasts in a window that changes its size: they keep to their place in it
// in the frame it changes, as all else of the app does, over the keyboard too.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _icon = SizedBox.square(dimension: 20);

final _page = GlobalKey();

/// An app of tabs, whose bars stand elsewhere in a wide window than in a narrow
/// one, with its toasts at [alignment].
Widget _app(AlignmentGeometry alignment) => GlassTestApp(
  builder: (context, child) =>
      GlassToaster(alignment: alignment, child: child!),
  home: GlassTabScaffold(
    tabs: [
      for (final name in ['Mail', 'Notes'])
        GlassTab(
          id: name,
          icon: _icon,
          label: Text(name),
          builder: (_) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(title: Text(name)),
            child: SizedBox.expand(key: name == 'Mail' ? _page : null),
          ),
        ),
    ],
  ),
);

GlassToastEntry _toast(String title) => showGlassToast(
  context: _page.currentContext!,
  duration: null,
  toast: GlassToast(title: Text(title)),
);

Rect _rectOf(WidgetTester tester, String title) => tester.getRect(
  find.ancestor(of: find.text(title), matching: find.byType(GlassToast)),
);

void main() {
  for (final alignment in [
    AlignmentDirectional.topCenter,
    AlignmentDirectional.topEnd,
    AlignmentDirectional.center,
    AlignmentDirectional.bottomStart,
    AlignmentDirectional.bottomCenter,
  ]) {
    for (final (from, to) in [
      (GlassTestWindows.iPhone, GlassTestWindows.iPhoneLandscape),
      (GlassTestWindows.iPhoneLandscape, GlassTestWindows.iPhone),
      (GlassTestWindows.iPadFull, GlassTestWindows.iPadPro11),
      (GlassTestWindows.iPadPro11, GlassTestWindows.iPadWindowSmallest),
      (GlassTestWindows.iPadWindowSmallest, GlassTestWindows.iPadPro11),
    ]) {
      testWidgets('toasts at $alignment stand at once as the window goes from '
          'an ${from.name} to an ${to.name}', (tester) async {
        from.apply(tester);
        await tester.pumpWidget(_app(alignment));
        _toast('Copied');
        _toast('Saved to Files');
        await tester.settleMotion();
        to.apply(tester);
        await tester.pumpMotionFrames(1);
        List<Rect> drawn() => [
          for (final title in ['Copied', 'Saved to Files'])
            _rectOf(tester, title),
        ];
        final first = drawn();
        await tester.settleMotion();
        final rest = drawn();
        for (final (i, rect) in first.indexed) {
          expect(rect, rectMoreOrLessEquals(rest[i], epsilon: 0.01));
        }
      });
    }
  }

  testWidgets('a toast that comes in while the window turns comes in where it '
      'goes', (tester) async {
    Future<List<double>> offsets({required bool turned}) async {
      (turned ? GlassTestWindows.iPhone : GlassTestWindows.iPhoneLandscape)
          .apply(tester);
      await tester.pumpWidget(_app(Alignment.bottomCenter));
      await tester.settleMotion();
      final entry = _toast('Copied');
      await tester.pumpMotionFrames(6);
      if (turned) GlassTestWindows.iPhoneLandscape.apply(tester);
      final way = <double>[];
      for (var i = 0; i < 20; i++) {
        await tester.pumpMotionFrames(1);
        way.add(_rectOf(tester, 'Copied').center.dy);
      }
      await tester.settleMotion();
      final rest = _rectOf(tester, 'Copied').center.dy;
      entry.dismiss();
      await tester.settleMotion();
      return [for (final y in way) y - rest];
    }

    final straight = await offsets(turned: false);
    final turned = await offsets(turned: true);
    for (final (i, y) in turned.indexed) {
      expect(y, moreOrLessEquals(straight[i], epsilon: 0.01));
    }
  });

  for (final alignment in [Alignment.topCenter, Alignment.bottomCenter]) {
    testWidgets('a toast at $alignment goes on from where it stands in the '
        'window it was turned in, as the toaster is built again, another comes '
        'and it leaves', (tester) async {
      for (final since in [5, 40]) {
        for (final what in ['again', 'another', 'leaves']) {
          GlassTestWindows.iPhone.apply(tester);
          await tester.pumpWidget(_app(alignment));
          await tester.settleMotion();
          final entry = _toast('Copied');
          final probe = GlassContinuityProbe(tester);
          await probe.pump(3);
          GlassTestWindows.iPhoneLandscape.apply(tester);
          await probe.pump(since);
          probe.takeJumps();
          GlassToastEntry? other;
          switch (what) {
            case 'again':
              await tester.pumpWidget(_app(alignment));
            case 'another':
              other = _toast('Another');
            case 'leaves':
              entry.dismiss();
          }
          await probe.pump(20);
          expect(probe.takeJumps(), isEmpty, reason: '$what after $since');
          entry.dismiss();
          other?.dismiss();
          await tester.settleMotion();
        }
      }
    });
  }

  testWidgets('toasts at the bottom ride on the keyboard', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app(Alignment.bottomCenter));
    tester.setGlassKeyboardInset(100);
    _toast('Copied');
    await tester.settleMotion();
    final height = GlassTestWindows.iPhone.size.height;
    double over(double keyboard) =>
        height - keyboard - _rectOf(tester, 'Copied').bottom;
    final gap = over(100);
    for (final keyboard in [130.0, 190.0, 260.0, 310.0, 336.0]) {
      tester.setGlassKeyboardInset(keyboard);
      await tester.pumpMotionFrames(1);
      expect(over(keyboard), moreOrLessEquals(gap, epsilon: 0.01));
    }
  });

  for (final alignment in [
    Alignment.topCenter,
    Alignment.center,
    Alignment.bottomCenter,
  ]) {
    for (final goes in [false, true]) {
      testWidgets('toasts at $alignment make room for one that '
          '${goes ? 'goes' : 'comes'} on their spring while the keyboard '
          'moves', (tester) async {
        // Where a toast that stays stands, from the end of the room that the
        // keyboard takes along.
        Future<List<double>> way({required bool keyboard}) async {
          GlassTestWindows.iPhone.apply(tester);
          tester.setGlassKeyboardInset(100);
          await tester.pumpWidget(_app(alignment));
          final entries = [_toast('Copied')];
          await tester.pumpMotionFrames(1);
          if (goes) entries.add(_toast('Saved to Files'));
          await tester.settleMotion();
          final stays = goes && alignment.y > 0 ? 'Saved to Files' : 'Copied';
          final offsets = <double>[];
          for (var frame = 0; frame < 24; frame++) {
            final rise = keyboard ? 11.0 * (frame + 1) : 0.0;
            tester.setGlassKeyboardInset(100 + rise);
            if (frame == 4) {
              if (goes) {
                entries.removeAt(alignment.y > 0 ? 0 : 1).dismiss();
              } else {
                entries.add(_toast('Saved to Files'));
              }
            }
            await tester.pumpMotionFrames(1);
            offsets.add(
              _rectOf(tester, stays).center.dy + rise * (alignment.y + 1) / 2,
            );
          }
          for (final entry in entries) {
            entry.dismiss();
          }
          await tester.settleMotion();
          return offsets;
        }

        final still = await way(keyboard: false);
        final moving = await way(keyboard: true);
        for (final (i, y) in moving.indexed) {
          expect(y, moreOrLessEquals(still[i], epsilon: 0.01), reason: '$i');
        }
      });
    }
  }
}
