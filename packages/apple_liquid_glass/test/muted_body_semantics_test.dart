import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The labels a screen reader finds.
Set<String> _read(WidgetTester tester) {
  final labels = <String>{};
  bool visit(SemanticsNode node) {
    labels.add(node.label);
    node.visitChildren(visit);
    return true;
  }

  visit(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return labels;
}

void main() {
  for (final comes in [true, false]) {
    testWidgets('glass that ${comes ? 'comes' : 'goes'} out of sight is read '
        'as it shows once it is in sight again', (tester) async {
      final semantics = tester.ensureSemantics();
      final motion = Presence(openAnimation: Spring.snappy, shown: !comes);
      final follows = ValueNotifier(true);
      final beside = ValueNotifier('before');
      addTearDown(follows.dispose);
      addTearDown(beside.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Column(
            children: [
              ValueListenableBuilder(
                valueListenable: beside,
                builder: (context, label, _) => Semantics(
                  container: true,
                  label: label,
                  child: const SizedBox.square(dimension: 10),
                ),
              ),
              Semantics(
                container: true,
                explicitChildNodes: true,
                child: ValueListenableBuilder(
                  valueListenable: follows,
                  builder: (context, enabled, child) =>
                      TickerMode(enabled: enabled, child: child!),
                  child: GlassSurface.live(
                    frame: motion.select(
                      (m) => GlassFrame(opacity: m.progress),
                    ),
                    child: Semantics(
                      container: true,
                      label: 'inside',
                      child: const SizedBox.square(dimension: 40),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      expect(_read(tester).contains('inside'), !comes);
      follows.value = false;
      await tester.pump();

      // Semantics around it are built again before the glass hears of itself.
      motion.turn(motion.clock.now, shown: comes, animated: false);
      beside.value = 'after';
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(_read(tester), contains('after'));

      follows.value = true;
      await tester.pump();
      expect(_read(tester).contains('inside'), comes);
      semantics.dispose();
    });
  }
}
