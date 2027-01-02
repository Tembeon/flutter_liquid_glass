import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'presentations/support.dart' show alertApp, pageDim;

BuildContext _context(GlobalKey<NavigatorState> navigator) =>
    navigator.currentContext!;

void main() {
  group('a confirmation', () {
    Future<List<bool>> ask(
      WidgetTester tester, {
      bool destructive = false,
      bool anchored = false,
    }) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(alertApp(navigator));
      final answers = <bool>[];
      final context = _context(navigator);
      unawaited(
        showGlassConfirmation(
          context: context,
          title: const Text('Delete?'),
          confirmLabel: const Text('Delete'),
          cancelLabel: const Text('Keep'),
          destructive: destructive,
          anchor: anchored
              ? const GlassAnchor.rect(Rect.fromLTWH(100, 300, 100, 44))
              : null,
        ).then(answers.add),
      );
      await tester.settleMotion();
      return answers;
    }

    testWidgets('is true for its own button alone', (tester) async {
      final yes = await ask(tester, destructive: true);
      await tester.pickGlassAlertAction('Delete');
      expect(yes, [true]);
      final no = await ask(tester, destructive: true);
      await tester.pickGlassAlertAction('Keep');
      expect(no, [false]);
      final popped = await ask(tester, destructive: true);
      Navigator.of(tester.element(find.text('Delete?'))).pop();
      await tester.settleMotion();
      expect(popped, [false]);
    });

    testWidgets('says Cancel in the words of the app for its other button, '
        'unless given one', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      for (final delegate in [null, const _DutchDelegate()]) {
        await tester.pumpWidget(
          alertApp(
            navigator,
            home: Builder(
              builder: (context) => Localizations.override(
                context: context,
                delegates: [?delegate],
                child: const Center(child: Text('Home')),
              ),
            ),
          ),
        );
        final answer = showGlassConfirmation(
          context: tester.element(find.text('Home')),
          title: const Text('Delete?'),
          confirmLabel: const Text('Delete'),
        );
        await tester.settleMotion();
        await tester.pickGlassAlertAction(
          delegate == null ? 'Cancel' : 'Annuleer',
        );
        expect(await answer, isFalse);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('answers Return with yes unless it is destructive', (
      tester,
    ) async {
      final yes = await ask(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.settleMotion();
      expect(yes, [true]);
      final escaped = await ask(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.settleMotion();
      expect(escaped, [false]);
    });

    testWidgets('stands at its anchor, where a tap outside is no', (
      tester,
    ) async {
      final answers = await ask(tester, destructive: true, anchored: true);
      expect(find.text('Keep'), findsNothing);
      await tester.dismissGlassPresentation();
      expect(answers, [false]);
    });

    for (final anchored in [false, true]) {
      testWidgets('names its route, ${anchored ? 'anchored' : 'centered'}', (
        tester,
      ) async {
        GlassTestWindows.iPhone.apply(tester);
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(alertApp(navigator));
        final answer = showGlassConfirmation(
          context: _context(navigator),
          title: const Text('Delete?'),
          confirmLabel: const Text('Delete'),
          anchor: anchored
              ? const GlassAnchor.rect(Rect.fromLTWH(100, 300, 100, 44))
              : null,
          routeSettings: const RouteSettings(name: 'delete'),
        );
        await tester.settleMotion();
        final route = ModalRoute.of(tester.element(find.text('Delete?')))!;
        expect(route.settings.name, 'delete');
        route.navigator!.pop();
        await tester.settleMotion();
        expect(await answer, isFalse);
      });
    }
  });

  // The sizes UIKit draws an alert's text at, at the default setting and the
  // accessibility ones: the title and the buttons, and the message.
  const alertText = [
    (17.0, 15.0),
    (28.0, 25.0),
    (33.0, 30.0),
    (40.0, 36.0),
    (47.0, 42.0),
    (53.0, 49.0),
  ];

  double drawnSize(WidgetTester tester, String text) {
    final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
    expect(paragraph.didExceedMaxLines, isFalse, reason: '"$text" is whole');
    return paragraph.textScaler.scale(paragraph.text.style!.fontSize!);
  }

  Rect button(WidgetTester tester, String label) => tester.getRect(
    find
        .ancestor(of: find.text(label), matching: find.byType(CustomPaint))
        .first,
  );

  for (final anchored in [false, true]) {
    testWidgets('at the accessibility text sizes the text has its full size '
        'and a label takes the lines it needs, '
        '${anchored ? 'in a popover' : 'in an alert'}', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(alertApp(navigator));
      for (final (body, message) in alertText.skip(1)) {
        tester.platformDispatcher.textScaleFactorTestValue = body / 17;
        await tester.pump();
        final answer = showGlassActionSheet<String>(
          context: _context(navigator),
          anchor: anchored
              ? const GlassAnchor.rect(Rect.fromLTWH(180, 60, 44, 44))
              : null,
          title: const Text('Sure?'),
          message: const Text('For good'),
          actions: const [
            GlassAlertAction(value: 'one', child: Text('Keep')),
            GlassAlertAction(value: 'all', child: Text('Remove it for good')),
          ],
        );
        await tester.settleMotion();
        expect(drawnSize(tester, 'Sure?'), moreOrLessEquals(body));
        expect(drawnSize(tester, 'For good'), moreOrLessEquals(message));
        expect(drawnSize(tester, 'Keep'), moreOrLessEquals(body));
        expect(drawnSize(tester, 'Remove it for good'), moreOrLessEquals(body));
        final short = button(tester, 'Keep');
        final long = button(tester, 'Remove it for good');
        final line = tester.getSize(find.text('Keep')).height;
        final label = tester.getRect(find.text('Remove it for good'));
        expect(label.height, greaterThan(1.9 * line));
        expect(long.top - short.bottom, moreOrLessEquals(8));
        expect(
          long.height - label.height,
          moreOrLessEquals(short.height - line, epsilon: 1),
        );
        expect(label.center.dy, moreOrLessEquals(long.center.dy));
        if (!anchored) {
          expect(long.width, moreOrLessEquals(366 - 2 * 16, epsilon: 0.01));
          expect(long.center.dx, moreOrLessEquals(402 / 2));
        }
        await tester.ensureVisible(find.text('Remove it for good'));
        await tester.settleMotion();
        await tester.tapAt(
          button(tester, 'Remove it for good').bottomCenter -
              const Offset(0, 6),
        );
        await tester.settleMotion();
        expect(await answer, 'all');
      }
    });
  }

  testWidgets('below the accessibility text sizes a label too wide for its '
      'button shrinks on its line, to 0.58 of its size', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    // The test font draws a letter as wide as it is tall, so a line of the
    // button's 264 points has 15 at the default size.
    const fits = 'Fourteen signs';
    const shrinks = 'Twenty one characters';
    const ends = 'Characters far past what the line has';
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Title'),
        actions: const [
          GlassAlertAction(value: 1, child: Text(fits)),
          GlassAlertAction(value: 2, child: Text(shrinks)),
          GlassAlertAction(value: 3, child: Text(ends)),
        ],
      ),
    );
    for (final body in [17.0, 23.0]) {
      tester.platformDispatcher.textScaleFactorTestValue = body / 17;
      await tester.settleMotion();
      ({double height, double width, bool whole}) shown(String text) {
        final rect = tester.getRect(find.text(text));
        final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
        return (
          width: rect.width,
          height: rect.height / paragraph.size.height * body,
          whole: !paragraph.didExceedMaxLines,
        );
      }

      final small = shown(shrinks);
      expect(small.whole, body == 17, reason: 'at $body');
      expect(small.width, moreOrLessEquals(264, epsilon: 0.01));
      expect(
        small.height,
        moreOrLessEquals(body == 17 ? 264 / 21 : 23 * 0.58, epsilon: 0.01),
      );
      final least = shown(ends);
      expect(least.whole, isFalse);
      expect(least.height, moreOrLessEquals(body * 0.58, epsilon: 0.01));
      expect(shown(fits).whole, isTrue);
      expect(button(tester, shrinks).height, button(tester, fits).height);
    }
    expect(drawnSize(tester, fits), 23);
  });

  testWidgets('two short actions stand in a column at the accessibility text '
      'sizes', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Title'),
        actions: const [
          GlassAlertCancel(child: Text('No')),
          GlassAlertAction(value: 'OK', child: Text('OK')),
        ],
      ),
    );
    for (final (body, _) in alertText) {
      tester.platformDispatcher.textScaleFactorTestValue = body / 17;
      await tester.settleMotion();
      final no = button(tester, 'No');
      final ok = button(tester, 'OK');
      if (body == 17) {
        expect(no.top, ok.top);
        expect(no.right, lessThan(ok.left));
      } else {
        expect(ok.bottom, lessThan(no.top), reason: 'cancel is last');
        expect(ok.width, no.width);
      }
    }
  });

  testWidgets('buttons grow with the text: 48 point capsules by default, '
      '72 tall with corners of 32 at AX3, 8 apart', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Title'),
        actions: const [
          GlassAlertAction(value: 'One', child: Text('One')),
          GlassAlertAction(value: 'Two', child: Text('Two')),
          GlassAlertAction(value: 'Three', child: Text('Three')),
        ],
      ),
    );
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (size, height, radius) in [
      (14.0, 48.0, 24.0),
      (17.0, 48.0, 24.0),
      (40.0, 72.0, 32.0),
    ]) {
      tester.platformDispatcher.textScaleFactorTestValue = size / 17;
      await tester.settleMotion();
      final rect = button(tester, 'Two');
      expect(rect.width, closeTo(size == 40 ? 334 : 288, 1e-6));
      expect(rect.height, closeTo(height, 1e-6), reason: 'at $size');
      expect(
        tester.getCenter(find.text('Three')).dy - rect.center.dy,
        closeTo(height + 8, 1e-6),
      );
      expect(
        tester.renderObject(
          find
              .ancestor(
                of: find.text('Two'),
                matching: find.byType(CustomPaint),
              )
              .first,
        ),
        paints..rrect(
          rrect: RRect.fromRectAndRadius(
            Offset.zero & rect.size,
            Radius.circular(radius),
          ),
        ),
      );
    }
  });

  testWidgets('onDismissed runs once the alert has gone, after the chosen '
      "action's onPressed, and after a Navigator.pop too", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    final log = <String>[];
    Future<void> show() async {
      unawaited(
        showGlassAlert(
          context: _context(navigator),
          title: const Text('Title'),
          onDismissed: () => log.add('dismissed'),
          actions: [
            GlassAlertCommand(
              child: const Text('OK'),
              onPressed: () => log.add('OK'),
            ),
          ],
        ),
      );
      await tester.settleMotion();
    }

    await show();
    await tester.tap(find.text('OK'));
    await tester.pump();
    expect(log, isEmpty);
    await tester.settleMotion();
    expect(log, ['OK', 'dismissed']);
    await show();
    navigator.currentState!.pop();
    await tester.pump();
    expect(log, ['OK', 'dismissed']);
    await tester.settleMotion();
    expect(log, ['OK', 'dismissed', 'dismissed']);
  });

  testWidgets('the dim behind an alert that shows follows a switch to dark', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Title'),
        actions: const [GlassAlertAction(value: 'OK', child: Text('OK'))],
      ),
    );
    await tester.settleMotion();
    for (final brightness in [Brightness.light, Brightness.dark]) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pump();
      expect(pageDim(tester), GlassColors.dimmingOpacityOf(brightness));
    }
  });

  testWidgets('a message that changes while the alert shows changes in '
      'place, as a widget that listens', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final left = ValueNotifier(3);
    addTearDown(left.dispose);
    await tester.pumpWidget(alertApp(navigator));
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Uploading'),
        message: ValueListenableBuilder<int>(
          valueListenable: left,
          builder: (context, count, _) => Text('$count photos left'),
        ),
        actions: const [GlassAlertAction(value: 'Hide', child: Text('Hide'))],
      ),
    );
    await tester.settleMotion();
    expect(find.text('3 photos left'), findsOneWidget);
    left.value = 1;
    await tester.pump();
    expect(find.text('1 photos left'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the message under a title is secondaryLabel, and label under '
      'Increase Contrast', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Title'),
        message: const Text('Message'),
        actions: const [GlassAlertAction(value: 'OK', child: Text('OK'))],
      ),
    );
    await tester.settleMotion();
    Color? message() => tester
        .renderObject<RenderParagraph>(find.text('Message'))
        .text
        .style!
        .color;
    expect(message(), isSameColorAs(const Color(0x993C3C43)));
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(highContrast: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pump();
    expect(message(), isSameColorAs(const Color(0xFF000000)));
  });

  testWidgets(
    'a touch on the alert around its text field keeps the field focused, '
    'where a desktop drops the focus of a touch outside a field',
    (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(alertApp(navigator));
      final name = TextEditingController();
      addTearDown(name.dispose);
      final ready = ValueNotifier(false);
      addTearDown(ready.dispose);
      unawaited(
        showGlassAlert(
          context: _context(navigator),
          title: const Text('Rename'),
          textFields: [
            GlassAlertTextField(
              controller: name,
              placeholder: 'Name',
              onChanged: (text) => ready.value = text.trim().isNotEmpty,
            ),
          ],
          actions: [
            const GlassAlertCancel(child: Text('Cancel')),
            GlassAlertAction(
              value: 'Save',
              isDefaultAction: true,
              enabledListenable: ready,
              child: const Text('Save'),
            ),
          ],
        ),
      );
      await tester.settleMotion();
      final field = tester.state<EditableTextState>(find.byType(EditableText));
      expect(field.widget.focusNode.hasFocus, isTrue);
      await tester.tap(find.text('Save'));
      await tester.settleMotion();
      await tester.tap(find.text('Rename'));
      await tester.settleMotion();
      expect(field.widget.focusNode.hasFocus, isTrue);
      expect(find.text('Save'), findsOneWidget);
    },
    variant: TargetPlatformVariant.desktop(),
  );

  testWidgets('text fields stand as one group under the message, 290 by 48 '
      'a row with no gap, the first focused, the buttons 20 under the last', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    final name = TextEditingController();
    addTearDown(name.dispose);
    final ready = ValueNotifier(false);
    addTearDown(ready.dispose);
    String? result;
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Sign in'),
        message: const Text('Enter your name and password.'),
        textFields: [
          GlassAlertTextField(
            controller: name,
            placeholder: 'Name',
            onChanged: (text) => ready.value = text.isNotEmpty,
          ),
          const GlassAlertTextField(placeholder: 'Password', obscureText: true),
        ],
        actions: [
          const GlassAlertCancel(child: Text('Cancel')),
          GlassAlertAction(
            value: 'OK',
            isDefaultAction: true,
            enabledListenable: ready,
            child: const Text('OK'),
          ),
        ],
      ).then((value) => result = value),
    );
    await tester.settleMotion();
    final fields = find.byType(RawGlassTextField);
    expect(fields, findsNWidgets(2));
    final first = tester.getRect(fields.at(0));
    final second = tester.getRect(fields.at(1));
    expect(first.size, const Size(290, 48));
    expect(second.top, first.bottom, reason: 'no gap between rows');
    final platter = tester.getRect(
      find.ancestor(of: fields.at(0), matching: find.byType(ListView)),
    );
    expect(first.left - platter.left, 15);
    final button = tester.getRect(find.text('OK'));
    expect(button.center.dy, greaterThan(second.bottom + 20));
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).first)
          .focusNode
          .hasFocus,
      isTrue,
      reason: 'the first field raises the keyboard',
    );

    await tester.tap(find.text('OK'));
    await tester.settleMotion();
    expect(result, isNull, reason: 'OK waits for a name');
    await tester.enterText(find.byType(EditableText).first, 'Ann');
    await tester.pump();
    expect(ready.value, isTrue);
    await tester.tap(find.text('OK'));
    await tester.settleMotion();
    expect(result, 'OK');
    expect(name.text, 'Ann');
  });

  testWidgets('a text field keeps its room around the line that larger text '
      'grows', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final rooms = <double>[];
    for (final scale in [1.0, 40 / 17]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(alertApp(navigator));
      unawaited(
        showGlassAlert<String>(
          context: _context(navigator),
          title: const Text('Sign in'),
          textFields: const [
            GlassAlertTextField(placeholder: 'Name'),
            GlassAlertTextField(placeholder: 'Password'),
          ],
          actions: const [GlassAlertCancel(child: Text('Cancel'))],
        ),
      );
      await tester.settleMotion();
      final field = tester.getRect(find.byType(RawGlassTextField).first);
      final line = tester.getRect(find.byType(EditableText).first);
      expect(line.center.dy, moreOrLessEquals(field.center.dy, epsilon: 0.5));
      rooms.add(field.height - line.height);
      await tester.pumpWidget(const SizedBox());
    }
    // The test font's lines stand a little under the system font's, which the
    // row makes room for.
    expect(rooms.last, inInclusiveRange(rooms.first - 1, rooms.first + 5));
  });

  testWidgets('a tap chooses an action, whose handler runs once the alert '
      'has gone', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    final ran = <String>[];
    String? result;
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Delete draft?'),
        message: const Text('It cannot be undone.'),
        actions: [
          GlassAlertCancel(
            child: const Text('Cancel'),
            onPressed: () => ran.add('cancel'),
          ),
          GlassAlertAction(
            value: 'Delete',
            isDefaultAction: true,
            onPressed: () => ran.add('delete'),
            destructive: true,
            child: const Text('Delete'),
          ),
        ],
      ).then((value) => result = value),
    );
    await tester.settleMotion();
    expect(find.text('Delete draft?'), findsOneWidget);
    final cancel = tester.getCenter(find.text('Cancel'));
    final delete = tester.getCenter(find.text('Delete'));
    expect(cancel.dy, delete.dy, reason: 'two short labels share a row');
    expect(cancel.dx, lessThan(delete.dx), reason: 'cancel goes first');
    await tester.tap(find.text('Delete'));
    await tester.pump();
    expect(ran, isEmpty);
    expect(result, 'Delete', reason: 'it answers as it starts to close');
    await tester.settleMotion();
    expect(ran, ['delete']);
    expect(find.text('Delete draft?'), findsNothing);
  });

  testWidgets('three actions stand in a column with cancel last; Escape '
      'cancels and Return chooses the default action', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    String? result = 'open';
    final actions = [
      const GlassAlertCancel(child: Text('Cancel')),
      const GlassAlertAction(value: 'Keep', child: Text('Keep')),
      const GlassAlertAction(
        value: 'Save',
        isDefaultAction: true,
        child: Text('Save'),
      ),
    ];
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Save changes?'),
        actions: actions,
      ).then((value) => result = value),
    );
    await tester.settleMotion();
    final keep = tester.getCenter(find.text('Keep')).dy;
    final save = tester.getCenter(find.text('Save')).dy;
    final cancel = tester.getCenter(find.text('Cancel')).dy;
    expect(keep, lessThan(save));
    expect(save, lessThan(cancel));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(find.text('Save changes?'), findsNothing);
    expect(result, isNull);

    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Save changes?'),
        actions: actions,
      ).then((value) => result = value),
    );
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.settleMotion();
    expect(result, 'Save');
  });

  testWidgets('a cancel action that is enabled later answers Escape then, and '
      'one that is disabled later stops answering it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    final enabled = ValueNotifier(false);
    addTearDown(enabled.dispose);
    final cancel = GlassAlertCancel(
      enabledListenable: enabled,
      child: const Text('Cancel'),
    );
    String? result = 'open';
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Wait'),
        actions: [
          cancel,
          const GlassAlertAction(value: 'OK', child: Text('OK')),
        ],
      ).then((value) => result = value),
    );
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(find.text('Wait'), findsOneWidget, reason: 'cancel is disabled');

    enabled.value = true;
    await tester.settleMotion();
    enabled.value = false;
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(find.text('Wait'), findsOneWidget, reason: 'disabled again');

    enabled.value = true;
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(find.text('Wait'), findsNothing);
    expect(result, isNull);
  });

  testWidgets('a disabled cancel action that the alert closes without runs '
      'no handler', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    var ran = 0;
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Wait'),
        actions: [
          GlassAlertCancel(
            enabled: false,
            onPressed: () => ran++,
            child: const Text('Cancel'),
          ),
          const GlassAlertAction(value: 'OK', child: Text('OK')),
        ],
      ),
    );
    await tester.settleMotion();
    navigator.currentState!.pop();
    await tester.settleMotion();
    expect(find.text('Wait'), findsNothing);
    expect(ran, 0);
  });

  testWidgets('a finger that slides across the actions, over the default '
      'one, chooses only the one it lifts on', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    final results = <String?>[];
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Save changes?'),
        actions: const [
          GlassAlertAction(value: 'Keep', child: Text('Keep')),
          GlassAlertAction(
            value: 'Save',
            isDefaultAction: true,
            child: Text('Save'),
          ),
          GlassAlertCancel(child: Text('Cancel')),
        ],
      ).then(results.add),
    );
    await tester.settleMotion();
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Keep')),
    );
    await tester.pump(glassPumpStep);
    await gesture.moveTo(tester.getCenter(find.text('Save')));
    await tester.pump(glassPumpStep);
    await gesture.moveTo(tester.getCenter(find.text('Cancel')));
    await tester.pump(glassPumpStep);
    await gesture.up();
    await tester.settleMotion();
    expect(results, [null]);
  });

  testWidgets('a finger held on an action lifts the whole card about its '
      "center, by the press of a surface the card's size", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Delete the draft?'),
        message: const Text('It cannot be restored.'),
        actions: const [
          GlassAlertAction(value: 'OK', child: Text('OK')),
          GlassAlertAction(value: 'Delete', child: Text('Delete')),
          GlassAlertCancel(child: Text('Cancel')),
        ],
      ),
    );
    await tester.settleMotion();
    final card = find.byType(GlassSurface).last;
    final rest = tester.getRect(card);
    expect(rest.width, 320, reason: 'the card');
    final title = tester.getCenter(find.text('Delete the draft?'));
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('OK')),
    );
    // A held finger keeps the card lifted: the wait is counted, past the
    // lift's plateau.
    await tester.pumpMotionFrames(60);
    final lifted = GlassPressMotion(size: rest.size).liftedScale;
    expect(lifted, greaterThan(1));
    final held = tester.getRect(card);
    expect(held.center.dx, moreOrLessEquals(rest.center.dx, epsilon: 1e-3));
    expect(held.center.dy, moreOrLessEquals(rest.center.dy, epsilon: 1e-3));
    expect(held.width, moreOrLessEquals(rest.width * lifted, epsilon: 1e-3));
    expect(held.height, moreOrLessEquals(rest.height * lifted, epsilon: 1e-3));
    expect(
      tester.getCenter(find.text('Delete the draft?')).dy - held.center.dy,
      moreOrLessEquals((title.dy - rest.center.dy) * lifted, epsilon: 1e-3),
      reason: 'the title, far from the finger, lifts with the card',
    );
    await gesture.up();
    await tester.settleMotion();
  });

  testWidgets('a slide onto another button clicks, the touch-down does not', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final haptics = MotionHapticRecorder();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MotionHapticScope(player: haptics, child: alertApp(navigator)),
    );
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Pick'),
        actions: const [
          GlassAlertAction(value: 'One', child: Text('One')),
          GlassAlertAction(value: 'Two', child: Text('Two')),
          GlassAlertAction(value: 'Three', child: Text('Three')),
        ],
      ),
    );
    await tester.settleMotion();
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('One')),
    );
    await tester.pump(glassPumpStep);
    expect(haptics.played, isEmpty);
    await gesture.moveTo(tester.getCenter(find.text('Two')));
    await tester.pump(glassPumpStep);
    expect(haptics.played, [MotionHaptic.selection]);
    await gesture.up();
    await tester.settleMotion();
  });

  testWidgets('a finger lifted over no button chooses nothing', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    var done = false;
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Pick'),
        actions: const [
          GlassAlertAction(value: 'One', child: Text('One')),
          GlassAlertAction(value: 'Two', child: Text('Two')),
        ],
      ).then((_) => done = true),
    );
    await tester.settleMotion();
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('One')),
    );
    await tester.pump(glassPumpStep);
    await gesture.moveTo(tester.getCenter(find.text('Pick')));
    await tester.pump(glassPumpStep);
    await gesture.up();
    await tester.settleMotion();
    expect(done, isFalse);
    expect(find.text('Pick'), findsOneWidget);
  });

  testWidgets('a finger put down on the title slides onto no button; one '
      'that left a button over the title chooses the button it comes back '
      'onto', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    Future<String?> slide(List<String> path) async {
      String? chosen;
      var done = false;
      unawaited(
        showGlassAlert(
          context: _context(navigator),
          title: const Text('Pick'),
          actions: const [
            GlassAlertAction(value: 'One', child: Text('One')),
            GlassAlertAction(value: 'Two', child: Text('Two')),
          ],
        ).then((value) {
          chosen = value;
          done = true;
        }),
      );
      await tester.settleMotion();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text(path.first)),
      );
      await tester.pump(glassPumpStep);
      for (final title in path.skip(1)) {
        await gesture.moveTo(tester.getCenter(find.text(title)));
        await tester.pump(glassPumpStep);
      }
      await gesture.up();
      await tester.settleMotion();
      if (!done) {
        Navigator.of(_context(navigator)).pop();
        await tester.settleMotion();
      }
      return chosen;
    }

    expect(await slide(['Pick', 'Two']), isNull);
    expect(await slide(['One', 'Pick', 'Two']), 'Two');
  });

  testWidgets('a finger that scrolls a long alert chooses nothing', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    var done = false;
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Pick'),
        message: Text('A long message. ' * 120),
        actions: const [
          GlassAlertAction(value: 'One', child: Text('One')),
          GlassAlertAction(value: 'Two', child: Text('Two')),
        ],
      ).then((_) => done = true),
    );
    await tester.settleMotion();
    final start = tester.getCenter(find.text('Pick'));
    final gesture = await tester.startGesture(start);
    await tester.pump(glassPumpStep);
    for (var i = 1; i <= 10; i++) {
      await gesture.moveTo(start + Offset(0, -12.0 * i));
      await tester.pump(glassPumpStep);
    }
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scroll.position.pixels, greaterThan(0));
    await gesture.moveTo(tester.getCenter(find.text('One')));
    await tester.pump(glassPumpStep);
    await gesture.up();
    await tester.settleMotion();
    expect(done, isFalse);
  });

  testWidgets('a finger that stops the gliding buttons of an alert chooses '
      'none of them; the next tap does', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    int? chosen;
    unawaited(
      showGlassAlert<int>(
        context: _context(navigator),
        title: const Text('Pick'),
        actions: [
          for (var i = 0; i < 30; i++)
            GlassAlertAction(value: i, child: Text('Button $i')),
        ],
      ).then((value) => chosen = value),
    );
    await tester.settleMotion();
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    await tester.fling(find.text('Button 6'), const Offset(0, -150), 1200);
    await tester.pump(glassPumpStep);
    for (var i = 0; i < 6; i++) {
      await tester.pump(glassPumpStep);
    }
    expect(scroll.position.isScrollingNotifier.value, isTrue);
    const at = Offset(201, 437);
    await tester.tapAt(at);
    final stopped = scroll.position.pixels;
    await tester.settleMotion();
    expect(scroll.position.pixels, stopped);
    expect(find.text('Pick'), findsOneWidget);

    await tester.tapAt(at);
    await tester.settleMotion();
    expect(chosen, isNotNull);
  });

  for (final sheet in [false, true]) {
    final kind = sheet ? 'action sheet' : 'alert';
    testWidgets(
      'a finger holds a button of an $kind and chooses it as it lifts, while '
      'a second one drags the buttons',
      (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(alertApp(navigator));
        int? chosen;
        final held = WidgetStatesController();
        addTearDown(held.dispose);
        const title = Text('Pick');
        final actions = [
          for (var i = 0; i < 30; i++)
            GlassAlertAction(
              value: i,
              statesController: i == 4 ? held : null,
              child: Text('Button $i'),
            ),
        ];
        final context = _context(navigator);
        unawaited(
          (sheet
                  ? showGlassActionSheet<int>(
                      context: context,
                      title: title,
                      actions: actions,
                    )
                  : showGlassAlert<int>(
                      context: context,
                      title: title,
                      actions: actions,
                    ))
              .then((value) => chosen = value),
        );
        await tester.settleMotion();
        final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
        final first = await tester.startGesture(
          tester.getCenter(find.text('Button 4')),
        );
        await tester.pump(glassPumpStep);
        final second = await tester.startGesture(
          tester.getCenter(find.text('Button 8')),
        );
        for (var i = 0; i < 20; i++) {
          await second.moveBy(const Offset(0, -10));
          await tester.pump(glassPumpStep);
        }
        expect(scroll.position.pixels, 0);
        expect(held.value, contains(WidgetState.pressed));
        await second.up();
        await tester.pump(glassPumpStep);
        expect(held.value, contains(WidgetState.pressed));
        await first.up();
        await tester.settleMotion();
        expect(chosen, 4);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }

  testWidgets('a tap outside an alert does nothing; outside an action sheet '
      'it cancels', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Stay'),
        actions: const [GlassAlertAction(value: 'OK', child: Text('OK'))],
      ),
    );
    await tester.settleMotion();
    await tester.tapAt(const Offset(20, 60));
    await tester.settleMotion();
    expect(find.text('Stay'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.settleMotion();

    String? result = 'open';
    unawaited(
      showGlassActionSheet(
        context: _context(navigator),
        title: const Text('Share'),
        actions: const [
          GlassAlertCancel(child: Text('Cancel')),
          GlassAlertAction(value: 'Copy', child: Text('Copy')),
          GlassAlertAction(value: 'Mail', child: Text('Mail')),
        ],
      ).then((value) => result = value),
    );
    await tester.settleMotion();
    expect(
      tester.getCenter(find.text('Cancel')).dy,
      greaterThan(tester.getCenter(find.text('Mail')).dy),
    );
    await tester.tapAt(const Offset(20, 60));
    await tester.settleMotion();
    expect(result, isNull);
    expect(find.text('Share'), findsNothing);
  });

  testWidgets('the alert is 320 points wide and dims the page while shown', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Wide'),
        actions: const [GlassAlertAction(value: 'OK', child: Text('OK'))],
      ),
    );
    await tester.settleMotion();
    final glass = tester.widget<GlassSurface>(find.byType(GlassSurface).last);
    final card = tester.getRect(find.byType(GlassSurface).last);
    expect(card.width, 320);
    expect(card.center.dx, 201);
    expect(
      glass.frame!.value.shape,
      const LiquidRoundedSuperellipse(radius: 34),
      reason: 'the platter has the alert corners, not a capsule',
    );
  });

  testWidgets('an alert too tall for the screen stops 27 points inside the '
      'safe area at both ends', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Long'),
        message: Text(List.filled(400, 'word').join(' ')),
        actions: const [GlassAlertAction(value: 'OK', child: Text('OK'))],
      ),
    );
    await tester.settleMotion();
    final card = tester.getRect(find.byType(GlassSurface).last);
    expect(card.top, moreOrLessEquals(62 + 27, epsilon: 0.5));
    expect(card.bottom, moreOrLessEquals(874 - 34 - 27, epsilon: 0.5));
  });

  testWidgets('a preferred destructive action keeps its red, in semibold', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Delete?'),
        actions: const [
          GlassAlertCancel(child: Text('Cancel')),
          GlassAlertAction(
            value: 'Delete',
            isDefaultAction: true,
            destructive: true,
            child: Text('Delete'),
          ),
        ],
      ),
    );
    await tester.settleMotion();
    final style = tester
        .renderObject<RenderParagraph>(find.text('Delete'))
        .text
        .style!;
    expect(style.color!.toARGB32(), 0xFFFF383C);
    expect(style.fontWeight, FontWeight.w600);
  });

  testWidgets("the page's tint turns grey under an alert and comes back as "
      'it goes; the alert keeps its own', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: Builder(
          builder: (context) => Center(
            child: Text(
              'Tinted',
              style: TextStyle(color: GlassTheme.tintOf(context)),
            ),
          ),
        ),
      ),
    );
    Color tinted() => tester
        .renderObject<RenderParagraph>(find.text('Tinted'))
        .text
        .style!
        .color!;
    final blue = tinted();
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Grey'),
        actions: const [
          GlassAlertAction(
            value: 'OK',
            isDefaultAction: true,
            child: Text('OK'),
          ),
        ],
      ),
    );
    await tester.settleMotion();
    final grey = tinted();
    expect(grey.a, moreOrLessEquals(0.8 * blue.a));
    expect(grey.r, moreOrLessEquals(grey.g));
    expect(grey.g, moreOrLessEquals(grey.b));
    expect(grey.r, moreOrLessEquals(0.53, epsilon: 0.01));
    final ok = tester.renderObject<RenderParagraph>(find.text('OK'));
    expect(ok.text.style!.color!.toARGB32(), 0xFFFFFFFF);
    navigator.currentState!.pop();
    await tester.settleMotion();
    expect(tinted(), blue);
  });

  testWidgets('an alert whose content scrolls shades its bottom 2 points '
      'while content is left below, and not at the end', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Long'),
        message: Text(List.filled(400, 'word').join(' ')),
        actions: const [GlassAlertAction(value: 'OK', child: Text('OK'))],
      ),
    );
    await tester.settleMotion();
    final edge = find.byWidgetPredicate(
      (widget) =>
          widget is CustomPaint &&
          widget.painter.runtimeType.toString() == '_ScrollEdge',
    );
    expect(tester.getSize(edge).height, 2);
    expect(tester.renderObject(edge), paints..rect());
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    scroll.position.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    expect(tester.renderObject(edge), isNot(paints..rect()));
  });

  testWidgets('the dim is black at 0.2 in light mode and 0.48 in dark', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    for (final (brightness, opacity) in [
      (Brightness.light, 0.2),
      (Brightness.dark, 0.48),
    ]) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(alertApp(navigator));
      unawaited(
        showGlassAlert(
          context: _context(navigator),
          title: const Text('Dim'),
          actions: const [GlassAlertAction(value: 'OK', child: Text('OK'))],
        ),
      );
      await tester.settleMotion();
      expect(pageDim(tester), moreOrLessEquals(opacity, epsilon: 1e-3));
      navigator.currentState!.pop();
      await tester.settleMotion();
    }
  });

  testWidgets('a style colors the title, the actions and their capsules', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Title'),
        actions: const [
          GlassAlertCancel(child: Text('Cancel')),
          GlassAlertAction(
            value: 'OK',
            isDefaultAction: true,
            child: Text('OK'),
          ),
        ],
        style: const GlassAlertStyle(
          titleTextStyle: TextStyle(color: Color(0xFF00AA00)),
          actionColor: Color(0xFFAA0000),
          defaultActionFillColor: Color(0xFF0000AA),
        ),
      ),
    );
    await tester.settleMotion();
    Color? color(String text) => DefaultTextStyle.of(
      tester.element(find.text(text)),
    ).style.color;
    expect(color('Title'), const Color(0xFF00AA00));
    expect(color('Cancel'), const Color(0xFFAA0000));
    expect(
      find
          .ancestor(of: find.text('OK'), matching: find.byType(CustomPaint))
          .first,
      paints..rrect(color: const Color(0xFF0000AA)),
    );
  });

  testWidgets("an action's focus node and states controller are the app's: "
      'the node takes the focus, the states show pressed, hovered, focused '
      'and disabled', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(alertApp(navigator));
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final states = WidgetStatesController({WidgetState.error});
    addTearDown(states.dispose);
    final off = WidgetStatesController();
    addTearDown(off.dispose);
    unawaited(
      showGlassAlert(
        context: _context(navigator),
        title: const Text('Title'),
        actions: [
          GlassAlertAction(
            value: 'Keep',
            focusNode: focus,
            statesController: states,
            child: const Text('Keep'),
          ),
          GlassAlertAction(
            value: 'Off',
            enabled: false,
            statesController: off,
            child: const Text('Off'),
          ),
          const GlassAlertCancel(child: Text('Cancel')),
        ],
      ),
    );
    await tester.settleMotion();
    expect(states.value, {WidgetState.error});
    expect(off.value, {WidgetState.disabled});

    final finger = await tester.startGesture(
      tester.getCenter(find.text('Keep')),
    );
    await tester.pump();
    expect(states.value, {WidgetState.error, WidgetState.pressed});
    await finger.cancel();
    await tester.pump();
    expect(states.value, {WidgetState.error});

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('Keep')));
    await tester.pump();
    expect(states.value, contains(WidgetState.hovered));
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(states.value, isNot(contains(WidgetState.hovered)));

    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(states.value, {WidgetState.error, WidgetState.focused});
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(focus.hasFocus, isFalse);
    expect(states.value, {WidgetState.error});
  });

  testWidgets('an action whose app disposes the states controller it swaps '
      'out, in the same setState, goes on with the new one', (tester) async {
    var current = WidgetStatesController();
    addTearDown(() => current.dispose());
    late StateSetter swap;
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: SizedBox(
            width: 270,
            child: StatefulBuilder(
              builder: (context, setState) {
                swap = setState;
                return GlassAlertActions(
                  onChosen: (_) {},
                  actions: [
                    GlassAlertAction(
                      value: 'Keep',
                      statesController: current,
                      child: const Text('Keep'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('Keep')));
    await tester.pump();
    expect(current.value, {WidgetState.hovered});

    swap(() {
      current.dispose();
      current = WidgetStatesController();
    });
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(current.value, {WidgetState.hovered});
  });

  testWidgets('an action taken away with its page under a finger ends its '
      'press on the states controller, for what outlives the page and rebuilds '
      'on it; one its app disposed with the page is left alone', (
    tester,
  ) async {
    for (final disposes in [false, true]) {
      final states = WidgetStatesController({WidgetState.error});
      Widget app(Widget page) => GlassTestApp(
        home: Column(
          children: [
            if (!disposes)
              ListenableBuilder(
                listenable: states,
                builder: (_, _) => Text('${states.value}'),
              ),
            page,
          ],
        ),
      );
      await tester.pumpWidget(
        app(
          _Disposing(
            onDispose: disposes ? states.dispose : () {},
            child: GlassAlertActions(
              onChosen: (_) {},
              actions: [
                GlassAlertAction(
                  value: 'Keep',
                  statesController: states,
                  child: const Text('Keep'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Keep')),
      );
      await tester.pump();
      expect(states.value, {WidgetState.error, WidgetState.pressed});

      await tester.pumpWidget(app(const SizedBox()));
      expect(tester.takeException(), isNull, reason: 'disposes $disposes');
      if (!disposes) {
        expect(states.value, {WidgetState.error});
        await tester.pump();
        expect(find.text('${states.value}'), findsOneWidget);
      }
      await finger.up();
      await tester.pumpWidget(const SizedBox());
      if (!disposes) states.dispose();
    }
  });

  testWidgets('actions one of which goes from under the finger that holds it '
      'take the next touch', (tester) async {
    final chosen = <String?>[];
    Widget actions(List<String> values) => GlassTestApp(
      home: Center(
        child: SizedBox(
          width: 270,
          child: GlassAlertActions(
            onChosen: (action) => chosen.add(action.value),
            actions: [
              for (final value in values)
                GlassAlertAction(value: value, child: Text(value)),
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(actions(['Keep', 'Move', 'Copy']));
    await tester.settleMotion();
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Copy')),
    );
    await tester.pump();
    await tester.pumpWidget(actions(['Keep', 'Move']));
    await tester.settleMotion();
    await finger.moveTo(const Offset(5, 5));
    await finger.up();
    await tester.settleMotion();
    expect(chosen, isEmpty);

    await tester.tap(find.text('Keep'), pointer: 50);
    await tester.settleMotion();
    expect(chosen, ['Keep']);
  });

  testWidgets('an action that swaps its states controller shows its states '
      'on the new one and leaves the old one as it was; a swapped '
      'focus node takes the focus', (tester) async {
    final first = WidgetStatesController({WidgetState.selected});
    addTearDown(first.dispose);
    final second = WidgetStatesController();
    addTearDown(second.dispose);
    final firstFocus = FocusNode();
    addTearDown(firstFocus.dispose);
    final secondFocus = FocusNode();
    addTearDown(secondFocus.dispose);
    late StateSetter swap;
    var swapped = false;
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: SizedBox(
            width: 270,
            child: StatefulBuilder(
              builder: (context, setState) {
                swap = setState;
                return GlassAlertActions(
                  onChosen: (_) {},
                  actions: [
                    GlassAlertAction(
                      value: 'Keep',
                      statesController: swapped ? second : first,
                      focusNode: swapped ? secondFocus : firstFocus,
                      child: const Text('Keep'),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('Keep')));
    await tester.pump();
    expect(first.value, {WidgetState.selected, WidgetState.hovered});
    expect(second.value, isEmpty);

    swap(() => swapped = true);
    await tester.pump();
    expect(first.value, {WidgetState.selected, WidgetState.hovered});
    expect(second.value, {WidgetState.hovered});
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(first.value, {WidgetState.selected, WidgetState.hovered});
    expect(second.value, isEmpty);

    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    secondFocus.requestFocus();
    await tester.pump();
    expect(secondFocus.hasPrimaryFocus, isTrue);
    expect(second.value, {WidgetState.focused});
    expect(firstFocus.hasFocus, isFalse);
  });

  group('the actions of an alert past the edge of its card', () {
    Future<List<String>> open(WidgetTester tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      final chosen = <String>[];
      await tester.pumpWidget(alertApp(navigator));
      unawaited(
        showGlassAlert(
          context: _context(navigator),
          title: const Text('Terms'),
          message: Text('A long message. ' * 120),
          actions: [
            for (final name in ['One', 'Two', 'Three'])
              GlassAlertCommand(
                onPressed: () => chosen.add(name),
                child: Text(name),
              ),
          ],
        ),
      );
      await tester.settleMotion();
      return chosen;
    }

    double scrolled(WidgetTester tester) =>
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;

    testWidgets('take the focus of the keys, which scrolls to them', (
      tester,
    ) async {
      final chosen = await open(tester);
      expect(scrolled(tester), 0);
      final card = tester.getRect(find.byType(GlassAlert));
      expect(tester.getRect(find.text('One')).top, greaterThan(card.bottom));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(tester.getRect(find.text('One')).bottom, lessThan(card.bottom));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(tester.getRect(find.text('Three')).bottom, lessThan(card.bottom));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.settleMotion();
      expect(chosen, ['Three']);
    });

    testWidgets('take a tap where a jump of the scroll has brought them', (
      tester,
    ) async {
      final chosen = await open(tester);
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      // A second jump, whose hit areas the first one's frame has settled.
      scroll.position.jumpTo(scroll.position.maxScrollExtent - 60);
      await tester.pump();
      final card = tester.getRect(find.byType(GlassAlert));
      final two = tester.getRect(find.text('Two'));
      expect(two.bottom, lessThan(card.bottom));
      await tester.tapAt(two.center);
      await tester.settleMotion();
      expect(chosen, ['Two']);
    });

    testWidgets('are read as hidden, and a screen reader that comes to one '
        'scrolls to it', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester);
      final three = find.semantics.byLabel('Three');
      expect(three, findsOne);
      expect(three.evaluate().single.flagsCollection.isHidden, isTrue);
      tester.semantics.performAction(
        three,
        SemanticsAction.showOnScreen,
        checkForAction: false,
      );
      await tester.pump();
      final card = tester.getRect(find.byType(GlassAlert));
      expect(tester.getRect(find.text('Three')).bottom, lessThan(card.bottom));
      expect(
        find.semantics
            .byLabel('Three')
            .evaluate()
            .single
            .flagsCollection
            .isHidden,
        isFalse,
      );
      semantics.dispose();
    });
  });
}

/// A page's state, which lets go of what it owns before [child] goes, as a
/// page under an alert does.
class const _Disposing({
  required final VoidCallback onDispose,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_Disposing> createState() => _DisposingState();
}

class _DisposingState() extends State<_Disposing> {
  @override
  void deactivate() {
    super.deactivate();
    widget.onDispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

final class const _Dutch() extends DefaultGlassLocalizations {
  @override
  String get cancelButtonLabel => 'Annuleer';
}

class const _DutchDelegate() extends LocalizationsDelegate<GlassLocalizations> {
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<GlassLocalizations> load(Locale locale) =>
      SynchronousFuture(const _Dutch());

  @override
  bool shouldReload(_DutchDelegate old) => false;
}
