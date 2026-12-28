import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final enabled in [true, false]) {
    testWidgets('a region that acts is a semantics node of its own beside '
        'plain content${enabled ? '' : ', disabled too'}', (tester) async {
      final semantics = tester.ensureSemantics();
      final press = [PressInteraction()];
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => Semantics(
            container: true,
            child: Column(
              children: [
                const Text('note'),
                InputRegion(
                  interactions: press,
                  enabled: enabled,
                  semantics: const SemanticsProperties(label: 'go'),
                  child: const SizedBox(width: 80, height: 40),
                ),
              ],
            ),
          ),
        ),
      );
      final node = tester.getSemantics(find.bySemanticsLabel('go'));
      expect(node.rect.size, const Size(80, 40));
      expect(
        node.getSemanticsData().hasAction(SemanticsAction.tap),
        enabled,
      );
      semantics.dispose();
    });
  }

  testWidgets('a region that stops acting as what it holds changes joins the '
      'node around it, with its focus and its content kept', (tester) async {
    final semantics = tester.ensureSemantics();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final field = GlobalKey();
    final press = PressInteraction();
    Future<SemanticsNode> node({required bool acts}) async {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => Semantics(
            container: true,
            child: InputRegion(
              interactions: [if (acts) press],
              focusNode: focus,
              semantics: SemanticsProperties(button: acts),
              child: StatefulBuilder(
                key: field,
                builder: (context, _) => Text(acts ? 'open' : 'shut'),
              ),
            ),
          ),
        ),
      );
      return tester.getSemantics(find.text(acts ? 'open' : 'shut'));
    }

    final acting = await node(acts: true);
    final around = acting.parent!;
    final content = field.currentState;
    focus.requestFocus();
    await tester.pump();
    final still = await node(acts: false);
    expect(still.id, around.id);
    expect(still.label, 'shut');
    expect(still.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    expect(focus.hasFocus, isTrue);
    expect(field.currentState, same(content));
    expect((await node(acts: true)).parent!.id, around.id);
    semantics.dispose();
  });

  final silent = <String, Widget Function(Widget child)>{
    'a region that only watches': (child) =>
        InputRegion(interactions: const [], child: child),
    'one that is disabled': (child) =>
        InputRegion(interactions: const [], enabled: false, child: child),
    'commands': (child) => InputCommands(child: child),
  };
  for (final MapEntry(key: name, value: wrap) in silent.entries) {
    testWidgets('$name leaves what it holds the nodes it has', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => Semantics(
            container: true,
            explicitChildNodes: true,
            child: wrap(const Column(children: [Text('one'), Text('two')])),
          ),
        ),
      );
      final nodes = tester.semantics.simulatedAccessibilityTraversal();
      expect([for (final node in nodes) node.label], ['one', 'two']);
      semantics.dispose();
    });
  }
  testWidgets('a region whose focus would do nothing offers assistive '
      'technology none', (tester) async {
    final semantics = tester.ensureSemantics();
    final given = FocusNode();
    addTearDown(given.dispose);
    for (final (name, interaction, focus, offered)
        in <(String, Interaction, FocusNode?, bool)>[
          ('long press', LongPressInteraction(), null, false),
          ('dismiss', CommandInteraction(onDismiss: (_) {}), null, false),
          ('press', PressInteraction(), null, true),
          ('long press of a given node', LongPressInteraction(), given, true),
        ]) {
      await tester.pumpWidget(
        WidgetsApp(
          key: UniqueKey(),
          color: const Color(0xFF000000),
          builder: (context, _) => Center(
            child: InputRegion(
              interactions: [interaction],
              focusNode: focus,
              semantics: const SemanticsProperties(label: 'row'),
              child: const SizedBox(width: 80, height: 40),
            ),
          ),
        ),
      );
      final data = tester
          .getSemantics(find.bySemanticsLabel('row'))
          .getSemanticsData();
      expect(
        data.hasAction(SemanticsAction.focus),
        offered,
        reason: name,
      );
      expect(
        data.flagsCollection.isFocused,
        offered ? isNot(Tristate.none) : Tristate.none,
        reason: name,
      );
    }
    semantics.dispose();
  });

  testWidgets('a region described while the scopes around it take no focus '
      'offers its own once both do again', (tester) async {
    final semantics = tester.ensureSemantics();
    final outer = FocusScopeNode();
    final inner = FocusScopeNode();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    Future<void> pump(String label) => tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => FocusScope.withExternalFocusNode(
          focusScopeNode: outer,
          child: FocusScope.withExternalFocusNode(
            focusScopeNode: inner,
            child: Center(
              child: InputRegion(
                interactions: [PressInteraction()],
                semantics: SemanticsProperties(label: label),
                child: const SizedBox(width: 80, height: 40),
              ),
            ),
          ),
        ),
      ),
    );
    bool offers(String label) =>
        tester
            .getSemantics(find.bySemanticsLabel(label))
            .getSemanticsData()
            .flagsCollection
            .isFocused !=
        Tristate.none;

    await pump('one');
    expect(offers('one'), isTrue);
    outer.canRequestFocus = false;
    inner.canRequestFocus = false;
    await pump('two');
    await tester.pump();
    expect(offers('two'), isFalse);
    for (final (scope, open) in [(inner, false), (outer, true)]) {
      scope.canRequestFocus = true;
      await tester.pump();
      await tester.pump();
      expect(offers('two'), open);
    }
    semantics.dispose();
  });

  testWidgets('a region that changes as it fades on after its scope is gone '
      'offers no focus', (tester) async {
    final semantics = tester.ensureSemantics();
    final gone = FocusScopeNode();
    final label = ValueNotifier('one');
    addTearDown(label.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => FocusScope.withExternalFocusNode(
          focusScopeNode: gone,
          child: Center(
            child: ValueListenableBuilder(
              valueListenable: label,
              builder: (context, label, _) => InputRegion(
                interactions: [PressInteraction()],
                semantics: SemanticsProperties(label: label),
                child: const SizedBox(width: 80, height: 40),
              ),
            ),
          ),
        ),
      ),
    );
    gone
      ..descendantsAreFocusable = false
      ..dispose();
    label.value = 'two';
    await tester.pump();
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('two'))
          .getSemanticsData()
          .flagsCollection
          .isFocused,
      Tristate.none,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    semantics.dispose();
  });

  testWidgets("an assistive technology's focus on a region with a long press "
      'and a context menu leaves it to a part inside that has it, and one that '
      'acts takes it', (tester) async {
    final semantics = tester.ensureSemantics();
    final inside = FocusNode();
    addTearDown(inside.dispose);
    Future<bool> keeps(List<Interaction> interactions) async {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => InputRegion(
            interactions: interactions,
            semantics: const SemanticsProperties(label: 'row'),
            child: Focus(
              focusNode: inside,
              includeSemantics: false,
              child: const SizedBox(width: 80, height: 40),
            ),
          ),
        ),
      );
      inside.requestFocus();
      await tester.pump();
      expect(inside.hasFocus, isTrue);
      tester.semantics.performAction(
        find.semantics.byAction(SemanticsAction.focus),
        SemanticsAction.focus,
      );
      await tester.pump();
      return inside.hasFocus;
    }

    expect(
      await keeps([
        LongPressInteraction(),
        SecondaryClickInteraction(onClick: (_, _) {}),
      ]),
      isTrue,
    );
    expect(await keeps([PressInteraction()]), isFalse);
    semantics.dispose();
  });
}
