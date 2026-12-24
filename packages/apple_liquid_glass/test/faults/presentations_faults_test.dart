import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

/// A button at the top that shows something.
Widget _opener(void Function(BuildContext context) show) => Align(
  alignment: const Alignment(0, -0.8),
  child: Builder(
    builder: (context) => GlassButton(
      onPressed: () => show(context),
      child: const Text('Open'),
    ),
  ),
);

Future<void> _open(WidgetTester tester) async {
  await tester.tapAt(tester.getCenter(find.text('Open')));
  await tester.pumpMotionFrames(80);
}

Future<void> _tap(WidgetTester tester, String text) async {
  if (find.text(text).evaluate().isEmpty) return;
  await tester.tapAt(tester.getCenter(find.text(text).last));
  await tester.pumpMotionFrames(80);
}

Future<void> _escape(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pumpMotionFrames(80);
}

List<GlassMenuEntry> _entries(AppCalls app) => [
  GlassMenuItem(
    title: 'First',
    onHighlightChanged: (on) => app.add('first ${on ? 'lit' : 'out'}'),
    onPressed: () => app.add('pressed'),
  ),
  GlassMenuItem(
    title: 'Second',
    onHighlightChanged: (on) => app.add('second ${on ? 'lit' : 'out'}'),
    onPressed: () => app.add('pressed'),
  ),
];

Future<void> _slideToSecond(WidgetTester tester) async {
  final finger = await tester.startGesture(
    tester.getCenter(find.text('First')),
  );
  await tester.pumpMotionFrames(10);
  // Gone with its menu.
  if (find.text('Second').evaluate().isNotEmpty) {
    await finger.moveTo(tester.getCenter(find.text('Second')));
  }
  await tester.pumpMotionFrames(10);
  await finger.up();
  await tester.pumpMotionFrames(80);
}

void main() {
  testFaults(
    Subject(
      'A menu that says it opens, lights and closes',
      build: (app) => GlassMenuAnchor(
        onOpen: () => app.add('open'),
        onClose: () => app.add('close'),
        menuChildren: _entries(app),
        builder: (context, controller, child) => GlassButton(
          onPressed: controller.open,
          child: const Text('Open'),
        ),
      ),
      uses: {
        'a slide onto a row': (tester) async {
          await _open(tester);
          if (find.text('First').evaluate().isEmpty) return;
          await _slideToSecond(tester);
        },
        'one touch': (tester) async {
          final finger = await tester.startGesture(
            tester.getCenter(find.text('Open')),
          );
          await tester.pumpMotionFrames(60);
          if (find.text('Second').evaluate().isNotEmpty) {
            await finger.moveTo(tester.getCenter(find.text('Second')));
          }
          await tester.pumpMotionFrames(10);
          await finger.up();
          await tester.pumpMotionFrames(80);
        },
        'Escape': (tester) async {
          await _open(tester);
          await _escape(tester);
        },
      },
    ),
  );

  testFaults(
    Subject(
      'A context menu',
      build: (app) => GlassContextMenu(
        onOpen: () => app.add('open'),
        onClose: () => app.add('close'),
        menuChildren: _entries(app),
        child: const SizedBox(width: 120, height: 80, child: Text('Open')),
      ),
      uses: {
        'a hold and a tap': (tester) async {
          final finger = await tester.startGesture(
            tester.getCenter(find.text('Open')),
          );
          await tester.pumpMotionFrames(80);
          await finger.up();
          await tester.pumpMotionFrames(40);
          await _tap(tester, 'Second');
        },
      },
    ),
  );

  testFaults(
    Subject(
      'An alert',
      build: (app) => _opener(
        (context) => unawaited(
          showGlassAlert(
            context: context,
            title: const Text('Alert'),
            onDismissed: () => app.add('dismissed'),
            actions: [
              const GlassAlertAction.cancel(child: Text('Cancel')),
              GlassAlertAction(
                onPressed: () => app.add('pressed'),
                child: const Text('OK'),
              ),
            ],
          ),
        ),
      ),
      uses: {
        'a choice': (tester) async {
          await _open(tester);
          await _tap(tester, 'OK');
        },
        'Escape': (tester) async {
          await _open(tester);
          await _escape(tester);
        },
      },
    ),
  );

  testFaults(
    Subject(
      'An alert with a field',
      build: (app) => _opener(
        (context) => unawaited(
          showGlassAlert(
            context: context,
            title: const Text('Alert'),
            textFields: [
              GlassAlertTextField(onChanged: (_) => app.add('typed')),
            ],
            actions: const [GlassAlertAction.cancel(child: Text('Cancel'))],
          ),
        ),
      ),
      uses: {
        'typing': (tester) async {
          await _open(tester);
          await tester.enterText(find.byType(EditableText), 'a');
          await tester.pumpMotionFrames(10);
          await _tap(tester, 'Cancel');
        },
      },
    ),
  );

  Widget sheet(AppCalls app, {bool dismissible = true}) => _opener(
    (context) => unawaited(
      showGlassSheet<void>(
        context: context,
        isDismissible: dismissible,
        onDismissAttempt: () => app.add('attempt'),
        onDismissed: () => app.add('dismissed'),
        onDetentChanged: (_) => app.add('detent'),
        showDragHandle: true,
        detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
        builder: (context) => Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 60),
            child: GlassButton(
              onPressed: () {
                app.add('pressed');
                Navigator.pop(context);
              },
              child: const Text('Close'),
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> pull(WidgetTester tester, double by) async {
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Close')) + const Offset(120, 0),
    );
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(Offset(0, by / 10));
      await tester.pumpMotionFrames(1);
    }
    await finger.up();
    await tester.pumpMotionFrames(80);
  }

  testFaults(
    Subject(
      'A sheet',
      build: sheet,
      uses: {
        'a pull up, then away': (tester) async {
          await _open(tester);
          await pull(tester, -300);
          if (find.text('Close').evaluate().isEmpty) return;
          await pull(tester, 600);
          if (find.text('Close').evaluate().isEmpty) return;
          await pull(tester, 600);
        },
        'its button': (tester) async {
          await _open(tester);
          await _tap(tester, 'Close');
          // An app that threw or did nothing leaves it open.
          if (find.text('Close').evaluate().isNotEmpty) await _escape(tester);
        },
      },
    ),
  );

  testFaults(
    Subject(
      'A sheet that stays',
      build: (app) => sheet(app, dismissible: false),
      uses: {
        'a pull and a tap outside': (tester) async {
          await _open(tester);
          await pull(tester, 300);
          await tester.tapAt(const Offset(200, 30));
          await tester.pumpMotionFrames(60);
          final close = find.text('Close');
          if (close.evaluate().isNotEmpty) {
            Navigator.pop(tester.element(close));
          }
          await tester.pumpMotionFrames(80);
        },
      },
    ),
  );

  testFaults(
    Subject(
      'A popover',
      build: (app) => _opener(
        (context) => unawaited(
          showGlassPopover<void>(
            context: context,
            anchor: GlassAnchor.context(context),
            onDismissed: () => app.add('dismissed'),
            builder: (context) =>
                const SizedBox(width: 200, height: 100, child: Text('In')),
          ),
        ),
      ),
      uses: {
        'Escape': (tester) async {
          await _open(tester);
          await _escape(tester);
        },
      },
    ),
  );

  testFaults(
    Subject(
      'A full screen',
      build: (app) => _opener(
        (context) => unawaited(
          showGlassFullScreen<void>(
            context: context,
            onDismissed: () => app.add('dismissed'),
            builder: (context) => GlassButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ),
        ),
      ),
      uses: {
        'its button': (tester) async {
          await _open(tester);
          await _tap(tester, 'Close');
        },
      },
    ),
  );

  testFaults(
    Subject(
      'A toast with an action',
      build: (app) => GlassToaster(
        child: _opener(
          (context) => showGlassToast(
            context: context,
            duration: const Duration(seconds: 3),
            toast: GlassToast(
              title: const Text('Deleted'),
              action: Builder(
                builder: (context) => GlassButton(
                  onPressed: () {
                    app.add('undo');
                    if (app.ignores) return;
                    GlassToastEntry.of(context).dismiss();
                  },
                  child: const Text('Undo'),
                ),
              ),
            ),
          ),
        ),
      ),
      uses: {
        'its action': (tester) async {
          await _open(tester);
          await _tap(tester, 'Undo');
        },
      },
    ),
  );

  testFaults(
    Subject(
      'A compact date picker',
      build: (app) => GlassCompactDatePicker(
        value: DateTime(2026, 10, 3),
        today: DateTime(2026, 10, 3),
        onChanged: (_) => app.add('changed'),
      ),
      uses: {
        'a day': (tester) async {
          await tester.tapAt(
            tester.getCenter(find.byType(GlassCompactDatePicker)),
          );
          await tester.pumpMotionFrames(80);
          await _tap(tester, '15');
          await _escape(tester);
        },
      },
    ),
  );
}
