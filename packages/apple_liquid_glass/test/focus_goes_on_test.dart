// The keyboard goes on from what takes the place of the control it was on.

import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

String _focused(WidgetTester tester) {
  final node = FocusManager.instance.primaryFocus!;
  return tester
      .getSemantics(find.byElementPredicate((e) => identical(e, node.context)))
      .getSemanticsData()
      .label;
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.settleMotion();
}

Future<void> _tabTo(WidgetTester tester, String label) async {
  for (var i = 0; i < 20; i++) {
    if (_focused(tester) == label) return;
    await _press(tester, LogicalKeyboardKey.tab);
  }
  fail('Tab never came to "$label"');
}

Widget _page(String name) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(title: Text(name)),
  child: Center(
    child: GlassButton(onPressed: () {}, child: Text('Button of $name')),
  ),
);

void main() {
  group('the sidebar button takes the focus along to where it stands next', () {
    for (final (name, home) in [
      (
        'a split view',
        GlassSplitView(primary: _page('First'), secondary: _page('Second')),
      ),
      (
        'a tab scaffold',
        GlassTabScaffold(
          tabs: [
            for (final name in ['First', 'Second'])
              GlassTab(
                id: name,
                icon: const GlassCloseIcon(),
                label: Text(name),
                builder: (_) => _page(name),
              ),
          ],
        ),
      ),
    ]) {
      testWidgets(name, (tester) async {
        final semantics = tester.ensureSemantics();
        GlassTestWindows.iPadFull.apply(tester);
        await tester.pumpWidget(GlassTestApp(home: home));
        await tester.settleMotion();
        await _tabTo(tester, 'Hide Sidebar');
        for (final label in ['Show Sidebar', 'Hide Sidebar', 'Show Sidebar']) {
          await _press(tester, LogicalKeyboardKey.enter);
          expect(_focused(tester), label);
        }
        semantics.dispose();
      });
    }

    testWidgets('unless the focus has gone elsewhere since', (tester) async {
      final semantics = tester.ensureSemantics();
      GlassTestWindows.iPadFull.apply(tester);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassSplitView(
            primary: _page('First'),
            secondary: _page('Second'),
          ),
        ),
      );
      await tester.settleMotion();
      await _tabTo(tester, 'Hide Sidebar');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      Focus.of(tester.element(find.text('Button of Second'))).requestFocus();
      await tester.settleMotion();
      expect(_focused(tester), 'Button of Second');
      semantics.dispose();
    });
  });

  group('a bar item that replaces the focused one takes its focus', () {
    Widget page({
      required ValueNotifier<bool> edits,
      required List<GlassBarItem> Function(VoidCallback toggle) trailing,
      List<GlassBarItem> Function(VoidCallback toggle)? leading,
      bool toolbar = false,
      Widget child = const SizedBox.expand(),
    }) => ValueListenableBuilder(
      valueListenable: edits,
      builder: (context, _, _) {
        void toggle() => edits.value = !edits.value;
        final items = trailing(toggle);
        return GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Notes'),
            leading: leading?.call(toggle) ?? const [],
            trailing: toolbar ? const [] : items,
          ),
          toolbar: toolbar ? GlassToolbar(items: items) : null,
          child: child,
        );
      },
    );

    GlassBarItem item(String name, [VoidCallback? onPressed]) =>
        GlassBarItem(label: Text(name), onPressed: onPressed ?? () {});

    for (final toolbar in [false, true]) {
      final where = toolbar ? 'a toolbar' : 'a navigation bar';
      for (final beside in [false, true]) {
        testWidgets(
          '$where, ${beside ? 'beside another' : 'alone'}',
          (tester) async {
            final semantics = tester.ensureSemantics();
            final edits = ValueNotifier(false);
            addTearDown(edits.dispose);
            await tester.pumpWidget(
              GlassTestApp(
                home: page(
                  edits: edits,
                  toolbar: toolbar,
                  trailing: (toggle) => [
                    if (beside) item('Share'),
                    item(edits.value ? 'Done' : 'Edit', toggle),
                  ],
                ),
              ),
            );
            await tester.settleMotion();
            await _tabTo(tester, 'Edit');
            for (final label in ['Done', 'Edit', 'Done']) {
              await _press(tester, LogicalKeyboardKey.enter);
              expect(_focused(tester), label);
            }
            semantics.dispose();
          },
        );
      }
    }

    testWidgets('and the one nearest its place among several', (tester) async {
      final semantics = tester.ensureSemantics();
      final edits = ValueNotifier(false);
      addTearDown(edits.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: page(
            edits: edits,
            leading: (toggle) => [if (edits.value) item('Cancel', toggle)],
            trailing: (toggle) => [
              if (edits.value) item('All'),
              item(edits.value ? 'Done' : 'Edit', toggle),
            ],
          ),
        ),
      );
      await tester.settleMotion();
      await _tabTo(tester, 'Edit');
      await _press(tester, LogicalKeyboardKey.enter);
      expect(_focused(tester), 'Done');
      semantics.dispose();
    });

    testWidgets(
      'but a field that comes with it and asks for the focus has it',
      (tester) async {
        final edits = ValueNotifier(false);
        addTearDown(edits.dispose);
        final field = FocusNode();
        addTearDown(field.dispose);
        await tester.pumpWidget(
          GlassTestApp(
            home: page(
              edits: edits,
              trailing: (toggle) => [
                item(edits.value ? 'Done' : 'Rename', toggle),
              ],
              child: Center(
                child: ValueListenableBuilder(
                  valueListenable: edits,
                  builder: (context, on, _) => on
                      ? GlassTextField(autofocus: true, focusNode: field)
                      : const Text('Name'),
                ),
              ),
            ),
          ),
        );
        await tester.settleMotion();
        final semantics = tester.ensureSemantics();
        await tester.pump();
        await _tabTo(tester, 'Rename');
        await _press(tester, LogicalKeyboardKey.enter);
        expect(field.hasPrimaryFocus, isTrue);
        semantics.dispose();
      },
    );
  });

  testWidgets('the delete control of a row hands the focus to the action that '
      'confirms it, and Escape takes it back', (tester) async {
    final semantics = tester.ensureSemantics();
    final rows = ValueNotifier(['One', 'Two', 'Three']);
    addTearDown(rows.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          child: Builder(
            builder: (context) => GlassButton(
              onPressed: () => unawaited(
                Navigator.of(context).push(
                  GlassPageRoute<void>(
                    builder: (_) => GlassPageScaffold(
                      child: ListView(
                        children: [
                          ValueListenableBuilder(
                            valueListenable: rows,
                            builder: (context, shown, _) =>
                                GlassListEditing<Object?>(
                                  editing: true,
                                  child: GlassListSection(
                                    ids: shown,
                                    children: [
                                      for (final name in shown)
                                        GlassListRow(
                                          id: name,
                                          title: Text(name),
                                          accessories: [
                                            GlassListAccessory.delete(
                                              onPressed: () => rows.value = [
                                                ...rows.value.where(
                                                  (row) => row != name,
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    await _tabTo(tester, 'Open');
    await _press(tester, LogicalKeyboardKey.enter);
    await _press(tester, LogicalKeyboardKey.tab);
    final width = tester.getSize(find.byType(GlassTestApp)).width;
    Rect place() => FocusManager.instance.primaryFocus!.rect;
    final control = place();
    expect(control.right, lessThan(width / 2));
    expect(control.top, tester.getRect(find.byType(GlassListRow).at(1)).top);

    await _press(tester, LogicalKeyboardKey.enter);
    expect(place().left, greaterThan(width / 2));
    expect(place().center.dy, closeTo(control.center.dy, 1));
    expect(rows.value, hasLength(3));

    await _press(tester, LogicalKeyboardKey.escape);
    expect(place(), control);

    await _press(tester, LogicalKeyboardKey.enter);
    await _press(tester, LogicalKeyboardKey.enter);
    expect(rows.value, ['One', 'Three']);
    expect(_focused(tester), isNotEmpty);

    await _press(tester, LogicalKeyboardKey.escape);
    expect(find.text('Three'), findsNothing);
    expect(_focused(tester), 'Open');
    semantics.dispose();
  });
}
