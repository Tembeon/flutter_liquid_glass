import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device_time.dart';
import 'support/walk_from.dart';

/// Two sections in one scroll view: notes that swipe, reorder and select, and
/// an outline of folders that open and close.
class const _Lists({super.key}) extends StatefulWidget {
  @override
  State<_Lists> createState() => _ListsState();
}

class _ListsState() extends State<_Lists> {
  final scroll = ScrollController();
  final selection = GlassListSelectionController<int>();
  final Map<int, GlassSwipeActionsController> controllers = {};
  List<int> notes = [for (var i = 0; i < 9; i++) i];
  final Set<int> open = {100};
  bool editing = false;
  bool selects = false;
  bool reduced = false;
  bool footers = true;
  TextDirection direction = TextDirection.ltr;
  double scale = 1;

  /// How far a row may still go for what changed, by when it did.
  final List<(double, double)> going = [];
  double time = 0;

  /// When rows last arrived, changed their height or were dragged.
  double mixed = 0;

  /// Whether a finger is down.
  bool dragged = false;
  bool jumped = false;

  /// Whether the app has scrolled at once.
  bool leapt = false;

  static const folders = [100, 110, 120];

  List<int> get outline => [
    for (final folder in folders) ...[
      folder,
      if (open.contains(folder))
        for (var i = 1; i < 4; i++) folder + i,
    ],
  ];

  GlassSwipeActionsController controllerOf(int id) =>
      controllers.putIfAbsent(id, GlassSwipeActionsController.new);

  /// Changes the lists, whose rows then have up to [way] points to go.
  void change(
    VoidCallback change, {
    required bool animated,
    double way = 0,
    bool mixes = true,
  }) {
    if (mixes) mixed = time;
    if (animated) {
      // The change ends a drag, whose row goes back to its place.
      going.add((time, dragged ? way + 400 * scale : way));
      withSpring(Spring.smooth, () => setState(change));
    } else {
      jumped = true;
      // Rows go into editing on their own spring whatever the change.
      if (way > 0) going.add((time, way));
      setState(change);
    }
  }

  void delete(int id) => change(
    () => notes = [
      for (final note in notes)
        if (note != id) note,
    ],
    animated: true,
    mixes: false,
    way: 60 * scale + 40,
  );

  @override
  void dispose() {
    scroll.dispose();
    selection.dispose();
    for (final controller in controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Widget _note(BuildContext context, int i) {
    final id = notes[i];
    final row = GlassListRow(
      title: Text('Note $id'),
      subtitle: id % 4 == 1 ? Text('about $id') : null,
      detail: id % 3 == 0 ? Text('$id') : null,
      onPressed: id.isEven ? () {} : null,
      accessories: [
        if (id % 5 == 2) GlassListAccessory.delete(onPressed: () => delete(id)),
        const GlassListAccessory.reorder(),
      ],
    );
    return KeyedSubtree(
      key: ValueKey(id),
      child: id % 5 == 2
          ? row
          : GlassSwipeActions(
              controller: controllerOf(id),
              trailing: editing
                  ? const []
                  : [
                      GlassSwipeAction(
                        title: 'Delete',
                        destructive: true,
                        onPressed: () => delete(id),
                      ),
                      GlassSwipeAction(title: 'Flag', onPressed: () {}),
                    ],
              leading: editing || id % 3 == 0
                  ? const []
                  : [GlassSwipeAction(title: 'Read', onPressed: () {})],
              child: row,
            ),
    );
  }

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(scale),
      disableAnimations: reduced,
    ),
    child: Directionality(
      textDirection: direction,
      child: GlassListEditing<int>(
        editing: editing,
        selection: selects ? selection : null,
        child: CustomScrollView(
          controller: scroll,
          slivers: [
            GlassSliverListSection(
              header: const Text('Notes'),
              footer: footers ? const Text('All of them') : null,
              ids: notes,
              itemCount: notes.length,
              itemBuilder: _note,
              onReorderItem: (from, to) => change(
                () => notes = [...notes]
                  ..removeAt(from)
                  ..insert(to, notes[from]),
                animated: true,
                way: 200 * scale,
              ),
            ),
            GlassSliverListSection(
              ids: outline,
              itemCount: outline.length,
              outlineLevelOf: (id) => folders.contains(id) ? 0 : 1,
              itemBuilder: (context, i) => GlassListRow(
                key: ValueKey(outline[i]),
                title: Text('File ${outline[i]}'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

int _pointer = 5000;

class _Walk(final WidgetTester tester, final math.Random random) {
  final _key = GlobalKey<_ListsState>();
  final Map<TestGesture, bool> fingers = {};
  final Map<TestGesture, int> _rowUnder = {};
  final List<String> log = [];
  late final Duration Function() now = pinDeviceTime(tester);
  final Map<int, double> tops = {};
  double pulled = 0;
  double offset = 0;

  _ListsState get list => _key.currentState!;

  Future<void> start() async {
    now();
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => GlassTestScope(child: _Lists(key: _key)),
      ),
    );
    tops.addAll(_tops());
  }

  Map<int, Rect> _rects() {
    final rects = <int, Rect>{};
    void visit(Element element) {
      if (element.widget.key case ValueKey<int>(value: final id)) {
        final box = element.renderObject! as RenderBox;
        rects[id] = MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        );
        return;
      }
      element.debugVisitOnstageChildren(visit);
    }

    visit(tester.element(find.byType(CustomScrollView)));
    // Without the rows on their way out.
    final there = {...list.notes, ...list.outline};
    return rects..removeWhere((id, _) => !there.contains(id));
  }

  Map<int, double> _tops() => {
    for (final MapEntry(key: id, value: rect) in _rects().entries) id: rect.top,
  };

  Rect rectOf(int id) => _rects()[id]!;

  /// How far the rows no finger holds are drawn from where their lists have
  /// them.
  double _offPlace() {
    final held = {for (final finger in fingers.keys) _rowUnder[finger]};
    var most = 0.0;
    for (final MapEntry(key: id, value: rect) in _rects().entries) {
      var row = tester.renderObject(find.byKey(ValueKey(id)));
      while (row.parent is! RenderSliverMultiBoxAdaptor) {
        row = row.parent!;
      }
      final sliver = row.parent! as RenderSliverMultiBoxAdaptor;
      final at = sliver.childScrollOffset(row);
      if (at == null || held.contains(id)) continue;
      final top = MatrixUtils.transformPoint(
        sliver.getTransformTo(null),
        Offset(0, at - sliver.constraints.scrollOffset),
      ).dy;
      most = math.max(most, (rect.top - top).abs());
    }
    return most;
  }

  /// How far down a screen reader reads row [id], or infinity.
  double _readAt(int id) {
    final label = RegExp('^(Note|File) $id(\\D|\$)');
    final read = find.semantics
        .byPredicate((node) => label.hasMatch(node.label))
        .evaluate();
    if (read.isEmpty) return double.infinity;
    var rect = read.first.rect;
    for (SemanticsNode? at = read.first; at != null; at = at.parent) {
      if (at.transform case final transform?) {
        rect = MatrixUtils.transformRect(transform, rect);
      }
    }
    return rect.top / tester.view.devicePixelRatio;
  }

  /// Pumps a frame and holds what every frame owes.
  Future<void> frame() async {
    list.dragged = fingers.isNotEmpty;
    const step = glassPumpStep;
    list.time += step.inMicroseconds / 1e6;
    await tester.pump(step);
    String why(String what) =>
        '$what\n${log.reversed.take(12).toList().reversed.join('\n')}';
    final error = tester.takeException();
    if (error != null) fail(why('$error'));

    final laid = _tops();
    // Rows above that turn out taller than was thought move the offset and
    // leave the page to go on at its speed.
    // ignore: invalid_use_of_protected_member, only the activity knows it
    final speed = list.scroll.position.activity!.velocity;
    final scrolled = math.max(
      (list.scroll.offset - offset).abs(),
      speed.abs() * step.inMicroseconds / 1e6,
    );
    offset = list.scroll.offset;
    // A row held on a scroll passes others, which give way.
    if (list.dragged && scrolled > 0) {
      list.going.add((list.time, 80 * list.scale));
    }
    list.going.removeWhere((change) => list.time - change.$1 > 0.8);
    final way = list.going.fold<double>(0, (sum, change) => sum + change.$2);
    if (!list.jumped) {
      for (final MapEntry(key: id, value: top) in laid.entries) {
        final was = tops[id];
        if (was == null) continue;
        expect(
          (top - was).abs(),
          lessThanOrEqualTo(0.14 * way + pulled + scrolled + 1),
          reason: why('row $id jumped from $was to $top'),
        );
      }
    }
    // Rows that make room for a new or a dragged one may pass one another;
    // no others do.
    if (list.time - list.mixed > 0.8 && fingers.isEmpty) {
      final rects = _rects();
      for (final ids in [list.notes, list.outline]) {
        for (var i = 1; i < ids.length; i++) {
          final (above, row) = (rects[ids[i - 1]], rects[ids[i]]);
          if (above == null || row == null) continue;
          expect(
            row.top,
            greaterThanOrEqualTo(above.bottom - 1),
            reason: why('row ${ids[i]} is over the row above it'),
          );
        }
      }
    }
    // A list that turns out shorter than was thought has its rows further on
    // than the scroll can go back: where a finger holds one that stays in view
    // they go the rest of the way.
    if (list.leapt) list.going.add((list.time, _offPlace()));
    list
      ..jumped = false
      ..leapt = false;
    pulled = 0;
    tops
      ..clear()
      ..addAll(laid);

    final opened = [
      for (final MapEntry(key: id, value: controller)
          in list.controllers.entries)
        if (controller.openSide != null) id,
    ];
    expect(opened.length, lessThan(2), reason: why('rows $opened are open'));
  }

  Future<void> rest() async {
    for (final finger in fingers.keys) {
      await finger.up(timeStamp: now());
    }
    fingers.clear();
    list.going.add((list.time, 400 * list.scale));
    for (var i = 0; i < 70; i++) {
      await frame();
    }
    await tester.settleMotion();
    String why(String what) =>
        '$what\n${log.reversed.take(12).toList().reversed.join('\n')}';
    expect(tester.binding.hasScheduledFrame, isFalse, reason: why('no rest'));
    final rects = _rects();
    for (final ids in [list.notes, list.outline]) {
      double? bottom;
      for (final id in ids) {
        final rect = rects[id];
        if (rect == null) {
          bottom = null;
          continue;
        }
        if (bottom != null) {
          expect(
            rect.top,
            moreOrLessEquals(bottom, epsilon: 0.01),
            reason: why('row $id is not under the row above it'),
          );
        }
        bottom = rect.bottom;
        final read = _readAt(id);
        if (rect.top > 0 && rect.bottom < 800) {
          expect(
            read,
            moreOrLessEquals(rect.top, epsilon: 0.5),
            reason: why('row $id is not read where it stands'),
          );
        }
      }
    }
    offset = list.scroll.offset;
    tops
      ..clear()
      ..addAll(_tops());
  }

  Future<void> down() async {
    final rows = [
      for (final MapEntry(key: id, value: top) in tops.entries)
        if (top > 0 && top < 780) id,
    ];
    if (rows.isEmpty) return;
    final id = rows[random.nextInt(rows.length)];
    final rect = rectOf(id);
    final grip = random.nextBool() && list.editing;
    final x = grip
        ? (list.direction == TextDirection.ltr ? 353.0 : 49.0)
        : 40.0 + random.nextInt(320);
    final finger = await tester.createGesture(pointer: _pointer++);
    await finger.down(Offset(x, rect.center.dy), timeStamp: now());
    fingers[finger] = random.nextBool();
    _rowUnder[finger] = id;
    list.dragged = true;
    list.mixed = list.time;
    log.add('finger on $id at $x');
  }

  Future<void> move() async {
    final MapEntry(key: finger, value: sideways) = fingers.entries.elementAt(
      random.nextInt(fingers.length),
    );
    final far = random.nextDouble() * 160 - 80;
    log.add('a finger moves $far ${sideways ? 'sideways' : 'along'}');
    final by = sideways ? Offset(far * 2, 0) : Offset(0, far);
    for (var i = 0; i < 4; i++) {
      await finger.moveBy(by / 4, timeStamp: now());
      pulled += by.dy.abs() / 4 + 20;
      list.going.add((list.time, 80 * list.scale));
      await frame();
    }
  }

  Future<void> act() async {
    final animated = random.nextInt(4) > 0;
    // The largest text wraps to a third line.
    final row = (list.scale > 3 ? 84 : 60) * list.scale + 40;
    switch (random.nextInt(20)) {
      case 0 || 1:
        final first = 20 + random.nextInt(60);
        final end = first + 1 + random.nextInt(4);
        final ids = [
          for (var id = first; id < end; id++)
            if (!list.notes.contains(id)) id,
        ];
        final at = random.nextInt(list.notes.length + 1);
        log.add('$ids arrive at $at${animated ? '' : ', at once'}');
        list.change(
          () => list.notes = [...list.notes]..insertAll(at, ids),
          animated: animated,
          way: row * ids.length,
        );
      case 2 || 3 when list.notes.isNotEmpty:
        final id = list.notes[random.nextInt(list.notes.length)];
        log.add('$id leaves${animated ? '' : ', at once'}');
        list.change(
          () => list.notes = [...list.notes]..remove(id),
          animated: animated,
          mixes: false,
          way: row,
        );
      case 4:
        log.add('editing ${!list.editing}${animated ? '' : ', at once'}');
        list.change(
          () => list.editing = !list.editing,
          animated: animated,
          way: 900 * list.scale,
        );
      case 5:
        log.add('selects ${!list.selects}');
        list.change(
          () => list.selects = !list.selects,
          animated: animated,
          way: 900 * list.scale,
        );
      case 6 || 7:
        final folder = _ListsState.folders[random.nextInt(3)];
        log.add('folder $folder${animated ? '' : ', at once'}');
        list.change(
          () => list.open.contains(folder)
              ? list.open.remove(folder)
              : list.open.add(folder),
          animated: animated,
          way: 3 * row * 1.2,
        );
      case 8 when random.nextInt(3) == 0:
        log.add('settings');
        list.change(() {
          list
            ..scale = const [1.0, 2.0, 3.1][random.nextInt(3)]
            ..direction = TextDirection.values[random.nextInt(2)]
            ..reduced = random.nextInt(4) == 0
            ..footers = random.nextBool();
        }, animated: false);
      case 9:
        final to = random.nextDouble() * list.scroll.position.maxScrollExtent;
        log.add('jumps to $to');
        list
          ..jumped = true
          ..leapt = true
          ..scroll.jumpTo(to);
      case 10:
        log.add('jumps to the end');
        list
          ..jumped = true
          ..leapt = true
          ..scroll.jumpTo(list.scroll.position.maxScrollExtent);
      case 11:
        final speed = random.nextDouble() * 4000 - 2000;
        log.add('flung at $speed');
        (list.scroll.position as ScrollPositionWithSingleContext).goBallistic(
          speed,
        );
      case 12 when !list.editing && list.notes.isNotEmpty:
        final id = list.notes[random.nextInt(list.notes.length)];
        if (list.controllerOf(id) case final controller
            when id % 5 != 2 && tops.containsKey(id)) {
          log.add('$id opens');
          controller.open(GlassSwipeSide.values[random.nextInt(2)]);
        }
      case 13:
        final action = find.text(const ['Delete', 'Flag'][random.nextInt(2)]);
        if (action.hitTestable().evaluate().isEmpty) return;
        log.add('taps an action');
        final finger = await tester.createGesture(pointer: _pointer++);
        final at = tester.getCenter(action.hitTestable().first);
        await finger.down(at, timeStamp: now());
        await finger.up(timeStamp: now());
      case > 13 && < 17 when fingers.length < 2:
        await down();
      case > 13 when fingers.isNotEmpty:
        if (random.nextInt(3) > 0) return move();
        final finger = fingers.keys.elementAt(random.nextInt(fingers.length));
        fingers.remove(finger);
        final cancels = random.nextInt(4) == 0;
        log.add(cancels ? 'a finger is cancelled' : 'a finger lifts');
        list
          ..mixed = list.time
          ..going.add((list.time, 400 * list.scale));
        await (cancels
            ? finger.cancel(timeStamp: now())
            : finger.up(timeStamp: now()));
    }
  }
}

const _seeds = int.fromEnvironment('SEEDS', defaultValue: 8);

void main() {
  for (var seed = walkFrom; seed < walkFrom + _seeds; seed++) {
    testWidgets('no frame of a list jumps, throws or opens two rows, whatever '
        'happens to it ($seed)', (tester) async {
      final semantics = tester.ensureSemantics();
      final random = math.Random(seed);
      final walk = _Walk(tester, random);
      await walk.start();
      for (var step = 0; step < 60; step++) {
        await walk.act();
        for (var i = 1 + random.nextInt(6); i > 0; i--) {
          await walk.frame();
        }
        if (random.nextInt(20) == 0) await walk.rest();
      }
      await walk.rest();
      semantics.dispose();
    });
  }
}
