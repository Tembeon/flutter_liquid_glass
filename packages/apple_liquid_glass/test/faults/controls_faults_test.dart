import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/widgets.dart' show InputRegion;
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../conformance/harness.dart' show Held;
import 'harness.dart';

Future<void> _press(
  WidgetTester tester,
  Offset at, {
  int frames = 6,
  Offset by = Offset.zero,
  int steps = 6,
}) async {
  final finger = await tester.startGesture(at);
  await tester.pumpMotionFrames(frames);
  for (var i = 0; i < steps && by != Offset.zero; i++) {
    await finger.moveBy(by / steps.toDouble());
    await tester.pumpMotionFrames(1);
  }
  await finger.up();
}

/// Two controls whose app keeps their value, and which tell the start and the
/// end of a change too.
Widget _value(
  AppCalls app,
  Widget Function(double value, ValueChanged<double> set) build,
) => Held<double>(
  probe: app,
  initial: 5,
  builder: (context, value, set) => build(value, set),
);

void main() {
  testFaults(
    Subject(
      'A slider with a start and an end',
      build: (app) => SizedBox(
        width: 300,
        child: _value(
          app,
          (value, set) => GlassSlider(
            value: value,
            max: 10,
            onChanged: set,
            onChangeStart: (_) => app.add('start'),
            onChangeEnd: (_) => app.add('end'),
          ),
        ),
      ),
      uses: {
        'a drag': (tester) => _press(
          tester,
          tester.getCenter(find.byType(GlassSlider)),
          by: const Offset(10, 0),
          steps: 2,
        ),
        'an arrow': (tester) async {
          Focus.of(
            tester.element(
              find
                  .descendant(
                    of: find.byType(GlassSlider),
                    matching: find.bySubtype<Widget>(),
                  )
                  .last,
            ),
          ).requestFocus();
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        },
      },
    ),
  );

  testFaults(
    Subject(
      'A stepper with a start and an end',
      build: (app) => _value(
        app,
        (value, set) => GlassStepper(
          value: value,
          max: 100,
          onChanged: set,
          onChangeStart: (_) => app.add('start'),
          onChangeEnd: (_) => app.add('end'),
        ),
      ),
      uses: {
        'a tap': (tester) => _press(
          tester,
          tester.getCenter(find.byType(GlassStepper)) + const Offset(20, 0),
        ),
        'a hold': (tester) => _press(
          tester,
          tester.getCenter(find.byType(GlassStepper)) + const Offset(20, 0),
          frames: 60,
        ),
      },
    ),
  );

  testFaults(
    Subject(
      'A button that repeats',
      build: (app) => GlassButton(
        autorepeat: true,
        onPressed: () => app.add('pressed'),
        child: const Text('More'),
      ),
      uses: {
        'a hold': (tester) =>
            _press(tester, tester.getCenter(find.text('More')), frames: 60),
      },
    ),
  );

  testFaults(
    Subject(
      'A row with a press and a long press',
      build: (app) => GlassListRow(
        title: const Text('Row'),
        onPressed: () => app.add('pressed'),
        onLongPress: () => app.add('held'),
      ),
      uses: {
        'a tap': (tester) => _press(tester, tester.getCenter(find.text('Row'))),
        'a hold': (tester) =>
            _press(tester, tester.getCenter(find.text('Row')), frames: 60),
      },
    ),
  );

  testFaults(
    Subject(
      'A swipe action that asks first',
      stops: const {'confirm'},
      build: (app) => GlassSwipeActions(
        trailing: [
          GlassSwipeAction(
            title: 'Flag',
            onPressed: () => app.add('Flag'),
          ),
          GlassSwipeAction(
            title: 'More',
            confirm: () async => await app.answer('confirm', true),
            onPressed: () => app.add('More'),
          ),
        ],
        child: const GlassListRow(title: Text('Message')),
      ),
      uses: {
        'a tap on it': (tester) async {
          await _press(
            tester,
            tester.getCenter(find.text('Message')) + const Offset(150, 0),
            by: const Offset(-160, 0),
          );
          await tester.pumpMotionFrames(60);
          await tester.tapAt(tester.getCenter(find.text('More')));
        },
      },
    ),
  );

  testFaults(
    Subject(
      'A refresh',
      stops: const {'refresh'},
      build: (app) => CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          GlassSliverRefreshControl(
            onRefresh: () async {
              app.add('refresh');
              await Future<void>.delayed(const Duration(milliseconds: 300));
              app.add('refreshed');
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 300)),
        ],
      ),
      uses: {
        'a pull': (tester) async {
          final finger = await tester.startGesture(const Offset(201, 150));
          for (var i = 0; i < 32; i++) {
            await finger.moveBy(const Offset(0, 20));
            await tester.pumpMotionFrames(1);
          }
          await finger.up();
          await tester.pumpMotionFrames(40);
        },
      },
    ),
  );

  testFaults(
    Subject(
      'A list in editing',
      build: (app) => Held<List<int>>(
        probe: app,
        initial: const [1, 2, 3],
        builder: (context, ids, set) => GlassListEditing(
          editing: true,
          child: CustomScrollView(
            slivers: [
              GlassSliverListSection(
                ids: ids,
                itemCount: ids.length,
                onReorderItem: (from, to) => set(
                  [...ids]
                    ..removeAt(from)
                    ..insert(to, ids[from]),
                ),
                itemBuilder: (context, i) => GlassListRow(
                  title: Text('Row ${ids[i]}'),
                  accessories: const [GlassListAccessory.reorder()],
                ),
              ),
            ],
          ),
        ),
      ),
      uses: {
        'a drag of a row': (tester) => _press(
          tester,
          tester.getCenter(find.byType(RawGlassReorderHandle).first),
          by: const Offset(0, 60),
        ),
      },
    ),
  );

  for (final (name, field) in <(String, Widget Function(AppCalls app))>[
    (
      'GlassTextField',
      (app) => GlassTextField(
        onChanged: (_) => app.add('changed'),
        onSubmitted: (_) => app.add('submitted'),
        onTap: () => app.add('tapped'),
      ),
    ),
    (
      'GlassSearchField',
      (app) => GlassSearchField(
        onChanged: (_) => app.add('changed'),
        onSubmitted: (_) => app.add('submitted'),
        onTap: () => app.add('tapped'),
      ),
    ),
  ]) {
    testFaults(
      Subject(
        name,
        build: (app) => SizedBox(width: 340, child: field(app)),
        uses: {
          'typing and sending': (tester) async {
            await tester.tapAt(tester.getCenter(find.byType(EditableText)));
            await tester.pumpMotionFrames(30);
            // Gone with what the tap told the app.
            if (find.byType(EditableText).evaluate().isEmpty) return;
            final text = tester
                .state<EditableTextState>(find.byType(EditableText))
                .textEditingValue
                .text;
            tester.testTextInput.updateEditingValue(
              TextEditingValue(
                text: '${text}a',
                selection: TextSelection.collapsed(offset: text.length + 1),
              ),
            );
            await tester.pump();
            await tester.testTextInput.receiveAction(TextInputAction.done);
            await tester.pump();
            FocusManager.instance.primaryFocus?.unfocus();
          },
          if (name == 'GlassSearchField')
            'a tap on its clear button': (tester) async {
              await tester.enterText(find.byType(EditableText), 'glass');
              await tester.pumpMotionFrames(40);
              final button = find.byWidgetPredicate(
                (w) => w is InputRegion && w.semantics?.label == 'Clear text',
              );
              if (button.evaluate().isEmpty) return;
              await tester.tapAt(tester.getCenter(button));
              await tester.pumpMotionFrames(10);
              FocusManager.instance.primaryFocus?.unfocus();
            },
        },
      ),
    );
  }

  testFaults(
    Subject(
      'A calendar that says what it shows',
      build: (app) => Held<DateTime>(
        probe: app,
        initial: DateTime(2026, 10, 3),
        builder: (context, value, set) => GlassDatePicker(
          value: value,
          today: DateTime(2026, 10, 3),
          onChanged: set,
          onDisplayedMonthChanged: (month) => app.add('month'),
        ),
      ),
      uses: {
        'a turn of the month': (tester) => _press(
          tester,
          tester.getCenter(find.text('15')),
          by: const Offset(-260, 0),
        ),
      },
    ),
  );

  testFaults(
    Subject(
      'Pages with a control',
      build: (app) => SizedBox(
        height: 400,
        child: GlassPageView(
          onPageChanged: (_) => app.add('page'),
          children: const [
            SizedBox.expand(),
            SizedBox.expand(),
            SizedBox.expand(),
            SizedBox.expand(),
          ],
        ),
      ),
      uses: {
        'a swipe': (tester) => _press(
          tester,
          const Offset(300, 400),
          by: const Offset(-250, 0),
        ),
      },
    ),
  );

  testFaults(
    Subject(
      'A section index over sections',
      build: (app) => GlassSectionIndex(
        titles: const ['A', 'B', 'C', 'D', 'E'],
        onSelected: (_) => app.add('selected'),
        sectionForTitle: (index) => app.answer('section', index),
        child: const SizedBox(width: 200, height: 160),
      ),
      uses: {
        'a drag': (tester) => _press(
          tester,
          tester.getCenter(find.byType(InputRegion).last),
          by: const Offset(0, 30),
        ),
      },
    ),
  );
}
