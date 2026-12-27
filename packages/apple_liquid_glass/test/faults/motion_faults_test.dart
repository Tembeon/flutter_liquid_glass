import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

const _key = ValueKey('region');

Offset _middle(WidgetTester tester) => tester.getCenter(find.byKey(_key));

Future<void> _tap(WidgetTester tester) async {
  final finger = await tester.startGesture(_middle(tester));
  await tester.pumpMotionFrames(4);
  await finger.up();
}

Future<void> _hold(WidgetTester tester) async {
  final finger = await tester.startGesture(_middle(tester));
  await tester.pumpMotionFrames(50);
  await finger.up();
}

Future<void> _drag(WidgetTester tester) async {
  final finger = await tester.startGesture(_middle(tester));
  for (var i = 0; i < 4; i++) {
    await finger.moveBy(const Offset(12, 0));
    await tester.pumpMotionFrames(1);
  }
  await finger.up();
}

/// A region with [interactions], made once for its life.
class const _Region({
  required final List<Interaction> Function() interactions,
  final MotionHaptic? Function(InteractionEvent event)? feedback,
}) extends StatefulWidget {
  @override
  State<_Region> createState() => _RegionState();
}

class _RegionState() extends State<_Region> {
  late final _interactions = widget.interactions();
  final states = WidgetStatesController();

  @override
  void dispose() {
    states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InputRegion(
    key: _key,
    interactions: _interactions,
    feedback: widget.feedback,
    statesController: states,
    semantics: const SemanticsProperties(label: 'Region'),
    child: ListenableBuilder(
      listenable: states,
      builder: (context, _) => SizedBox(
        width: 100,
        height: 100,
        child: Text('${states.value.map((state) => state.name)}'),
      ),
    ),
  );
}

final class _Player(final AppCalls app) implements MotionHapticPlayer {
  @override
  void touchBegan() => app.add('touch');

  @override
  void prepare(MotionHaptic haptic) {}

  @override
  void play(MotionHaptic haptic, {double intensity = 1}) => app.add('play');
}

void main() {
  testFaults(
    Subject(
      'A press',
      build: (app) => _Region(
        interactions: () => [
          PressInteraction(
            onHighlightChanged: (t, {required highlighted}) =>
                app.add('highlight $highlighted'),
            onTap: (_) => app.add('tap'),
          ),
        ],
      ),
      uses: const {'a tap': _tap},
    ),
  );

  testFaults(
    Subject(
      'A tap, a double tap and a dwell',
      build: (app) => _Region(
        interactions: () => [
          TapInteraction(count: 2, onTap: (_, _) => app.add('double')),
          TapInteraction(onTap: (_, _) => app.add('tap')),
          DwellInteraction(duration: 0.03, onDwell: (_) => app.add('dwell')),
        ],
      ),
      uses: {
        'one': _tap,
        'two': (tester) async {
          await _tap(tester);
          await tester.pumpMotionFrames(2);
          if (find.byKey(_key).evaluate().isNotEmpty) await _tap(tester);
        },
      },
    ),
  );

  testFaults(
    Subject(
      'A long press beside a tap',
      build: (app) => _Region(
        interactions: () => [
          LongPressInteraction(
            armAfter: 0.1,
            onArmed: (_) => app.add('armed'),
            onStart: (_) => app.add('start'),
            onCommit: (_) => app.add('commit'),
            onCancel: (_) => app.add('cancel'),
            onFail: (_) => app.add('fail'),
          ),
          PressInteraction(
            role: InteractionRole.content,
            onTap: (_) => app.add('tap'),
          ),
        ],
      ),
      uses: const {'a tap': _tap, 'a hold': _hold},
    ),
  );

  Widget dragged(AppCalls app) => _Region(
    interactions: () => [
      DragInteraction(
        onStart: (_) => app.add('start'),
        onUpdate: (_) => app.add('update'),
        onEnd: (_) => app.add('end'),
        onCancel: (_) => app.add('cancel'),
      ),
      PressInteraction(
        role: InteractionRole.content,
        onTap: (_) => app.add('tap'),
      ),
    ],
  );
  testFaults(
    Subject('A drag', build: dragged, uses: const {'a drag': _drag}),
  );
  testFaults(
    Subject(
      'A drag in a scroll view across it',
      build: (app) => SingleChildScrollView(
        child: SizedBox(
          height: 2000,
          child: Align(
            alignment: Alignment.topCenter,
            child: dragged(app),
          ),
        ),
      ),
      uses: const {'a drag': _drag},
    ),
  );

  testFaults(
    Subject(
      'A secondary click and a command',
      build: (app) => _Region(
        interactions: () => [
          SecondaryClickInteraction(onClick: (_, _) => app.add('click')),
          CommandInteraction(
            onActivate: (_) => app.add('activate'),
            onAdjust: (_) => app.add('adjust'),
          ),
        ],
      ),
      uses: {
        'a click': (tester) async {
          final mouse = await tester.startGesture(
            _middle(tester),
            kind: PointerDeviceKind.mouse,
            buttons: kSecondaryButton,
          );
          await tester.pumpMotionFrames(2);
          await mouse.up();
          await mouse.removePointer();
        },
      },
    ),
  );

  testFaults(
    Subject(
      'What picks and plays the haptics',
      stops: const {'feedback'},
      build: (app) => MotionHapticScope(
        player: _Player(app),
        child: _Region(
          interactions: () => [PressInteraction()],
          feedback: (event) => app.answer('feedback', MotionHaptic.selection),
        ),
      ),
      uses: const {'a tap': _tap},
    ),
  );

  testFaults(
    Subject(
      'Zones a finger slides over',
      stops: const {'from'},
      build: (app) => _Zones(app: app),
      uses: {
        'a slide': (tester) async {
          final finger = await tester.startGesture(
            tester.getTopLeft(find.byKey(_key)) + const Offset(130, 50),
          );
          await tester.pumpMotionFrames(2);
          for (var i = 0; i < 5; i++) {
            await finger.moveBy(const Offset(-20, 0));
            await tester.pumpMotionFrames(1);
          }
          await finger.up();
        },
      },
    ),
  );

  testFaults(
    Subject(
      'A layout that says it changed, and a completion',
      mustNotRebuild: const {'layout'},
      build: (app) => _Layout(app: app),
      uses: {
        'a change': (tester) async =>
            tester.state<_LayoutState>(find.byType(_Layout)).change(),
      },
    ),
  );
}

class const _Layout({required final AppCalls app}) extends StatefulWidget {
  @override
  State<_Layout> createState() => _LayoutState();
}

class _LayoutState() extends State<_Layout> {
  bool _wide = false;

  void change() => withSpring(
    Spring.snappy,
    () => setState(() => _wide = !_wide),
    onComplete: (finished) => widget.app.add('completion'),
  );

  @override
  Widget build(BuildContext context) => MotionLayout(
    onLayout: (_) => widget.app.add('layout'),
    layoutBuilder: (context, children) => Row(children: children),
    children: [
      SizedBox(
        key: const ValueKey(0),
        width: _wide ? 200 : 100,
        height: 50,
        child: const Text('First'),
      ),
      const SizedBox(
        key: ValueKey(1),
        width: 50,
        height: 50,
        child: Text('Second'),
      ),
    ],
  );
}

class const _Zones({required final AppCalls app}) extends StatefulWidget {
  @override
  State<_Zones> createState() => _ZonesState();
}

class _ZonesState() extends State<_Zones> {
  final _frames = ValueNotifier(0);
  // The host hears a touch between the zones.
  final List<Interaction> _host = [
    PressInteraction(role: InteractionRole.content),
  ];
  late final _presses = [
    for (var i = 0; i < 2; i++)
      [PressInteraction(onTap: (_) => widget.app.add('tap $i'))],
  ];

  @override
  void dispose() {
    _frames.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InputZones<int>(
    key: _key,
    slides: true,
    slidesFrom: (position) => widget.app.answer('from', true),
    feedback: (zone, event) => widget.app.answer('feedback', null),
    frameOf: (zone) => InputZoneFrame(Rect.fromLTWH(zone * 50, 0, 50, 100)),
    frames: _frames,
    interactions: _host,
    zones: [
      for (var i = 0; i < 2; i++)
        InputZone(
          id: i,
          interactions: _presses[i],
          semantics: SemanticsProperties(label: 'Zone $i'),
        ),
    ],
    child: const SizedBox(
      width: 160,
      height: 100,
      child: ColoredBox(color: Color(0xFFCCCCCC)),
    ),
  );
}
