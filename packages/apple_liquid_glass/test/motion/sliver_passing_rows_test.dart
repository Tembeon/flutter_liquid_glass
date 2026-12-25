import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/frames.dart';

// The rows a change takes out of view are drawn past the rows laid out until
// they are there: what they leave to the list as it scrolls, jumps or rests
// meanwhile, and what the app keeps in them.

const _spring = Spring.response(0.4);
const _view = 400.0;
const _extent = 50.0;

final _all = [for (var i = 0; i < 80; i++) i];
final _movedToEnd = [..._all.where((id) => id != 3), 3];
final _moreAbove = [
  ..._all.take(2),
  for (var i = 0; i < 30; i++) 100 + i,
  ..._all.skip(2),
];

void main() {
  late StateSetter set;
  late List<int> ids;
  late ScrollController scroll;

  Future<void> pumpList(
    WidgetTester tester, {
    Widget? Function(int id)? row,
    LayoutPlanner? planner,
  }) {
    ids = _all;
    scroll = ScrollController();
    addTearDown(scroll.dispose);
    return tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox.square(
            dimension: _view,
            child: StatefulBuilder(
              builder: (context, s) {
                set = s;
                return CustomScrollView(
                  controller: scroll,
                  slivers: [
                    SliverMotionList<int>(
                      ids: ids,
                      planner: planner,
                      itemBuilder: (_, id) =>
                          row?.call(id) ??
                          SizedBox(key: ValueKey(id), height: _extent),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  void change(List<int> to) =>
      withAnimation(_spring, () => set(() => ids = to));

  // Where the rows in the view are drawn.
  Map<int, double> tops(WidgetTester tester) => {
    for (final element
        in find
            .byWidgetPredicate(
              (widget) => widget is SizedBox && widget.key is ValueKey<int>,
              skipOffstage: false,
            )
            .evaluate())
      if (element.renderObject! case final RenderBox box)
        if (box.getTransformTo(null) case final to when !to.isZero())
          if (MatrixUtils.transformPoint(to, Offset.zero).dy case final top
              when top > -_extent && top < _view)
            (element.widget.key! as ValueKey<int>).value: top,
  };

  testWidgets('a row on its way to the end is out of the way once the list '
      'has scrolled after it', (tester) async {
    await pumpList(tester);
    change(_movedToEnd);
    await tester.pump(frame);
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -150),
      1200,
    );
    await untilRest(tester);
    expect(tops(tester), isNot(contains(3)));
  });

  testWidgets('a row is let go of as it gets out of view', (tester) async {
    await pumpList(
      tester,
      row: (id) => id == 4 ? const _Ticks() : null,
    );
    change(_moreAbove);
    await pumpFrames(tester, 3);
    expect(find.byType(_Ticks), findsOneWidget);
    await pumpFrames(tester, 240);
    expect(find.byType(_Ticks, skipOffstage: false), findsNothing);
    expect(await framesDrawn(tester), 0);
  });

  testWidgets('a row on its way out jumps along as the others do', (
    tester,
  ) async {
    var height = _extent;
    late StateSetter grow;
    await pumpList(
      tester,
      row: (id) => id == 0
          ? StatefulBuilder(
              builder: (_, s) {
                grow = s;
                return SizedBox(height: height);
              },
            )
          : null,
    );
    change(_moreAbove);
    await pumpFrames(tester, 4);
    final before = tops(tester);
    expect(before, containsPair(2, greaterThan(2 * _extent)));
    grow(() => height = _extent + 70);
    await tester.pump();
    final after = tops(tester);
    for (final MapEntry(key: id, value: top) in before.entries) {
      if (top + 70 > _view) continue;
      expect(after[id], closeTo(top + 70, 0.01), reason: 'row $id');
    }
  });

  testWidgets('rows on their way out that get higher make room for each '
      'other', (tester) async {
    var height = _extent;
    await pumpList(
      tester,
      row: (id) => SizedBox(key: ValueKey(id), height: height),
    );
    change(_moreAbove);
    await pumpFrames(tester, 4);
    set(() => height = _extent + 5);
    await tester.pump();
    final after = tops(tester);
    final going = [for (var id = 2; after.containsKey(id); id++) after[id]!];
    expect(going, hasLength(greaterThan(1)));
    for (var i = 1; i < going.length; i++) {
      expect(going[i] - going[i - 1], closeTo(_extent + 5, 0.01));
    }
  });

  testWidgets('a jump to where a row goes finds all of them in place', (
    tester,
  ) async {
    await pumpList(tester);
    change(_movedToEnd);
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => scroll.jumpTo(scroll.position.maxScrollExtent),
    );
    await pumpFrames(tester, 2);
    final jumped = tops(tester);
    expect(jumped, hasLength(_view / _extent));
    await untilRest(tester);
    expect(jumped, tops(tester));
  });

  testWidgets('a jump after a change out of view finds the rows in place', (
    tester,
  ) async {
    await pumpList(
      tester,
      planner: const LayoutPlanner.flip(animation: _spring),
    );
    set(() => ids = [..._all.take(60), 100, ..._all.skip(60)]);
    await untilRest(tester);
    scroll.jumpTo(350);
    await tester.pump(frame);
    final jumped = tops(tester);
    expect(jumped, hasLength(_view / _extent));
    await untilRest(tester);
    expect(jumped, tops(tester));
  });

  testWidgets('a jump in the frame of a change finds the rows it comes to in '
      'place', (tester) async {
    await pumpList(tester);
    scroll.jumpTo(1000);
    await tester.pump(frame);
    // Some of the rows laid out before still show, and the rest does not come
    // from the edge of the view.
    scroll.jumpTo(500);
    change([..._all]..removeRange(15, 17));
    await tester.pump(frame);
    final now = tops(tester);
    for (var id = 10; id < 15; id++) {
      expect(now[id], (id - 10) * _extent, reason: 'row $id');
    }
    expect(now[17], greaterThan(5 * _extent));
    await untilRest(tester);
    expect(tops(tester)[17], 5 * _extent);
  });

  for (final rebuilt in [false, true]) {
    testWidgets('a focused field a change put out of view is typed in, its row '
        '${rebuilt ? 'built' : 'not built'} since', (tester) async {
      final focus = FocusNode();
      final text = TextEditingController(text: 'draft');
      addTearDown(focus.dispose);
      addTearDown(text.dispose);
      var height = _extent;
      late StateSetter grow;
      await pumpList(
        tester,
        row: (id) => switch (id) {
          1 => StatefulBuilder(
            builder: (_, s) {
              grow = s;
              return SizedBox(height: height);
            },
          ),
          4 => SizedBox(
            height: _extent,
            child: EditableText(
              focusNode: focus,
              controller: text,
              style: const TextStyle(fontSize: 14),
              cursorColor: const Color(0xFF000000),
              backgroundCursorColor: const Color(0xFF000000),
            ),
          ),
          _ => null,
        },
      );
      focus.requestFocus();
      await tester.pump(frame);
      if (rebuilt) {
        set(() {});
        await tester.pump(frame);
      }
      withAnimation(_spring, () => grow(() => height = 1500));
      await pumpFrames(tester, 120);
      scroll.jumpTo(1);
      await pumpFrames(tester, 2);
      expect(focus.hasFocus, isTrue);
      expect(find.byType(EditableText), findsNothing);

      // The first letter goes by where the row is reckoned to be, and the next
      // finds it where the list has laid it out on the way.
      for (final typed in ['draft and', 'draft and more']) {
        tester.testTextInput.enterText(typed);
        await pumpFrames(tester, 40);
        expect(tester.takeException(), isNull);
        expect(text.text, typed);
      }
      expect(find.byType(EditableText), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('a row that asks on its way out to be kept is', (tester) async {
    late _KeptState kept;
    await pumpList(
      tester,
      row: (id) => id == 4 ? _Kept(onState: (state) => kept = state) : null,
    );
    change(_moreAbove);
    await pumpFrames(tester, 3);
    kept.keep();
    await untilRest(tester);
    scroll.jumpTo(1);
    await pumpFrames(tester, 2);
    expect(kept.mounted, isTrue);
  });

  testWidgets('an item that throws shows it in its row, which goes as others '
      'do', (tester) async {
    await pumpList(
      tester,
      row: (id) => id == 2 ? throw StateError('no item') : null,
    );
    expect(tester.takeException(), isStateError);
    final broken = find.byType(ErrorWidget, skipOffstage: false);
    expect(broken, findsOneWidget);
    change([..._all]..remove(2));
    await untilRest(tester);
    expect(tester.takeException(), isNull);
    expect(broken, findsNothing);
    expect(tops(tester)[3], 2 * _extent);
  });
}

// A row that asks for every frame while it is there.
class const _Ticks() extends StatefulWidget {
  @override
  State<_Ticks> createState() => _TicksState();
}

class _TicksState() extends State<_Ticks> with SingleTickerProviderStateMixin {
  late final _ticker = createTicker((_) {});

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox(height: _extent);
}

class const _Kept({required final ValueSetter<_KeptState> onState})
    extends StatefulWidget {
  @override
  State<_Kept> createState() => _KeptState();
}

class _KeptState() extends State<_Kept> with AutomaticKeepAliveClientMixin {
  @override
  bool wantKeepAlive = false;

  void keep() {
    wantKeepAlive = true;
    updateKeepAlive();
  }

  @override
  void initState() {
    super.initState();
    widget.onState(this);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return const SizedBox(height: _extent);
  }
}
