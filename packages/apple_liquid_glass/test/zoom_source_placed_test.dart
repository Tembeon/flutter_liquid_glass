import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A page or a sheet on its way back into a source that moves meanwhile: it goes
// along with that, whatever moves it, and lands in it.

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

typedef _Rows = ({List<int> ids, double drop});

// A list the third row of which opens what it holds.
class _List(final WidgetTester _tester, {required final bool _glass}) {
  final app = GlobalKey<NavigatorState>();
  final source = MotionSource();
  final scroll = ScrollController(initialScrollOffset: 100);
  final rows = ValueNotifier<_Rows>((
    ids: [for (var i = 0; i < 30; i++) i],
    drop: 0,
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
                AnimatedPadding(
                  key: ValueKey(id),
                  duration: const Duration(milliseconds: 250),
                  padding: EdgeInsets.fromLTRB(
                    8,
                    id == 4 ? 8 + rows.drop : 8,
                    8,
                    8,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: id == 5 ? _source() : _row(id),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(int id) => SizedBox(height: 60, child: Text('row $id'));

  Widget _source() => GlassZoomSource(
    source: source,
    child: _glass
        ? GlassButton(
            onPressed: () {},
            child: const SizedBox(
              height: 40,
              child: Center(widthFactor: 1, child: Text('source')),
            ),
          )
        : const SizedBox(
            width: 180,
            height: 60,
            child: ColoredBox(
              color: Color(0xFF305070),
              child: Text('source'),
            ),
          ),
  );

  void place(int at) => rows.value = (
    ids: [...rows.value.ids]
      ..remove(5)
      ..insert(at, 5),
    drop: rows.value.drop,
  );

  void push() => rows.value = (ids: rows.value.ids, drop: 120);

  Offset get at => source.geometry!.rect.center;
}

// What a presentation draws that flies: every other row jumps where it goes.
Iterable<GlassJump> _flying(GlassContinuityProbe probe) =>
    probe.takeJumps().where((jump) => !'$jump'.contains('"row '));

// Where what was opened is from its source, frame by frame of its way back,
// with [change] after [frames] of it.
Future<List<Rect>> _wayBack(
  WidgetTester tester, {
  required TextDirection direction,
  required bool glass,
  required Route<void> Function(BuildContext, MotionSource) open,
  required int frames,
  void Function(_List)? change,
}) async {
  await tester.pumpWidget(const SizedBox());
  final list = _List(tester, glass: glass);
  await list.pump(direction);
  final navigator = list.app.currentState!;
  unawaited(navigator.push(open(navigator.context, list.source)));
  await tester.settleMotion();
  navigator.pop();
  final way = <Rect>[];
  for (var i = 0; i < 40; i++) {
    if (i == frames) change?.call(list);
    await tester.pump(glassPumpStep);
    if (find.text('opened').evaluate().isEmpty) break;
    way.add(tester.getRect(find.text('opened')).shift(-list.at));
  }
  await tester.settleMotion();
  expect(find.text('opened'), findsNothing);
  return way;
}

void main() {
  for (final direction in TextDirection.values) {
    for (final (what, glass, open) in _presentations) {
      for (final (how, change) in <(String, void Function(_List))>[
        ('is placed further down', (list) => list.place(9)),
        ('is placed further up', (list) => list.place(3)),
        ('is scrolled', (list) => list.scroll.jumpTo(40)),
        ('an animation carries down', (list) => list.push()),
      ]) {
        testWidgets('$what goes along with a source that $how, '
            '${direction.name}', (tester) async {
          Future<List<Rect>> way(int frames, [void Function(_List)? change]) =>
              _wayBack(
                tester,
                direction: direction,
                glass: glass,
                open: open,
                frames: frames,
                change: change,
              );
          final still = await way(0);
          for (final frames in [1, 5, 12]) {
            final moved = await way(frames, change);
            for (final (i, at) in moved.indexed) {
              final along = i < still.length ? still[i] : still.last;
              expect(
                at,
                rectMoreOrLessEquals(along, epsilon: 0.05),
                reason: 'frame $i of a change after $frames',
              );
            }
          }
        });
      }

      testWidgets('$what flies to a source that is placed further down as it '
          'sets off, ${direction.name}', (tester) async {
        final list = _List(tester, glass: glass);
        await list.pump(direction);
        final navigator = list.app.currentState!;
        unawaited(navigator.push(open(navigator.context, list.source)));
        await tester.settleMotion();
        final probe = GlassContinuityProbe(tester);
        navigator.pop();
        list.place(9);
        await probe.pump(120);
        expect(_flying(probe), isEmpty);
        expect(find.text('opened'), findsNothing);
      });
    }
  }
}
