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
  testWidgets("an assistive technology's focus on a region that only hears a "
      'long press leaves it to a part inside that has it, and one that acts '
      'takes it', (tester) async {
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

    expect(await keeps([LongPressInteraction()]), isTrue);
    expect(await keeps([PressInteraction()]), isFalse);
    semantics.dispose();
  });
}
