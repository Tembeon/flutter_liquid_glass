import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A page or a sheet on its way back into a source that layout places elsewhere
// meanwhile, or makes larger: it flies there, and lands in it.

Widget _opened(BuildContext _) => const ColoredBox(
  color: Color(0xFFF0E0D0),
  child: Center(child: Text('opened')),
);

final _presentations =
    <(String, bool, Route<void> Function(BuildContext, MotionSource))>[
      (
        'a page',
        false,
        (_, source) => GlassPageRoute<void>(source: source, builder: _opened),
      ),
      (
        'a full screen page',
        false,
        (_, source) =>
            glassFullScreenRoute<void>(source: source, builder: _opened),
      ),
      for (final (what, glass) in [('', false), (' out of glass', true)])
        for (final detent in [GlassSheetDetent.large, GlassSheetDetent.medium])
          (
            'a ${detent.isLarge ? 'large' : 'medium'} sheet$what',
            glass,
            (context, source) => glassSheetRoute<void>(
              context: context,
              source: source,
              detents: [detent],
              builder: _opened,
            ),
          ),
    ];

typedef _Rows = ({List<int> ids, double height});

// A list the third row of which opens what it holds.
class _List(final WidgetTester _tester, {required final bool _glass}) {
  final app = GlobalKey<NavigatorState>();
  final source = MotionSource();
  final scroll = ScrollController(initialScrollOffset: 100);
  final rows = ValueNotifier<_Rows>((
    ids: [for (var i = 0; i < 30; i++) i],
    height: 60,
  ));

  Future<void> pump(TextDirection direction) async {
    GlassTestWindows.iPhone.apply(_tester);
    addTearDown(scroll.dispose);
    addTearDown(rows.dispose);
    await _tester.pumpWidget(
      GlassTestApp(
        navigatorKey: app,
        textDirection: direction,
        home: ValueListenableBuilder(
          valueListenable: rows,
          builder: (_, rows, _) => ListView(
            controller: scroll,
            children: [
              for (final id in rows.ids)
                Padding(
                  key: ValueKey(id),
                  padding: const EdgeInsets.all(8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: id == 5 ? _source(rows.height) : _row(id),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(int id) => SizedBox(height: 60, child: Text('row $id'));

  Widget _source(double height) => GlassZoomSource(
    source: source,
    child: _glass
        ? GlassButton(
            onPressed: () {},
            child: SizedBox(
              height: height - 20,
              child: const Center(widthFactor: 1, child: Text('source')),
            ),
          )
        : SizedBox(
            width: 180,
            height: height,
            child: const ColoredBox(
              color: Color(0xFF305070),
              child: Text('source'),
            ),
          ),
  );

  void place(int at) => rows.value = (
    ids: [...rows.value.ids]
      ..remove(5)
      ..insert(at, 5),
    height: rows.value.height,
  );

  void grow() => rows.value = (ids: rows.value.ids, height: 160);
}

// What a presentation draws that flies: every other row jumps where it goes.
Iterable<GlassJump> _flying(GlassContinuityProbe probe) =>
    probe.takeJumps().where((jump) => !'$jump'.contains('"row '));

void main() {
  for (final direction in TextDirection.values) {
    for (final (what, glass, open) in _presentations) {
      for (final frames in [1, 5, 12]) {
        for (final (how, change) in <(String, void Function(_List))>[
          ('placed further down', (list) => list.place(9)),
          ('placed further up', (list) => list.place(3)),
          ('made larger', (list) => list.grow()),
        ]) {
          testWidgets('$what flies to a source that is $how $frames frames '
              'into its way back, ${direction.name}', (tester) async {
            final list = _List(tester, glass: glass);
            await list.pump(direction);
            final navigator = list.app.currentState!;
            unawaited(navigator.push(open(navigator.context, list.source)));
            await tester.settleMotion();
            final probe = GlassContinuityProbe(tester);
            navigator.pop();
            await probe.pump(frames);
            change(list);
            await probe.pump(120);
            expect(_flying(probe), isEmpty);
            expect(find.text('opened'), findsNothing);
          });
        }
      }
    }
  }
}
