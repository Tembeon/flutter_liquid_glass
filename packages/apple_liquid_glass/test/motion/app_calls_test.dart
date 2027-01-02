import 'dart:async';
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Calls back as it builds, lays out, paints and goes.
class const _Ends({
  final VoidCallback? onBuild,
  final VoidCallback? onLayout,
  final VoidCallback? onPaint,
  final VoidCallback? onDispose,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Ends> createState() => _EndsState();
}

class _EndsState() extends State<_Ends> {
  @override
  void dispose() {
    widget.onDispose?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    widget.onBuild?.call();
    return LayoutBuilder(
      builder: (context, constraints) {
        widget.onLayout?.call();
        return CustomPaint(painter: _Paints(widget.onPaint));
      },
    );
  }
}

class const _Paints(final VoidCallback? onPaint) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => onPaint?.call();

  @override
  bool shouldRepaint(_Paints oldDelegate) => true;
}

void main() {
  SchedulerPhase phase() => SchedulerBinding.instance.schedulerPhase;

  testWidgets('between frames, as a frame begins and once it is over the app '
      'hears at once', (tester) async {
    final heard = <SchedulerPhase>[];
    void tell() {
      final before = heard.length;
      tellApp(() => heard.add(phase()));
      expect(heard, hasLength(before + 1));
    }

    tell();
    tester.binding.scheduleFrameCallback((_) {
      tell();
      // Runs before the frame builds.
      unawaited(Future.microtask(tell));
    });
    tester.binding.addPostFrameCallback((_) => tell());
    await tester.pump();
    expect(
      heard,
      SchedulerPhase.values.toSet()..remove(SchedulerPhase.persistentCallbacks),
    );
  });

  testWidgets('what ends as the tree builds, lays out, paints or is taken down '
      'is heard once the frame is over, in the order it ended', (tester) async {
    final heard = <(String, SchedulerPhase)>[];
    late StateSetter setState;
    VoidCallback tells(String name) =>
        () => tellApp(() {
          setState(() {});
          heard.add((name, phase()));
        });

    Widget app({required bool shown}) => Column(
      children: [
        StatefulBuilder(
          builder: (context, set) {
            setState = set;
            return const SizedBox();
          },
        ),
        if (shown)
          _Ends(key: const ValueKey('goes'), onDispose: tells('disposed')),
        if (!shown)
          _Ends(
            onBuild: tells('built'),
            onLayout: tells('laid out'),
            onPaint: tells('painted'),
          ),
      ],
    );

    await tester.pumpWidget(app(shown: true));
    await tester.pumpWidget(app(shown: false));
    expect(heard, [
      for (final name in ['built', 'laid out', 'painted', 'disposed'])
        (name, SchedulerPhase.postFrameCallbacks),
    ]);
    await tester.pump();
    expect(heard, hasLength(4));
  });

  testWidgets('one told once the tree is free waits for those told before it', (
    tester,
  ) async {
    final heard = <String>[];
    await tester.pumpWidget(
      _Ends(
        onBuild: () {
          // Registered first, so it runs before what waits is told.
          SchedulerBinding.instance.addPostFrameCallback((_) {
            tellApp(() => heard.add('third'));
            heard.add('after');
          });
          tellApp(() => heard.add('first'));
          tellApp(() => heard.add('second'));
        },
      ),
    );
    expect(heard, ['first', 'second', 'third', 'after']);
  });

  testWidgets('a call that ends something else is heard whole, after what '
      'waited', (tester) async {
    final heard = <String>[];
    void ends() {
      heard.add('one');
      tellApp(() => heard.add('ended by one'));
      heard.add('one done');
    }

    tellApp(ends);
    expect(heard, ['one', 'ended by one', 'one done']);

    heard.clear();
    await tester.pumpWidget(
      _Ends(
        onBuild: () {
          tellApp(ends);
          tellApp(() => heard.add('two'));
        },
      ),
    );
    expect(heard, ['one', 'two', 'ended by one', 'one done']);
  });

  testWidgets("what a step of the package's own tells is heard in the step's "
      'place', (tester) async {
    final heard = <String>[];
    void step() {
      tellApp(() {
        heard.add('one');
        tellApp(() => heard.add('ended by one'));
      });
      tellApp(() => heard.add('two'));
    }

    tellAppThrough(step);
    expect(heard, ['one', 'ended by one', 'two']);

    heard.clear();
    await tester.pumpWidget(
      _Ends(
        onBuild: () {
          tellAppThrough(step);
          tellApp(() => heard.add('told after the step'));
        },
      ),
    );
    // The app's own call ends something now, after what waited.
    expect(heard, ['one', 'told after the step', 'ended by one', 'two']);

    heard.clear();
    await tester.pumpWidget(
      _Ends(
        key: UniqueKey(),
        onBuild: () {
          tellAppThrough(() => tellApp(() => heard.add('cancel')));
          tellApp(() => heard.add('dismissed'));
        },
      ),
    );
    expect(heard, ['cancel', 'dismissed']);
    tellApp(() => heard.add('later'));
    expect(heard.last, 'later');
  });

  testWidgets('one that throws is reported and stops nothing', (tester) async {
    final heard = <String>[];
    final errors = <FlutterErrorDetails>[];
    final report = FlutterError.onError;
    FlutterError.onError = errors.add;
    void throws() => throw StateError('the app');
    tellApp(throws);
    heard.add('went on');
    await tester.pumpWidget(
      _Ends(
        onBuild: () {
          tellApp(throws);
          tellApp(() => heard.add('behind it'));
        },
      ),
    );
    FlutterError.onError = report;
    expect(heard, ['went on', 'behind it']);
    expect(
      [for (final error in errors) error.exception],
      [
        isStateError,
        isStateError,
      ],
    );
    expect(errors.first.library, 'apple_liquid_glass');
    expect(errors.first.context.toString(), "while calling an app's callback");
  });

  testWidgets('the app is asked at once, in a build too, and an app that '
      'throws gives the answer it is asked with', (tester) async {
    final answers = <int>[];
    await tester.pumpWidget(
      _Ends(
        onBuild: () => answers.addAll([
          askApp(() => 1, otherwise: 0),
          askApp(() => throw StateError('the app'), otherwise: 0),
        ]),
      ),
    );
    expect(answers, [1, 0]);
    expect(tester.takeException(), isStateError);
  });

  testWidgets('what ends in one view is heard once every view has built', (
    tester,
  ) async {
    final other = _OtherView(tester);
    final heard = <String>[];
    Widget app(String name) => ViewCollection(
      views: [
        View(
          view: tester.view,
          child: _Ends(
            key: ValueKey(name),
            onBuild: () => heard.add('$name built, first view'),
            onDispose: () => tellApp(() => heard.add('$name gone')),
          ),
        ),
        View(
          view: other,
          child: _Ends(
            key: ValueKey(name),
            onBuild: () {
              heard.add('$name built, second view');
              tellApp(() => heard.add('$name told, second view'));
            },
          ),
        ),
      ],
    );
    await tester.pumpWidget(app('a'), wrapWithView: false);
    heard.clear();
    await tester.pumpWidget(app('b'), wrapWithView: false);
    expect(heard, [
      'b built, first view',
      'b built, second view',
      'b told, second view',
      'a gone',
    ]);
  });
}

/// A second view, as a second window is.
class _OtherView(WidgetTester tester) extends TestFlutterView {
  this
    : super(
        view: tester.view,
        platformDispatcher: tester.platformDispatcher,
        display: tester.view.display,
      );

  @override
  int get viewId => 100;

  @override
  void render(ui.Scene scene, {Size? size}) {}

  @override
  void updateSemantics(ui.SemanticsUpdate update) {}
}
