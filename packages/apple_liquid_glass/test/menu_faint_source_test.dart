// A menu whose source is faint, as in a page on its way out or under a fade of
// the app's own: what the menu draws of the source is no clearer than that is
// there, so nothing shows at once or goes at once.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

enum _Holder() {
  button,
  plain,
  context,
  popUp,
}

double _shown(GlassContinuityProbe probe, String text) {
  final opacity = RegExp(r'opacity ([\d.]+)');
  return probe.drawn
      .where((line) => line.startsWith('"$text"'))
      .map((line) => double.parse(opacity.firstMatch(line)![1]!))
      .fold(0, (most, one) => one > most ? one : most);
}

Widget _control(_Holder holder) {
  final rows = <GlassMenuEntry>[
    GlassMenuItem(title: 'Rename', onPressed: () {}),
  ];
  return switch (holder) {
    _Holder.button => GlassMenuAnchor(
      menuChildren: rows,
      builder: (_, controller, _) => GlassButton(
        onPressed: controller.open,
        child: const Text('Holder'),
      ),
    ),
    _Holder.plain => GlassMenuAnchor(
      menuChildren: rows,
      builder: (_, controller, _) => GestureDetector(
        onTap: controller.open,
        child: const Text('Holder'),
      ),
    ),
    _Holder.context => GlassContextMenu(
      menuChildren: rows,
      child: const SizedBox(
        width: 200,
        height: 60,
        child: Center(child: Text('Holder')),
      ),
    ),
    _Holder.popUp => GlassPopUpButton<String>(
      value: 'Holder',
      onChanged: (_) {},
      menuChildren: const [
        GlassPopUpItem(value: 'Holder', title: 'Holder'),
        GlassPopUpItem(value: 'Rename', title: 'Rename'),
      ],
    ),
  };
}

Widget _traits({required bool reduced, required Widget child}) =>
    MotionTraitsOverride(
      reduceMotion: reduced,
      prefersCrossFade: reduced,
      child: child,
    );

Future<void> _open(WidgetTester tester, _Holder holder) async {
  if (holder == _Holder.context) {
    await tester.longPress(find.text('Holder'));
  } else {
    await tester.tap(find.text('Holder'));
  }
}

void main() {
  for (final holder in _Holder.values) {
    for (final reduced in [false, true]) {
      final how = '${holder.name}${reduced ? ', under Reduce Motion' : ''}';

      testWidgets('a menu closes into a page that fades as it goes: $how', (
        tester,
      ) async {
        GlassTestWindows.iPhone.apply(tester);
        final navigator = GlobalKey<NavigatorState>();
        final source = MotionSource();
        Widget page(int depth) => GlassPageScaffold(
          navigationBar: GlassNavigationBar(title: Text('Depth $depth')),
          child: Column(
            children: [
              Text('Page $depth'),
              const Spacer(),
              if (depth == 0)
                GlassZoomSource(
                  source: source,
                  child: const SizedBox(width: 180, height: 110),
                )
              else
                _control(holder),
              const Spacer(),
            ],
          ),
        );
        await tester.pumpWidget(
          GlassTestApp(
            home: _traits(
              reduced: reduced,
              child: Navigator(
                key: navigator,
                onGenerateInitialRoutes: (_, _) => [
                  GlassPageRoute<void>(builder: (_) => page(0)),
                ],
              ),
            ),
          ),
        );
        for (final frames in [1, 6, 14, 20]) {
          unawaited(
            navigator.currentState!.push<void>(
              GlassPageRoute<void>(builder: (_) => page(1), source: source),
            ),
          );
          await tester.settleMotion();
          await _open(tester, holder);
          await tester.settleMotion();
          final probe = GlassContinuityProbe(tester)..sample();
          await tester.tap(find.text('Rename'));
          await probe.pump(frames);
          navigator.currentState!.pop();
          // What the closing menu still shows as the page has faded out goes on
          // fading.
          double? left;
          for (var frame = 0; frame < 90; frame++) {
            await probe.pump(1);
            if (_shown(probe, 'Page 1') > 0) continue;
            final shown = _shown(probe, 'Holder');
            expect(
              shown,
              lessThanOrEqualTo(left ?? 0.1),
              reason: 'frame $frame of a page popped after $frames',
            );
            left = shown;
          }
          expect(left, 0);
          expect(probe.takeJumps(), isEmpty, reason: 'after $frames');
          await tester.settleMotion();
        }
      });

      testWidgets('a menu opens out of a faint control and closes into it: '
          '$how', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        await tester.pumpWidget(
          GlassTestApp(
            home: _traits(
              reduced: reduced,
              child: Center(
                child: Opacity(opacity: 0.4, child: _control(holder)),
              ),
            ),
          ),
        );
        final probe = GlassContinuityProbe(tester)..sample();
        await _open(tester, holder);
        await probe.pump(90);
        await tester.tap(find.text('Rename'));
        await probe.pump(90);
        expect(_shown(probe, 'Holder'), 0.4);
        expect(probe.takeJumps(), isEmpty);
      });
    }
  }
}
