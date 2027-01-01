import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/walk_from.dart';

/// A list whose rows, settings and gestures change at random, from a seed.
/// Its section knows the rows by their place where they are not [identified],
/// and keeps those that ask for it alive out of view.
class const _Host({required final bool identified, super.key})
    extends StatefulWidget {
  @override
  State<_Host> createState() => _HostState();
}

class _HostState() extends State<_Host> {
  final scroll = ScrollController();
  List<int> ids = [for (var i = 0; i < 14; i++) i];
  bool editing = false;
  bool reorders = true;
  bool details = false;
  TextDirection direction = TextDirection.ltr;
  double scale = 1;
  GlassListLayout layout = GlassListLayout.insetGrouped;

  void change(VoidCallback change, {required bool animated}) => animated
      ? withSpring(Spring.smooth, () => setState(change))
      : setState(change);

  void _reorder(int from, int to) {
    RangeError.checkValidIndex(from, ids);
    RangeError.checkValidIndex(to, ids);
    setState(() {
      ids = [...ids]
        ..removeAt(from)
        ..insert(to, ids[from]);
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(scale)),
    child: Directionality(
      textDirection: direction,
      child: GlassListEditing(
        editing: editing,
        child: _Ids(
          ids: ids,
          child: CustomScrollView(
            controller: scroll,
            slivers: [
              GlassSliverListSection(
                ids: widget.identified ? ids : null,
                itemCount: ids.length,
                layout: layout,
                onReorderItem: widget.identified && reorders ? _reorder : null,
                itemBuilder: _row,
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 900)),
            ],
          ),
        ),
      ),
    ),
  );

  // The row knows its item only from the context, as the rows of an app that
  // keeps its state above them do.
  Widget _row(BuildContext context, int i) {
    final id = _Ids.of(context)[i];
    final title = Text('Row $id');
    return GlassListRow(
      key: ValueKey(id),
      title: id % 4 == 0 ? _Kept(child: title) : title,
      detail: details ? Text('detail of $id') : null,
      accessories: [
        GlassListAccessory.delete(onPressed: () {}),
        if (id % 3 == 0)
          const GlassListAccessory.custom(
            SizedBox(width: 30),
            displayed: GlassListAccessoryDisplay.always,
          ),
        if (id.isEven) const GlassListAccessory.disclosureIndicator(),
        const GlassListAccessory.reorder(),
      ],
    );
  }
}

class const _Ids({required final List<int> ids, required super.child})
    extends InheritedWidget {
  static List<int> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Ids>()!.ids;

  @override
  bool updateShouldNotify(_Ids oldWidget) => ids != oldWidget.ids;
}

/// Keeps the row it is in alive out of view, as a focused text field does.
class const _Kept({required final Widget child}) extends StatefulWidget {
  @override
  State<_Kept> createState() => _KeptState();
}

class _KeptState() extends State<_Kept> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

int _pointer = 100;

/// A [_Host] under test and the fingers on its grips.
class _Run(
  final WidgetTester tester,
  final math.Random random, {
  required final bool identified,
}) {
  final GlobalKey<_HostState> _key = GlobalKey();
  final List<TestGesture> fingers = [];

  _HostState get list => _key.currentState!;

  Future<void> start() async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => GlassTestScope(
          child: _Host(identified: identified, key: _key),
        ),
      ),
    );
  }

  void delete(int at, {required bool animated}) {
    final ids = list.ids;
    list.change(() => list.ids = [...ids]..removeAt(at), animated: animated);
  }

  Future<void> grab() async {
    final grips = [
      for (final grip in find.byType(RawGlassReorderHandle).evaluate())
        (grip.renderObject! as RenderBox).localToGlobal(
          grip.size!.center(Offset.zero),
        ),
    ].where((at) => at.dy > 0 && at.dy < 800).toList();
    if (grips.isEmpty) return;
    fingers.add(
      await tester.startGesture(
        grips[random.nextInt(grips.length)],
        pointer: _pointer++,
      ),
    );
  }

  Future<void> move(Offset by) async {
    for (final finger in fingers) {
      await finger.moveBy(by);
    }
  }

  Future<void> lift() async {
    for (final finger in fingers) {
      await finger.up();
    }
    fingers.clear();
  }

  double? _readAt(int id) {
    final nodes = find.semantics
        .byPredicate((node) => node.label.startsWith('Row $id'))
        .evaluate();
    for (final read in nodes) {
      if (!RegExp('^Row $id(\\D|\$)').hasMatch(read.label)) continue;
      var rect = read.rect;
      for (SemanticsNode? at = read; at != null; at = at.parent) {
        if (at.transform case final transform?) {
          rect = MatrixUtils.transformRect(transform, rect);
        }
      }
      return rect.top / tester.view.devicePixelRatio;
    }
    return null;
  }

  /// Lifts the fingers and waits for rest, then expects the app's rows in
  /// their order, each once, read where they are drawn.
  Future<void> expectRest() async {
    await lift();
    await tester.settleMotion();
    // Rows that changed out of view hold the ones in view where they are, as
    // in every sliver list: a jump can end short of the top, and several where
    // the text has grown.
    for (var i = 0; i < 12 && (i == 0 || list.scroll.offset > 0); i++) {
      list.scroll.jumpTo(0);
      await tester.settleMotion();
    }
    expect(list.scroll.offset, 0);
    expect(tester.binding.hasScheduledFrame, isFalse);
    // A row kept alive out of view is found by where it last was.
    bool drawn(Element row) {
      final box = row.renderObject! as RenderBox;
      return box.hasSize && !box.localToGlobal(Offset.zero).dx.isNaN;
    }

    final shown = [
      for (final element in find.byType(GlassListRow).evaluate())
        if (drawn(element)) (element.widget.key! as ValueKey<int>).value,
    ];
    expect(shown, list.ids.take(shown.length));
    double? bottom;
    for (final id in shown) {
      final rect = tester.getRect(find.byKey(ValueKey(id)));
      if (bottom != null) expect(rect.top, moreOrLessEquals(bottom));
      bottom = rect.bottom;
      if (rect.top > 0 && rect.bottom < 800) {
        expect(_readAt(id), moreOrLessEquals(rect.top, epsilon: 0.5));
      }
      final text = tester.getRect(find.text('Row $id'));
      final ltr = list.direction == TextDirection.ltr;
      final start = switch (list.layout) {
        _ when list.editing => 60.0,
        GlassListLayout.insetGrouped => 20.0,
        _ => 16.0,
      };
      expect(
        ltr ? text.left - rect.left : rect.right - text.right,
        moreOrLessEquals(start, epsilon: 0.5),
      );
    }
    if (shown.length < list.ids.length) {
      expect(bottom, greaterThan(800), reason: 'a row is missing');
    }
  }
}

const _seeds = int.fromEnvironment('SEEDS', defaultValue: 24);

void main() {
  for (var seed = walkFrom; seed < walkFrom + _seeds; seed++) {
    testWidgets('a list at rest shows its rows in order, each once, and a '
        'screen reader reads them there, whatever changed on the way '
        '($seed)', (tester) async {
      final semantics = tester.ensureSemantics();
      final random = math.Random(seed);
      final run = _Run(tester, random, identified: seed % 4 != 0);
      await run.start();
      final list = run.list;
      final fingers = run.fingers;
      var next = list.ids.length;
      for (var step = 0; step < 40; step++) {
        final animated = random.nextInt(5) > 0;
        final ids = list.ids;
        switch (random.nextInt(18)) {
          case 0 || 1:
            final at = random.nextInt(ids.length + 1);
            list.change(
              () => list.ids = [...ids]..insert(at, next++),
              animated: animated,
            );
          case 2 || 3 when ids.isNotEmpty:
            run.delete(random.nextInt(ids.length), animated: animated);
          case 4:
            list.change(
              () => list.ids = [...ids]..shuffle(random),
              animated: animated,
            );
          case 5 || 6:
            list.change(
              () => list.editing = !list.editing,
              animated: animated,
            );
          case 7:
            list.change(
              () => list.reorders = !list.reorders,
              animated: animated,
            );
          case 8:
            list.change(() {
              list
                ..details = random.nextBool()
                ..scale = const [1.0, 2.0, 3.1][random.nextInt(3)]
                ..direction = TextDirection.values[random.nextInt(2)]
                ..layout = GlassListLayout
                    .values[random.nextInt(GlassListLayout.values.length)];
            }, animated: animated);
          case 9:
            list.scroll.jumpTo(random.nextDouble() * 700);
          case 10 || 11 || 12 when fingers.length < 3:
            await run.grab();
          case 13 || 14 || 15 when fingers.isNotEmpty:
            await fingers[random.nextInt(fingers.length)].moveBy(
              Offset(0, random.nextDouble() * 240 - 120),
            );
          case 16 when fingers.isNotEmpty:
            final finger = fingers.removeAt(random.nextInt(fingers.length));
            await (random.nextBool() ? finger.up() : finger.cancel());
          case 17:
            await run.expectRest();
        }
        for (var i = random.nextInt(4); i > 0; i--) {
          await tester.pump(
            Duration(
              milliseconds: const [0, 1, 8, 16, 33, 120][random.nextInt(6)],
            ),
          );
        }
      }
      await run.expectRest();
      semantics.dispose();
    });
  }

  final phases = <String, Future<void> Function(_Run)>{
    'as the list goes into editing': (run) async =>
        run.list.change(() => run.list.editing = true, animated: true),
    'as the list comes out of editing': (run) async {
      run.list.change(() => run.list.editing = true, animated: false);
      await run.tester.settleMotion();
      run.list.change(() => run.list.editing = false, animated: true);
    },
    'while another row leaves': (run) async => run.delete(2, animated: true),
    'while another row arrives': (run) async => run.list.change(
      () => run.list.ids = [...run.list.ids]..insert(1, 90),
      animated: true,
    ),
    'while a row is dragged': (run) async {
      run.list.change(() => run.list.editing = true, animated: false);
      await run.tester.settleMotion();
      await run.grab();
      await run.move(const Offset(0, 70));
    },
    'while a dropped row settles': (run) async {
      run.list.change(() => run.list.editing = true, animated: false);
      await run.tester.settleMotion();
      await run.grab();
      await run.move(const Offset(0, 70));
      await run.tester.pumpMotionFrames(4);
      await run.lift();
    },
    'while the list goes into editing with the row out of view': (run) async {
      run.list.scroll.jumpTo(700);
      await run.tester.pump();
      run.list.change(() => run.list.editing = true, animated: true);
    },
  };
  for (final MapEntry(key: phase, value: begin) in phases.entries) {
    testWidgets('rows deleted $phase leave the others as the app has them', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      for (final identified in [true, false]) {
        await tester.pumpWidget(const SizedBox());
        final run = _Run(tester, math.Random(1), identified: identified);
        await run.start();
        await begin(run);
        // The first row, one kept alive; one in the middle, one at the end.
        for (final at in [0, 3, run.list.ids.length - 3]) {
          await tester.pumpMotionFrames(2);
          run.delete(at, animated: true);
        }
        await tester.pumpMotionFrames(2);
        run.list.change(() => run.list.scale = 2, animated: false);
        await tester.pumpMotionFrames(2);
        await run.expectRest();
      }
      semantics.dispose();
    });
  }
}
