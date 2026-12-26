import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class const _Plants({
  final bool editing = false,
  final bool empty = false,
  final GlassMenuStyle? style,
}) extends StatefulWidget {
  @override
  State<_Plants> createState() => _PlantsState();
}

class _PlantsState() extends State<_Plants> {
  final selection = GlassListSelectionController<String>({'Fern', 'Fig'});
  final List<Set<String>> built = [];
  final List<String> log = [];

  @override
  void dispose() {
    selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const Color(0xFF000000),
    pageRouteBuilder: <T>(settings, builder) =>
        GlassPageRoute<T>(builder: builder, settings: settings),
    builder: (context, child) => GlassTestScope(child: child!),
    home: GlassListContextMenu<String>(
      menuBuilder: (context, values) {
        built.add(values);
        if (widget.empty) return const [];
        return [
          GlassMenuItem(
            title: 'Water ${values.length}',
            onPressed: () => log.add('water ${values.join(',')}'),
          ),
        ];
      },
      style: widget.style,
      onPrimaryAction: (values) => log.add('open ${values.join(',')}'),
      child: GlassListEditing(
        editing: widget.editing,
        selection: selection,
        child: Align(
          alignment: Alignment.topCenter,
          child: GlassListSection(
            children: [
              for (final name in ['Fern', 'Fig', 'Jade'])
                GlassListRow(title: Text(name), id: name),
              GlassListRow(
                title: const Text('Lily'),
                id: 'Lily',
                onPressed: () => log.add('pressed Lily'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> _hold(WidgetTester tester, String name) async {
  final finger = await tester.startGesture(tester.getCenter(find.text(name)));
  await tester.pumpMotionFrames(60);
  await finger.up();
  await tester.settleMotion();
}

void main() {
  testWidgets('a row whose press goes stays in reach of the keyboard, which '
      'opens its menu', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Widget list({required bool opens}) => GlassTestApp(
      home: Center(
        child: GlassListContextMenu<int>(
          menuBuilder: (context, ids) => [
            GlassMenuItem(title: 'Copy', onPressed: () {}),
          ],
          onPrimaryAction: opens ? (_) {} : null,
          child: GlassListSection(
            ids: const [1],
            children: const [GlassListRow(title: Text('Row'))],
          ),
        ),
      ),
    );
    await tester.pumpWidget(list(opens: true));
    await tester.pump();
    await tester.pumpWidget(list(opens: false));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
    await tester.settleMotion();
    expect(find.text('Copy'), findsOneWidget);
  });

  testWidgets("the rows' menus wear the style given around the list", (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    const style = GlassMenuStyle(
      textStyle: TextStyle(color: Color(0xFF336699)),
    );
    await tester.pumpWidget(const _Plants(style: style));
    await _hold(tester, 'Fig');
    final title = tester.widget<RichText>(
      find.descendant(
        of: find.text('Water 1'),
        matching: find.byType(RichText),
      ),
    );
    expect(title.text.style!.color, isSameColorAs(const Color(0xFF336699)));
  });

  testWidgets('a held row out of editing opens a menu over its own value', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const _Plants());
    await _hold(tester, 'Fig');
    expect(find.text('Water 1'), findsOneWidget);
    await tester.tap(find.text('Water 1'));
    await tester.settleMotion();
    expect(tester.state<_PlantsState>(find.byType(_Plants)).log, [
      'water Fig',
    ]);
  });

  testWidgets('in editing a held row of the selection acts on all of it, '
      'one outside it on itself', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const _Plants(editing: true));
    await _hold(tester, 'Fern');
    expect(find.text('Water 2'), findsOneWidget);
    await tester.tap(find.text('Water 2'));
    await tester.settleMotion();
    final state = tester.state<_PlantsState>(find.byType(_Plants));
    expect(state.log, ['water Fern,Fig']);
    await _hold(tester, 'Jade');
    expect(find.text('Water 1'), findsOneWidget);
    await tester.tap(find.text('Water 1'));
    await tester.settleMotion();
    expect(state.log, ['water Fern,Fig', 'water Jade']);
  });

  testWidgets('a tap runs the primary action on a row without its own '
      'press, out of editing; in editing it selects', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const _Plants());
    final state = tester.state<_PlantsState>(find.byType(_Plants));
    await tester.tap(find.text('Jade'));
    await tester.settleMotion();
    await tester.tap(find.text('Lily'));
    await tester.settleMotion();
    expect(state.log, ['open Jade', 'pressed Lily']);
    await tester.pumpWidget(const _Plants(editing: true));
    await tester.tap(find.text('Jade'));
    await tester.settleMotion();
    expect(state.log, ['open Jade', 'pressed Lily']);
    expect(state.selection.value, {'Fern', 'Fig', 'Jade'});
  });

  testWidgets('no entries, no menu', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const _Plants(empty: true));
    await _hold(tester, 'Fig');
    expect(find.textContaining('Water'), findsNothing);
    expect(
      tester.state<_PlantsState>(find.byType(_Plants)).built,
      anyElement(equals({'Fig'})),
    );
  });
}
