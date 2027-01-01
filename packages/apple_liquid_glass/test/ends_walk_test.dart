import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device_time.dart';
import 'support/walk_from.dart';

/// What an app throws on purpose.
class const _Mischief(final int number) implements Exception {
  @override
  String toString() => 'mischief $number';
}

const _acts = [
  'sets',
  'removes',
  'rekeys',
  'pushes',
  'pops',
  'disposes',
  'throws',
  'touches',
];

/// An app that answers what it hears with whatever an app may do at the worst
/// time, and keeps count of what began and what ended.
class _App(final WidgetTester tester, final math.Random random) {
  final navigator = GlobalKey<NavigatorState>();
  final page = GlobalKey<_PageState>();

  /// What went wrong, the first of which ends the walk.
  final List<String> faults = [];

  /// What the app heard and did, to read a fault by.
  final List<String> log = [];

  /// What has begun and not ended, with the widget it began in.
  final Map<String, int> open = {};
  final Set<int> _thrown = {};
  int _throws = 0;
  bool wild = true;
  int _pointer = 100;

  /// The fingers down, by where they are.
  final Map<int, (TestPointer, Offset)> fingers = {};

  double value = 0.4;
  int row = 3;

  void fault(String what) =>
      faults.add('$what, after ${log.reversed.take(12)}');

  /// The app hears [what] in the [of]th widget.
  void hears(String what, int of) {
    log.add('$what $of');
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      fault('$what of $of was told in a build');
    }
    if (wild && random.nextInt(3) == 0) act();
  }

  void begins(String what, int of) {
    if (open.containsKey('$what $of')) fault('$what of $of began twice');
    open['$what $of'] = of;
    hears('$what begins', of);
  }

  void ends(String what, int of, {String how = 'ends'}) {
    if (open.remove('$what $of') == null) {
      fault('$what of $of ended what had not begun');
    }
    hears('$what $how', of);
  }

  /// A move of [what], which comes between its start and its end.
  void moves(String what, int of) {
    if (!open.containsKey('$what $of')) fault('$what of $of moved unbegun');
    hears('$what moves', of);
  }

  /// One thing an app does.
  void act() {
    final page = this.page.currentState;
    final what = random.nextInt(_acts.length);
    log.add('(${_acts[what]})');
    switch (what) {
      case 0:
        page?.change(() {});
      case 1:
        page?.change(() => page.shows = false);
      case 2:
        page?.change(() => page.instance++);
      case 3:
        final navigator = this.navigator.currentState;
        if (navigator == null || navigator.widget.pages.length > 3) return;
        unawaited(
          navigator.push<void>(
            PageRouteBuilder(
              opaque: random.nextBool(),
              transitionDuration: const Duration(milliseconds: 100),
              pageBuilder: (_, _, _) => const IgnorePointer(),
            ),
          ),
        );
      case 4:
        final navigator = this.navigator.currentState;
        if (navigator != null && navigator.canPop()) navigator.pop();
      case 5:
        page?.change(page.renew);
      case 6:
        _thrown.add(++_throws);
        throw _Mischief(_throws);
      case 7:
        // An event of its own, as the engine sends no event inside another.
        scheduleMicrotask(touch);
    }
  }

  /// The next finger comes down, or one that is down lifts.
  void touch() {
    if (fingers.length < 3) {
      final box = page.currentState?.box;
      if (box == null) return;
      final at =
          box.localToGlobal(Offset.zero) +
          Offset(
            random.nextDouble() * box.size.width,
            random.nextDouble() * box.size.height,
          );
      final finger = TestPointer(_pointer++);
      fingers[finger.pointer] = (finger, at);
      _send(finger.down(at, timeStamp: _now));
    } else {
      lift(fingers.keys.elementAt(random.nextInt(fingers.length)));
    }
  }

  Duration get _now => Duration(
    microseconds: tester.binding.clock.now().microsecondsSinceEpoch,
  );

  void _send(PointerEvent event) => tester.binding.handlePointerEvent(event);

  void lift(int pointer, {bool cancels = false}) {
    final (finger, _) = fingers.remove(pointer)!;
    _send(
      cancels ? finger.cancel(timeStamp: _now) : finger.up(timeStamp: _now),
    );
  }

  void drag(int pointer, Offset by) {
    final (finger, at) = fingers[pointer]!;
    fingers[pointer] = (finger, at + by);
    _send(finger.move(at + by, timeStamp: _now));
  }

  void reported(FlutterErrorDetails details) =>
      threw(details.exception, details.stack);

  void threw(Object error, [StackTrace? stack]) {
    if (error is _Mischief) {
      if (!_thrown.remove(error.number)) fault('$error was reported twice');
      return;
    }
    final by = '$stack'
        .split('\n')
        .where((line) => line.contains('package:apple_liquid_glass/'))
        .take(12)
        .join('\n');
    fault('the framework threw ${'$error'.split('\n').first}\n$by\n');
  }

  /// What must hold once a frame is over.
  void check() {
    final page = this.page.currentState;
    for (final MapEntry(key: what, value: of) in open.entries) {
      if (of >= 0 && page?.built != of) {
        fault('$what went with its widget and never ended');
      }
    }
    if (_thrown.isNotEmpty) fault('mischief $_thrown was swallowed');
    _thrown.clear();
  }
}

class const _Page(final _App app, final _Subject subject, {super.key})
    extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  bool shows = true;
  int instance = 0;

  /// The widget in the tree, or null: a change shows with the next frame.
  int? built;
  final _box = GlobalKey();

  /// The pages the app keeps on a tab.
  final List<GlassPage<Object?>> pages = [];

  ScrollController scroll = ScrollController();
  late ScrollHandoff handoff = _handoff();
  late WidgetStatesController states = WidgetStatesController();
  late GlassSwipeActionsController swipes = _swipes();

  RenderBox? get box => _box.currentContext?.findRenderObject() as RenderBox?;

  void change(VoidCallback change) {
    if (mounted) setState(change);
  }

  // A pull handed on by a scroll view, which began in the widget there was.
  ScrollHandoff _handoff() {
    var of = 0;
    return ScrollHandoff.drag(
      DragInteraction(
        onStart: (_) => widget.app.begins('pull', of = instance),
        onUpdate: (_) => widget.app.moves('pull', of),
        onEnd: (_) => widget.app.ends('pull', of),
        onCancel: (_) => widget.app.ends('pull', of, how: 'cancels'),
      ),
    );
  }

  GlassSwipeActionsController _swipes() =>
      GlassSwipeActionsController()
        ..addListener(() => widget.app.hears('swiped', instance));

  /// New controllers in place of the ones the widget has, which go at once.
  void renew() {
    instance++;
    scroll.dispose();
    states.dispose();
    // Flutter forbids to dispose of a notifier while it tells.
    scheduleMicrotask(swipes.dispose);
    scroll = ScrollController();
    handoff = _handoff();
    states = WidgetStatesController();
    swipes = _swipes();
  }

  @override
  void dispose() {
    scroll.dispose();
    states.dispose();
    swipes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    built = shows ? instance : null;
    return Center(
      child: SizedBox(
        key: _box,
        width: 320,
        height: 240,
        child: shows
            ? KeyedSubtree(
                key: ValueKey(instance),
                child: Center(child: widget.subject.build(this, instance)),
              )
            : null,
      ),
    );
  }
}

/// A widget under the walk, and what else the app does with it.
class const _Subject(
  final String name,
  final Widget Function(_PageState page, int of) build, {
  final void Function(_App app, BuildContext context)? shows,
});

List<GlassMenuEntry> _entries(_App app, int of) => [
  for (final title in ['One', 'Two', 'Three'])
    GlassMenuItem(
      title: title,
      onPressed: () => app.hears(title, of),
      onHighlightChanged: (on) => app.hears('$title lit $on', of),
    ),
];

Future<void> _never(_App app, int of) {
  app.hears('waits', of);
  return Completer<void>().future;
}

int _shown = 0;

/// A presentation begins as it is shown and ends as it says it is dismissed.
void _present(
  _App app,
  String name,
  Future<Object?> Function(VoidCallback onDismissed) show,
) {
  final id = '$name ${_shown++}';
  // Not told, but known: it is the app that shows it.
  app.open['$id -1'] = -1;
  var done = false;
  unawaited(
    show(() => app.ends(id, -1))
        .then((_) {
          if (done) app.fault('$id completed twice');
          done = true;
          app.hears('$id completed', -1);
        }, onError: app.threw)
        .catchError(app.threw),
  );
}

final _subjects = [
  _Subject(
    'a slider',
    (page, of) => GlassSlider(
      value: page.widget.app.value,
      statesController: page.states,
      onChanged: (value) {
        page.change(() => page.widget.app.value = value);
        page.widget.app.moves('change', of);
      },
      onChangeStart: (_) => page.widget.app.begins('change', of),
      onChangeEnd: (_) => page.widget.app.ends('change', of),
    ),
  ),
  _Subject(
    'a stepper',
    (page, of) => GlassStepper(
      value: page.widget.app.row.toDouble(),
      max: 1000,
      statesController: page.states,
      onChanged: (value) {
        page.change(() => page.widget.app.row = value.round());
        // A key steps it without a start.
        page.widget.app.hears('changed', of);
      },
      onChangeStart: (_) => page.widget.app.begins('change', of),
      onChangeEnd: (_) => page.widget.app.ends('change', of),
    ),
  ),
  _Subject('switches, segments and pages', (page, of) {
    final app = page.widget.app;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlassSwitch(
          value: app.row.isEven,
          onChanged: (on) {
            page.change(() => app.row = on ? 2 : 3);
            app.hears('switched', of);
          },
        ),
        GlassSegmentedControl<int>(
          value: app.row % 3,
          onChanged: (to) {
            page.change(() => app.row = to);
            app.hears('segment', of);
          },
          segments: const [
            GlassSegment(value: 0, label: Text('A')),
            GlassSegment(value: 1, label: Text('B')),
            GlassSegment(value: 2, label: Text('C')),
          ],
        ),
        GlassPageControl(
          count: 5,
          page: app.row % 5,
          onChanged: (to) {
            page.change(() => app.row = to);
            app.hears('page', of);
          },
        ),
        GlassButton(
          autorepeat: true,
          onPressed: () => app.hears('pressed', of),
          child: const Text('More'),
        ),
        GlassButton(
          awaitsOnPressed: true,
          onPressed: () => _never(app, of),
          child: const Text('Wait'),
        ),
      ],
    );
  }),
  _Subject('a wheel', (page, of) {
    final app = page.widget.app;
    return SizedBox(
      width: 200,
      height: 216,
      child: RawGlassWheel(
        itemCount: 12,
        looping: true,
        value: app.row % 12,
        onRowChanged: (row, laps) => app.hears('row', of),
        onChanged: (row) {
          page.change(() => app.row = row);
          app.hears('changed', of);
        },
        rowBuilder: (context, row) => Center(child: Text('$row')),
      ),
    );
  }),
  _Subject('interactions of its own', (page, of) {
    final app = page.widget.app;
    return Row(
      children: [
        Expanded(
          child: InputRegion(
            statesController: page.states,
            interactions: [
              DragInteraction(
                onStart: (_) => app.begins('drag', of),
                onUpdate: (_) => app.moves('drag', of),
                onEnd: (_) => app.ends('drag', of),
                onCancel: (_) => app.ends('drag', of, how: 'cancels'),
              ),
              PressInteraction(
                role: InteractionRole.observer,
                onHighlightChanged: (_, {required highlighted}) => highlighted
                    ? app.begins('press', of)
                    : app.ends('press', of),
                onTap: (_) => app.hears('tapped', of),
              ),
            ],
            child: const SizedBox.expand(),
          ),
        ),
        Expanded(
          child: InputRegion(
            interactions: [
              LongPressInteraction(
                duration: 0.1,
                onStart: (_) => app.begins('hold', of),
                onCommit: (_) => app.ends('hold', of),
                onCancel: (_) => app.ends('hold', of, how: 'cancels'),
              ),
            ],
            child: const SizedBox.expand(),
          ),
        ),
      ],
    );
  }),
  _Subject(
    'a list that hands its pulls on',
    (page, of) => ScrollHandoffRegion(
      handoff: page.handoff,
      child: ListView.builder(
        controller: page.scroll,
        itemExtent: 40,
        itemCount: 30,
        itemBuilder: (context, i) => Text('$i'),
      ),
    ),
  ),
  _Subject('swiped rows', (page, of) {
    final app = page.widget.app;
    return Column(
      children: [
        for (final asks in [false, true])
          GlassSwipeActions(
            controller: asks ? page.swipes : null,
            trailing: [
              GlassSwipeAction(
                title: 'Flag',
                confirm: asks
                    ? () {
                        app.hears('asked', of);
                        return app.random.nextBool()
                            ? Completer<bool>().future
                            : Future.value(app.random.nextBool());
                      }
                    : null,
                onPressed: () => app.hears('flagged', of),
              ),
            ],
            child: GlassListRow(
              title: const Text('Row'),
              onPressed: () => app.hears('pressed', of),
              onLongPress: () => app.hears('held', of),
            ),
          ),
      ],
    );
  }),
  _Subject('rows that move', (page, of) {
    final app = page.widget.app;
    return GlassListEditing(
      editing: true,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          GlassSliverRefreshControl(
            onRefresh: () {
              app.hears('refresh', of);
              return app.random.nextBool()
                  ? Completer<void>().future
                  : Future.value();
            },
          ),
          GlassSliverListSection(
            ids: const [1, 2, 3, 4],
            itemCount: 4,
            onReorderItem: (from, to) => app.hears('moved', of),
            itemBuilder: (context, i) => GlassListRow(
              title: Text('Row $i'),
              accessories: const [GlassListAccessory.reorder()],
            ),
          ),
        ],
      ),
    );
  }),
  _Subject('pages', (page, of) {
    final app = page.widget.app;
    return GlassPageView(
      onPageChanged: (_) => app.hears('page', of),
      children: const [
        SizedBox.expand(),
        SizedBox.expand(),
        SizedBox.expand(),
      ],
    );
  }),
  _Subject('fields', (page, of) {
    final app = page.widget.app;
    return Column(
      children: [
        GlassTextField(
          onChanged: (_) => app.hears('changed', of),
          onSubmitted: (_) => app.hears('submitted', of),
          onTap: () => app.hears('tapped', of),
        ),
        GlassSearchField(
          onChanged: (_) => app.hears('searched', of),
          onSubmitted: (_) => app.hears('submitted', of),
          onTap: () => app.hears('tapped', of),
        ),
        Expanded(
          child: GlassSectionIndex(
            titles: const ['A', 'B', 'C', 'D', 'E'],
            onSelected: (_) => app.hears('section', of),
            child: const SizedBox.expand(),
          ),
        ),
      ],
    );
  }),
  _Subject('a calendar', (page, of) {
    final app = page.widget.app;
    return OverflowBox(
      maxHeight: 400,
      child: GlassDatePicker(
        value: DateTime(2026, 10, 1 + app.row % 28),
        today: DateTime(2026, 10, 3),
        onChanged: (day) {
          page.change(() => app.row = day.day);
          app.hears('day', of);
        },
        onDisplayedMonthChanged: (_) => app.hears('month', of),
      ),
    );
  }),
  _Subject('times and a compact date', (page, of) {
    final app = page.widget.app;
    final at = DateTime(2026, 10, 1 + app.row % 28, app.row % 24);
    void changed(DateTime to) {
      page.change(() => app.row = to.hour);
      app.hears('time', of);
    }

    return OverflowBox(
      maxHeight: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlassCompactDatePicker(
            value: at,
            today: DateTime(2026, 10, 3),
            onChanged: changed,
          ),
          SizedBox(
            height: 216,
            child: GlassTimePicker(value: at, onChanged: changed),
          ),
        ],
      ),
    );
  }),
  _Subject(
    'tabs with pages of the app',
    (page, of) {
      final app = page.widget.app;
      return GlassTabScaffold(
        tabs: [
          for (final id in ['home', 'library'])
            GlassTab(
              id: id,
              icon: const SizedBox.square(dimension: 20),
              label: Text(id),
              pages: id == 'home' ? [...page.pages] : null,
              onDidRemovePage: id == 'home'
                  ? (gone) {
                      if (!page.pages.contains(gone)) {
                        app.fault('$gone was removed twice');
                      }
                      page.change(() => page.pages.remove(gone));
                      app.hears('page removed', of);
                    }
                  : null,
              onReselected: () => app.hears('reselected', of),
              builder: (_) => const SizedBox.expand(),
            ),
        ],
      );
    },
    shows: (app, context) {
      final page = app.page.currentState!;
      page.change(
        () => page.pages.add(
          GlassPage<void>(
            key: ValueKey(_shown++),
            child: const SizedBox.expand(),
          ),
        ),
      );
    },
  ),
  _Subject(
    'toasts',
    (page, of) => const SizedBox.expand(),
    shows: (app, context) => showGlassToast(
      context: context,
      duration: const Duration(milliseconds: 300),
      toast: GlassToast(
        title: const Text('Deleted'),
        action: GlassToastAction(
          onPressed: () => app.hears('undone', -1),
          child: const Text('Undo'),
        ),
      ),
    ),
  ),
  _Subject('menus', (page, of) {
    final app = page.widget.app;
    return Column(
      children: [
        GlassMenuAnchor(
          onOpen: () => app.begins('menu', of),
          onClose: () => app.ends('menu', of),
          menuChildren: _entries(app, of),
          builder: (context, controller, child) => GlassButton(
            onPressed: controller.open,
            child: const SizedBox(width: 200, height: 60),
          ),
        ),
        GlassContextMenu(
          onOpen: () => app.begins('context menu', of),
          onClose: () => app.ends('context menu', of),
          menuChildren: _entries(app, of),
          child: const SizedBox(width: 200, height: 80),
        ),
      ],
    );
  }),
  _Subject(
    'sheets',
    (page, of) => const SizedBox.expand(),
    shows: (app, context) => _present(
      app,
      'sheet',
      (onDismissed) => showGlassSheet<void>(
        context: context,
        detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
        onDetentChanged: (_) => app.hears('detent', -1),
        onDismissed: onDismissed,
        builder: (context) => ListView.builder(
          controller: GlassSheet.scrollControllerOf(context),
          itemExtent: 40,
          itemCount: 40,
          itemBuilder: (context, i) => Text('$i'),
        ),
      ),
    ),
  ),
  _Subject(
    'alerts, popovers and full screens',
    (page, of) => const SizedBox.expand(),
    shows: (app, context) => switch (app.random.nextInt(3)) {
      0 => _present(
        app,
        'alert',
        (onDismissed) => showGlassAlert(
          context: context,
          title: const Text('Alert'),
          onDismissed: onDismissed,
          actions: [
            const GlassAlertCancel(child: Text('Cancel')),
            GlassAlertAction(
              value: true,
              onPressed: () => app.hears('OK', -1),
              child: const Text('OK'),
            ),
          ],
        ),
      ),
      1 => _present(
        app,
        'popover',
        (onDismissed) => showGlassPopover<void>(
          context: context,
          anchor: GlassAnchor.context(context),
          onDismissed: onDismissed,
          builder: (context) => const SizedBox(width: 200, height: 100),
        ),
      ),
      _ => _present(
        app,
        'full screen',
        (onDismissed) => showGlassFullScreen<void>(
          context: context,
          onDismissed: onDismissed,
          builder: (context) => const SizedBox.expand(),
        ),
      ),
    },
  ),
];

/// Walks [subject] from [seed]: fingers, keys and the app at random.
Future<_App> _walk(WidgetTester tester, _Subject subject, int seed) async {
  GlassTestWindows.iPhone.apply(tester);
  final random = math.Random(seed);
  final app = _App(tester, random);
  final report = FlutterError.onError;
  FlutterError.onError = app.reported;
  final zone = Zone.current.fork(
    specification: ZoneSpecification(
      handleUncaughtError: (_, _, _, error, stack) => app.threw(error, stack),
    ),
  );
  try {
    await zone.run(() async {
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: app.navigator,
          home: GlassToaster(child: _Page(app, subject, key: app.page)),
        ),
      );
      Future<void> frames(int count) async {
        for (var i = 0; i < count && app.faults.isEmpty; i++) {
          await tester.pump(glassPumpStep);
          app.check();
        }
      }

      // The app throws where it is asked, not told, too: the walk's own calls.
      void guarded(VoidCallback act) {
        try {
          act();
        } on _Mischief catch (error) {
          app.threw(error);
        }
      }

      for (var step = 0; step < 100 && app.faults.isEmpty; step++) {
        final page = app.page.currentState!;
        // What the app took away or covered comes back soon, or the fingers
        // would find nothing.
        if (random.nextInt(3) == 0) {
          page.change(() => page.shows = true);
          final navigator = app.navigator.currentState!;
          if (subject.shows == null && navigator.canPop()) navigator.pop();
        }
        switch (random.nextInt(14)) {
          case 0 || 1 || 2:
            guarded(app.touch);
          case 3 || 4 || 5 || 6 when app.fingers.isNotEmpty:
            final finger = app.fingers.keys.elementAt(
              random.nextInt(app.fingers.length),
            );
            final by = Offset(
              random.nextInt(61) - 30,
              random.nextInt(61) - 20,
            );
            for (var i = 0; i < 5 && app.fingers.containsKey(finger); i++) {
              guarded(() => app.drag(finger, by));
              await frames(1);
            }
          case 7 when app.fingers.isNotEmpty:
            guarded(
              () => app.lift(
                app.fingers.keys.first,
                cancels: random.nextInt(4) == 0,
              ),
            );
          case 8:
            await tester.sendKeyEvent(
              [
                LogicalKeyboardKey.tab,
                LogicalKeyboardKey.arrowRight,
                LogicalKeyboardKey.enter,
                LogicalKeyboardKey.escape,
              ][random.nextInt(4)],
            );
          case 9:
            guarded(app.act);
          case 10 || 11:
            if (subject.shows case final show? when page.mounted) {
              guarded(() => show(app, page.context));
            }
          default:
            await frames(random.nextInt(30));
        }
        await frames(1 + random.nextInt(4));
      }
      // At last the app is quiet, and all of it goes under the fingers.
      app.wild = false;
      if (app.faults.isEmpty) {
        await tester.pumpWidget(const SizedBox());
        app.check();
        if (app.open.isNotEmpty) app.fault('${app.open.keys} never ended');
        for (final finger in [...app.fingers.keys]) {
          app.lift(finger);
        }
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  } finally {
    FlutterError.onError = report;
  }
  return app;
}

void main() {
  // CI walks a few seeds; ENDS_WALKS=200 walks more.
  const walks = int.fromEnvironment('ENDS_WALKS', defaultValue: 8);

  for (final subject in _subjects) {
    for (var seed = walkFrom; seed < walkFrom + walks; seed++) {
      testWidgets('${subject.name} end each change once, in order, whatever '
          'the app does as it hears of it ($seed)', (tester) async {
        pinDeviceTime(tester);
        final app = await _walk(tester, subject, seed);
        if (app.faults.isNotEmpty) fail(app.faults.first);
      });
    }
  }
}
