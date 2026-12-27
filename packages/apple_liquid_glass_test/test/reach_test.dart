import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/glass_failure.dart';

typedef _Control = ({
  String name,
  Widget Function(VoidCallback? heard) build,
  Future<void> Function(WidgetTester tester) act,
});

final List<_Control> _controls = [
  (
    name: 'toggleGlassSwitch',
    build: (heard) => GlassSwitch(
      value: false,
      onChanged: heard == null ? null : (_) => heard(),
    ),
    act: (tester) => tester.toggleGlassSwitch(find.byType(GlassSwitch)),
  ),
  (
    name: 'stepGlassStepper',
    build: (heard) => GlassStepper(
      value: 1,
      onChanged: heard == null ? null : (_) => heard(),
    ),
    act: (tester) => tester.stepGlassStepper(find.byType(GlassStepper)),
  ),
  (
    name: 'setGlassSlider',
    build: (heard) => GlassSlider(
      value: 0,
      onChanged: heard == null ? null : (_) => heard(),
    ),
    act: (tester) => tester.setGlassSlider(find.byType(GlassSlider), 1),
  ),
  (
    name: 'enterGlassText',
    build: (heard) => GlassTextField(
      enabled: heard != null,
      onChanged: (_) => heard?.call(),
    ),
    act: (tester) => tester.enterGlassText(find.byType(GlassTextField), 'a'),
  ),
  (
    name: 'selectGlassSegment',
    build: (heard) => GlassSegmentedControl<int>(
      value: 0,
      segments: const [
        GlassSegment(value: 0, label: Text('List')),
        GlassSegment(value: 1, label: Text('Grid')),
      ],
      onChanged: heard == null ? null : (_) => heard(),
    ),
    act: (tester) => tester.selectGlassSegment(
      find.byType(GlassSegmentedControl<int>),
      1,
    ),
  ),
  (
    name: 'selectGlassDate',
    build: (heard) => GlassDatePicker(
      value: DateTime(2026, 10, 14),
      onChanged: heard == null ? null : (_) => heard(),
    ),
    act: (tester) => tester.selectGlassDate(
      find.byType(GlassDatePicker),
      DateTime(2026, 10, 6),
    ),
  ),
];

Widget _page(List<Widget> children) => GlassTestApp(
  home: ListView(
    padding: const EdgeInsets.fromLTRB(16, 80, 16, 400),
    children: children,
  ),
);

List<GlassMenuEntry> _rows(int count, void Function(int row) onPressed) => [
  for (var i = 0; i < count; i++)
    GlassMenuItem(title: 'Row $i', onPressed: () => onPressed(i)),
];

/// What [act] fails with. Unlike under `expectLater`, it may touch the
/// screen first.
Future<String?> _failureOf(Future<void> Function() act) => act().then(
  (_) => null,
  onError: (Object error) => (error as FlutterError).message,
);

void main() {
  for (final (:name, :build, :act) in _controls) {
    group(name, () {
      testWidgets('acts on a control that shows and fails on one scrolled '
          'away', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        var heard = 0;
        await tester.pumpWidget(_page([build(() => heard++)]));
        await act(tester);
        expect(heard, isPositive);
        heard = 0;
        await tester.pumpWidget(
          _page([const SizedBox(height: 790), build(() => heard++)]),
        );
        await expectLater(
          act(tester),
          throwsGlassFailure('A finger does not reach'),
        );
        expect(heard, 0);
      });

      testWidgets('fails under an alert', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        var heard = 0;
        await tester.pumpWidget(_page([build(() => heard++)]));
        unawaited(
          showGlassAlert(
            context: tester.element(find.byType(ListView)),
            title: const Text('Delete it?'),
            actions: const [GlassAlertAction(value: 'OK', child: Text('OK'))],
          ),
        );
        await tester.settleMotion();
        await expectLater(
          act(tester),
          throwsGlassFailure('A finger does not reach'),
        );
        expect(heard, 0);
      });

      testWidgets('fails on a disabled control, naming it', (tester) async {
        await tester.pumpWidget(_page([build(null)]));
        final control = '${build(null).runtimeType}';
        await expectLater(
          act(tester),
          throwsGlassFailure('$control is disabled: '),
        );
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('a child that takes no touch itself is touched through the '
      'region around it, but not where a scroll view cuts it off', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    const held = Key('held');
    Widget page({required double above}) => GlassTestApp(
      home: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          height: 300,
          child: ListView(
            children: [
              SizedBox(height: above),
              GlassContextMenu(
                menuChildren: _rows(2, (_) {}),
                child: const SizedBox(key: held, height: 80),
              ),
              const SizedBox(height: 600),
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(page(above: 0));
    await tester.openGlassContextMenu(find.byKey(held));
    expect(find.semantics.glassMenuItem('Row 0'), findsOne);
    await tester.dismissGlassPresentation();
    await tester.pumpWidget(page(above: 210));
    await expectLater(
      tester.openGlassContextMenu(find.byKey(held)),
      throwsGlassFailure('A finger does not reach'),
    );
  });

  testWidgets('an action on a finder of no control or of several says so', (
    tester,
  ) async {
    Widget slider() => GlassSlider(value: 0, onChanged: (_) {});
    await tester.pumpWidget(_page([slider(), slider()]));
    await expectLater(
      tester.setGlassSlider(find.byType(GlassSlider), 1),
      throwsGlassFailure(
        'An action takes one widget that is or holds a RawGlassSlider, and '
        'the finder finds 2',
      ),
    );
    await expectLater(
      tester.selectGlassWheelRow(find.byType(RawGlassWheel), 1),
      throwsGlassFailure(
        'An action takes one widget that is or holds a RawGlassWheel, and '
        'the finder finds none',
      ),
    );
    await expectLater(
      tester.swipeGlassRow(find.byType(GlassSlider).first),
      throwsGlassFailure(
        'An action takes one widget that is, holds or lies in a '
        'GlassSwipeActions, and the finder '
        'finds none',
      ),
    );
  });

  testWidgets('a finger that misses says what takes its touch', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Widget control() =>
        GlassSwitch(key: const Key('wifi'), value: false, onChanged: (_) {});
    Future<String?> failure() => _failureOf(
      () => tester.toggleGlassSwitch(find.byType(GlassSwitch)),
    );
    const missed = "A finger does not reach GlassSwitch-[<'wifi'>] at ";

    await tester.pumpWidget(
      _page([
        Stack(
          alignment: Alignment.center,
          children: [
            control(),
            const Positioned.fill(
              child: ColoredBox(key: Key('veil'), color: Color(0x10000000)),
            ),
          ],
        ),
      ]),
    );
    expect(
      await failure(),
      allOf(
        startsWith(missed),
        contains("takes the touch there: ColoredBox-[<'veil'>]"),
      ),
    );

    await tester.pumpWidget(_page([IgnorePointer(child: control())]));
    expect(
      await failure(),
      allOf(startsWith(missed), contains('the IgnorePointer around it')),
    );

    await tester.pumpWidget(
      _page([
        SizedBox(
          height: 100,
          child: SingleChildScrollView(
            child: Column(children: [const SizedBox(height: 120), control()]),
          ),
        ),
      ]),
    );
    expect(
      await failure(),
      allOf(
        startsWith(missed),
        contains('scrolled out of the SingleChildScrollView'),
      ),
    );

    await tester.pumpWidget(_page([control()]));
    unawaited(
      showGlassSheet<void>(
        context: tester.element(find.byType(ListView)),
        builder: (context) => const Text('Networks'),
      ),
    );
    await tester.settleMotion();
    expect(
      await failure(),
      allOf(
        startsWith(missed),
        contains('alert over it that shows "Networks" takes the touch'),
      ),
    );
  });

  testWidgets('an action under a menu that is open says so, on its card and '
      'beside it, its anchor included', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final menu = GlassMenuController();
    await tester.pumpWidget(
      _page([
        GlassPopUpButton<int>(
          controller: menu,
          value: 0,
          onChanged: (_) {},
          menuChildren: const [
            GlassPopUpItem(value: 0, title: 'By date'),
            GlassPopUpItem(value: 1, title: 'By title'),
          ],
        ),
        const SizedBox(height: 400),
        GlassSwitch(value: false, onChanged: (_) {}),
      ]),
    );
    final button = find.byType(GlassPopUpButton<int>);
    await tester.tap(button);
    await tester.settleMotion();
    for (final act in [
      () => tester.pickGlassMenuItem(button, 'By title'),
      () => tester.toggleGlassSwitch(find.byType(GlassSwitch)),
    ]) {
      expect(await _failureOf(act), contains('a menu is open and takes the'));
    }
    menu.close();
    await tester.settleMotion();
    await tester.pickGlassMenuItem(button, 'By title');
  });

  testWidgets('an action on a control the list has not built says to scroll '
      'to it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _page([
        const SizedBox(height: 3000),
        GlassSwitch(value: false, onChanged: (_) {}),
      ]),
    );
    expect(
      await _failureOf(
        () => tester.toggleGlassSwitch(find.byType(GlassSwitch)),
      ),
      allOf(
        startsWith('An action takes one widget that is or holds a '),
        contains('the finder finds none'),
        contains('scrollGlassTo'),
      ),
    );
  });

  testWidgets('a switch and a stepper are touched inside what the finder '
      'finds, which holds one', (tester) async {
    final heard = <Object>[];
    await tester.pumpWidget(
      _page([
        GlassListRow(
          key: const Key('wifi'),
          title: const Text('Wi-Fi'),
          onPressed: () => heard.add('row'),
          accessories: [
            GlassListAccessory.custom(
              GlassSwitch(value: false, onChanged: heard.add),
            ),
          ],
        ),
        GlassListRow(
          key: const Key('copies'),
          title: const Text('Copies'),
          onPressed: () => heard.add('row'),
          accessories: [
            GlassListAccessory.custom(
              GlassStepper(value: 1, onChanged: heard.add),
            ),
          ],
        ),
      ]),
    );
    await tester.toggleGlassSwitch(find.byKey(const Key('wifi')));
    await tester.stepGlassStepper(find.byKey(const Key('copies')));
    expect(heard, [true, 2.0]);
    await expectLater(
      tester.toggleGlassSwitch(find.text('Copies')),
      throwsGlassFailure('An action takes one widget that is or holds'),
    );
    await expectLater(
      tester.stepGlassStepper(find.text('Wi-Fi')),
      throwsGlassFailure('An action takes one widget that is or holds'),
    );
    expect(heard, [true, 2.0]);
  });

  testWidgets('a part of a control that takes no touch fails by its name', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page([
        GlassSegmentedControl<String>(
          value: 'day',
          segments: const [
            GlassSegment(value: 'day', label: Text('Day')),
            GlassSegment(value: 'year', label: Text('Year'), enabled: false),
          ],
          onChanged: (_) {},
        ),
        GlassStepper(value: 3, max: 3, onChanged: (_) {}),
        GlassSlider(value: 0, onChanged: (_) {}),
        const GlassTextField(readOnly: true),
        SizedBox(
          width: 330,
          child: GlassDatePicker(
            value: DateTime(2026, 10, 14),
            maximumDate: DateTime(2026, 10, 20),
            onChanged: (_) {},
          ),
        ),
      ]),
    );
    final calendar = find.byType(GlassDatePicker);
    for (final (act, failure) in <(Future<void> Function(), String)>[
      (
        () => tester.selectGlassSegment(
          find.byType(GlassSegmentedControl<String>),
          'year',
        ),
        'The segment of year of GlassSegmentedControl<String> is disabled',
      ),
      (
        () => tester.stepGlassStepper(find.byType(GlassStepper)),
        'GlassStepper is disabled: a step up from 3.0 passes its max, 3.0',
      ),
      (
        () => tester.setGlassSlider(find.byType(GlassSlider), 7),
        'GlassSlider has no value 7.0: it runs from 0.0 to 1.0',
      ),
      (
        () => tester.enterGlassText(find.byType(GlassTextField), 'a'),
        'The keyboard does not type into GlassTextField',
      ),
      (
        () => tester.selectGlassDate(calendar, DateTime(2026, 10, 25)),
        'The day 25, Sunday, October 25, 2026 of GlassDatePicker is disabled',
      ),
      (
        () => tester.selectGlassDate(calendar, DateTime(2026, 12, 3)),
        'selectGlassDate found no way to 2026-12-03',
      ),
    ]) {
      expect(await _failureOf(act), startsWith(failure));
    }
  });

  testWidgets('a disabled entry of a menu, action of an alert and item of a '
      'bar fail by their names, and an entry that is not there lists those '
      'that are', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          navigationBar: const GlassNavigationBar(
            title: Text('Notes'),
            trailing: [
              GlassBarButton(key: ValueKey('add'), label: Text('Add')),
            ],
          ),
          child: Center(
            child: GlassMenuAnchor(
              menuChildren: [
                GlassMenuItem(title: 'Copy', onPressed: () {}),
                GlassMenuItem(title: 'Paste', enabled: false, onPressed: () {}),
              ],
              builder: (context, menu, _) =>
                  GlassButton(onPressed: menu.open, child: const Text('Edit')),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final edit = find.text('Edit');
    expect(
      await _failureOf(() => tester.tapGlassBarItem(const ValueKey('add'))),
      startsWith("The bar item [<'add'>] is disabled"),
    );
    expect(
      await _failureOf(() => tester.pickGlassMenuItem(edit, 'Paste')),
      startsWith('The menu entry Paste is disabled'),
    );
    await tester.dismissGlassPresentation();
    expect(
      await _failureOf(() => tester.pickGlassMenuItem(edit, 'Cut')),
      'The menu shows no entry Cut among Copy, Paste.',
    );
    await tester.dismissGlassPresentation();
    expect(
      await _failureOf(() => tester.holdAndSlideGlassMenu(edit, 'Paste')),
      startsWith('The menu entry Paste is disabled'),
    );
    await tester.settleMotion();
    await tester.dismissGlassPresentation();
    unawaited(
      showGlassAlert(
        context: tester.element(edit),
        title: const Text('Sign in'),
        actions: const [
          GlassAlertAction(value: 'OK', enabled: false, child: Text('OK')),
          GlassAlertCancel(child: Text('Cancel')),
        ],
      ),
    );
    await tester.settleMotion();
    expect(
      await _failureOf(() => tester.pickGlassAlertAction('OK')),
      startsWith('The action OK is disabled'),
    );
    expect(
      await _failureOf(() => tester.pickGlassAlertAction('Delete')),
      allOf(startsWith('No alert or action sheet shows'), contains('Cancel')),
    );
    expect(
      await _failureOf(() => tester.tapGlassBarItem(const ValueKey('add'))),
      isNotNull,
      reason: 'the alert lies over the bar',
    );
  });

  testWidgets('a control of a row scrolled away is told from a row without '
      'one', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _page([
        const SizedBox(height: 790),
        GlassListSection(
          children: [
            GlassListRow(
              title: const Text('Fern'),
              accessories: [GlassListAccessory.detail(onPressed: () {})],
            ),
          ],
        ),
      ]),
    );
    await expectLater(
      tester.tapGlassRowDetail(find.text('Fern')),
      throwsGlassFailure('A finger does not reach'),
    );
  });

  testWidgets('pickGlassMenuItem scrolls a long menu to its entry, there and '
      'back, and a finger that slides says it cannot', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final chosen = <int>[];
    await tester.pumpWidget(
      _page([
        GlassMenuAnchor(
          menuChildren: _rows(60, chosen.add),
          builder: (context, controller, _) => GlassButton(
            onPressed: controller.open,
            child: const Text('Rows'),
          ),
        ),
      ]),
    );
    await tester.pickGlassMenuItem(find.text('Rows'), 'Row 55');
    await tester.pickGlassMenuItem(find.text('Rows'), 'Row 2');
    expect(chosen, [55, 2]);
    expect(
      await _failureOf(
        () => tester.holdAndSlideGlassMenu(find.text('Rows'), 'Row 55'),
      ),
      startsWith('The entry Row 55 lies outside the part'),
    );
    expect(chosen, [55, 2]);
  });

  testWidgets("pickGlassMenuItem scrolls a submenu's card to its entry", (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final chosen = <int>[];
    await tester.pumpWidget(
      _page([
        GlassMenuAnchor(
          menuChildren: [
            GlassSubmenu(title: 'More', children: _rows(60, chosen.add)),
          ],
          builder: (context, controller, _) => GlassButton(
            onPressed: controller.open,
            child: const Text('Rows'),
          ),
        ),
      ]),
    );
    await tester.pickGlassMenuItem(
      find.text('Rows'),
      'Row 55',
      submenus: ['More'],
    );
    expect(chosen, [55]);
  });

  testWidgets('pickGlassAlertAction scrolls a long alert to its action', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final chosen = <String>[];
    await tester.pumpWidget(_page(const []));
    unawaited(
      showGlassAlert(
        context: tester.element(find.byType(ListView)),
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
    await tester.pickGlassAlertAction('Three');
    expect(chosen, ['Three']);
  });

  testWidgets('a part of a menu or a row that takes no touch itself is '
      'reached through it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    const held = Key('held');
    const box = SizedBox(key: held, width: 200, height: 60);
    final picked = <String>[];
    GlassMenuItem entry(String title) =>
        GlassMenuItem(title: title, onPressed: () => picked.add(title));

    await tester.pumpWidget(
      _page([
        GlassContextMenu(menuChildren: [entry('Copy')], child: box),
      ]),
    );
    await tester.openGlassContextMenu(find.byKey(held));
    await tester.dismissGlassPresentation();

    await tester.pumpWidget(
      _page([
        GlassMenuAnchor(
          menuChildren: [entry('Paste')],
          builder: (context, controller, _) =>
              GlassButton(onPressed: controller.open, child: box),
        ),
      ]),
    );
    await tester.pickGlassMenuItem(find.byKey(held), 'Paste');
    expect(picked, ['Paste']);
    await tester.holdAndSlideGlassMenu(find.byKey(held), 'Paste');
    expect(picked, ['Paste', 'Paste']);

    await tester.pumpWidget(
      _page([
        GlassSwipeActions(
          trailing: [
            GlassSwipeAction(
              title: 'Flag',
              onPressed: () => picked.add('Flag'),
            ),
          ],
          child: box,
        ),
      ]),
    );
    await tester.pickGlassSwipeAction(find.byKey(held), 'Flag');
    expect(picked.last, 'Flag');
  });
}
