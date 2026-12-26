// The page of a route below glass pages is read again as it shows, whatever
// moved it in the tree while they covered it.
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _list(BuildContext context) => ListView(
  children: [
    for (var i = 0; i < 30; i++) SizedBox(height: 44, child: Text('row $i')),
  ],
);

void main() {
  for (final (name, route) in <(String, Route<void> Function())>[
    ('a full screen', () => glassFullScreenRoute<void>(builder: _list)),
    (
      'a page of Flutter',
      () => PageRouteBuilder<void>(
        pageBuilder: (context, _, _) => _list(context),
      ),
    ),
  ]) {
    testWidgets('$name is read once it shows again after a glass page came '
        'over it in the frame another had gone', (tester) async {
      final handle = tester.ensureSemantics();
      final key = GlobalKey<NavigatorState>();
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        GlassTestApp(navigatorKey: key, home: const Text('home')),
      );
      final navigator = key.currentState!;
      void push(String name) => navigator
          .push(GlassPageRoute<void>(builder: (_) => Text(name)))
          .ignore();

      navigator.push(route()).ignore();
      await tester.settleMotion();
      expect(find.semantics.byLabel('row 0'), findsOne);
      push('first');
      await tester.settleMotion();
      navigator.pop();
      while (find.text('first').evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 8));
      }
      push('next');
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
      expect(find.semantics.byLabel('row 0'), findsNothing);
      navigator.pop();
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
      expect(find.semantics.byLabel('row 0'), findsOne);
      handle.dispose();
    });
  }

  testWidgets('a page keeps its semantics nodes as the glass page over it '
      'goes', (tester) async {
    final handle = tester.ensureSemantics();
    final key = GlobalKey<NavigatorState>();
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(navigatorKey: key, home: const Text('home')),
    );
    final navigator = key.currentState!;
    navigator.push(glassFullScreenRoute<void>(builder: _list)).ignore();
    await tester.settleMotion();
    navigator
        .push(GlassPageRoute<void>(builder: (_) => const Text('over')))
        .ignore();
    await tester.settleMotion();
    navigator.pop();
    int? id() => find.semantics.byLabel('row 0').evaluate().firstOrNull?.id;
    while (id() == null) {
      await tester.pump(const Duration(milliseconds: 8));
    }
    final read = id();
    await tester.settleMotion();
    expect(id(), read);
    handle.dispose();
  });
}
