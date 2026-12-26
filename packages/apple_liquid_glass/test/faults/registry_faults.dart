import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../conformance/harness.dart';
import '../conformance/registry.dart';
import 'harness.dart';

/// Holds every control and presentation of the conformance registry whose
/// place in it is [part] of [of] to [testFaults], by touch, keys and
/// accessibility.
void testRegistryFaults(int part, {required int of}) {
  final entries = [
    for (final entry in registry)
      if (!entry.id.startsWith('reference.') && entry.kind != Kind.display)
        entry,
  ];
  for (var i = part; i < entries.length; i += of) {
    final uses = {..._usesOf(entries[i])}
      ..removeWhere((how, _) => _none[entries[i].id]?.contains(how) ?? false);
    if (uses.isNotEmpty) testFaults(_subjectOf(entries[i], uses));
  }
}

/// The uses of a kind an entry has nothing to say to, by the entry's name.
const _none = <String, Set<String>>{
  // A drag across a stepper presses the half it lifts on or none.
  'GlassStepper': {'a drag'},
  'RawGlassStepper': {'a drag'},
  // A drag down a sidebar scrolls it, and an arrow moves the focus alone.
  'GlassTabSidebar': {'a drag', 'an arrow'},
  'GlassTabSidebar.action': {'a drag', 'an arrow'},
  'GlassTabSidebar.rowBuilder': {'a drag', 'an arrow'},
  // The first use takes the back button away; its controller is the one the
  // sidebar button's entries tell.
  'GlassSplitView.stacked': {'a tap', 'Space', 'a screen reader'},
  // The first use takes the button away: controls_faults_test uses it.
  'GlassSearchField.clear': {'a tap', 'Space', 'a screen reader'},
};

typedef _Uses = Map<String, Future<void> Function(WidgetTester tester)>;

Subject _subjectOf(Entry entry, _Uses uses) => Subject(
  entry.id,
  glassRoutes: entry.glassRoutes,
  build: (app) => KeyedSubtree(
    key: subjectKey,
    child: SizedBox(
      width: entry.width,
      height: entry.height,
      child: entry.build(app, enabled: true),
    ),
  ),
  uses: uses,
);

_Uses _usesOf(Entry entry) {
  final part = switch (entry.kind) {
    Kind.grid => find.text('15'),
    _ => entry.part ?? subject,
  };
  Offset at(WidgetTester tester) => tester.getCenter(part.first);
  Future<void> drag(WidgetTester tester, Offset step) async {
    final finger = await tester.startGesture(at(tester));
    await tester.pumpMotionFrames(12);
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(step);
      await tester.pumpMotionFrames(1);
    }
    await finger.up();
  }

  Future<void> act(WidgetTester tester, SemanticsAction action) async {
    final middle = at(tester);
    final node = semanticsNodes(tester).lastWhere(
      (node) =>
          node.getSemanticsData().hasAction(action) &&
          globalRect(tester, node).contains(middle),
    );
    node.owner!.performAction(node.id, action);
    await tester.pumpMotionFrames(2);
  }

  Future<void> key(WidgetTester tester, LogicalKeyboardKey key) async {
    final target = entry.kind == Kind.selection ? subject : part;
    Future<bool> tabTo(bool Function(FocusNode node) found) async {
      for (var i = 0; i < 12; i++) {
        final node = FocusManager.instance.primaryFocus;
        if (node != null && node is! FocusScopeNode && found(node)) return true;
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      return false;
    }

    // A node inside the part, or the one around it.
    if (!await tabTo((node) => isInside(node.context, target))) {
      final around = Focus.maybeOf(target.evaluate().first);
      await tabTo((node) => node == around);
    }
    await tester.sendKeyEvent(key);
    await tester.pumpMotionFrames(2);
  }

  return switch (entry.kind) {
    Kind.pressable || Kind.toggle || Kind.grid => {
      'a tap': (tester) => tester.tapAt(at(tester)),
      'Space': (tester) => key(tester, LogicalKeyboardKey.space),
      'a screen reader': (tester) => act(tester, SemanticsAction.tap),
    },
    Kind.value => {
      'a drag': (tester) => drag(
        tester,
        entry.wheel || entry.arrowAxis == Axis.vertical
            ? const Offset(0, 9)
            : const Offset(9, 0),
      ),
      'an arrow': (tester) => key(
        tester,
        entry.wheel || entry.arrowAxis == Axis.vertical
            ? LogicalKeyboardKey.arrowDown
            : LogicalKeyboardKey.arrowRight,
      ),
      'a screen reader': (tester) => act(tester, SemanticsAction.increase),
      if (entry.wheel)
        'the wheel': (tester) async {
          await tester.sendEventToBinding(
            PointerScrollEvent(
              position: at(tester),
              scrollDelta: const Offset(0, 40),
            ),
          );
        },
    },
    Kind.selection => {
      'a tap': (tester) => tester.tap(
        find
            .descendant(
              of: subject,
              matching: find.byWidgetPredicate(
                (w) => w is Text && (w.data == 'Home' || w.data == 'Day'),
              ),
            )
            .first,
        warnIfMissed: false,
      ),
      'a drag': (tester) => drag(
        tester,
        entry.arrowAxis == Axis.vertical
            ? const Offset(0, 14)
            : const Offset(14, 0),
      ),
      'an arrow': (tester) => key(
        tester,
        entry.arrowAxis == Axis.vertical
            ? LogicalKeyboardKey.arrowDown
            : LogicalKeyboardKey.arrowRight,
      ),
    },
    Kind.textInput => {
      'typing': (tester) async {
        await tester.tapAt(at(tester));
        await tester.pumpMotionFrames(30);
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text:
                tester
                        .state<EditableTextState>(find.byType(EditableText))
                        .textEditingValue
                        .text ==
                    'a'
                ? 'b'
                : 'a',
            selection: const TextSelection.collapsed(offset: 1),
          ),
        );
        await tester.pump();
        FocusManager.instance.primaryFocus?.unfocus();
      },
    },
    Kind.opener || Kind.overlay when entry.inside != null => {
      'a choice': (tester) async {
        await present(tester, entry, Probe());
        await tester.tap(entry.inside!.last, warnIfMissed: false);
        await tester.pumpMotionFrames(90);
        if (entry.marker!.evaluate().isNotEmpty) await close(tester, entry);
      },
    },
    Kind.actions => {
      'a tap': (tester) => tester.tap(find.text('Message')),
      'a full swipe': (tester) async {
        final finger = await tester.startGesture(
          tester.getCenter(find.text('Message')) + const Offset(150, 0),
        );
        for (var i = 0; i < 16; i++) {
          await finger.moveBy(const Offset(-20, 0));
          await tester.pumpMotionFrames(1);
        }
        await finger.up();
      },
    },
    _ => const {},
  };
}
