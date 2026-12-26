import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/assistant.dart';

void main() {
  setUp(MotionClock.debugReset);

  late StreamController<String> answer;

  Future<void> ask(WidgetTester tester) async {
    answer = StreamController();
    addTearDown(answer.close);
    await tester.pumpWidget(
      GlassTestApp(
        home: AssistantPage(ask: (_) => answer.stream, ideas: const ['Why?']),
      ),
    );
    await tester.tap(find.text('Why?'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  double after(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position
      .extentAfter;

  testWidgets('is read out once, when it is whole', (tester) async {
    await ask(tester);
    answer.add('Dry ');
    await tester.pump();
    await tester.settleMotion();
    expect(find.bySemanticsLabel('Answering'), findsOneWidget);

    answer.add('air.');
    await tester.pump();
    await tester.runAsync(answer.close);
    await tester.pump();
    await tester.settleMotion();
    expect(find.bySemanticsLabel('Dry air.'), findsOneWidget);
  });

  testWidgets('Stop ends it', (tester) async {
    await ask(tester);
    expect(answer.hasListener, isTrue);
    await tester.tap(find.bySemanticsLabel('Stop'));
    await tester.pump();
    await tester.settleMotion();
    expect(answer.hasListener, isFalse);
    expect(find.bySemanticsLabel('Stop'), findsNothing);
  });

  testWidgets('Stop before the first word is read out', (tester) async {
    await ask(tester);
    await tester.tap(find.bySemanticsLabel('Stop'));
    await tester.settleMotion();
    expect(find.bySemanticsLabel('Stopped'), findsOneWidget);
  });

  testWidgets('Stop takes the keyboard', (tester) async {
    await ask(tester);
    for (var i = 0; i < 3 && answer.hasListener; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
    }
    expect(answer.hasListener, isFalse);
    await tester.settleMotion();
  });

  testWidgets('the page follows until it is scrolled away', (tester) async {
    await ask(tester);
    Future<void> grow() async {
      answer.add('A line of the answer.\n' * 30);
      await tester.pump();
      await tester.pump();
      await tester.settleMotion();
    }

    await grow();
    await grow();
    expect(after(tester), 0);
    expect(find.bySemanticsLabel('To the end'), findsNothing);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
    await tester.pump();
    await tester.settleMotion();
    final offset = after(tester);
    expect(offset, greaterThan(200));
    await grow();
    expect(after(tester), greaterThan(offset + 200));

    await tester.tap(find.bySemanticsLabel('To the end'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.settleMotion();
    expect(after(tester), 0);
  });
}
