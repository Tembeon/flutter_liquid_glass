import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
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
            actions: const [GlassAlertAction(child: Text('OK'))],
          ),
        );
        await tester.settleMotion();
        await expectLater(
          act(tester),
          throwsGlassFailure('A finger does not reach'),
        );
        expect(heard, 0);
      });

      testWidgets('touches a disabled control, which does nothing', (
        tester,
      ) async {
        await tester.pumpWidget(_page([build(null)]));
        await act(tester);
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
        'An action takes one widget in a GlassSwipeActions, and the finder '
        'finds none',
      ),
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

  testWidgets("an entry a submenu's card cuts off fails", (tester) async {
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
    expect(
      await _failureOf(
        () => tester.pickGlassMenuItem(
          find.text('Rows'),
          'Row 55',
          submenus: ['More'],
        ),
      ),
      startsWith('The entry Row 55 is cut off by its card'),
    );
    expect(chosen, isEmpty);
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
            GlassAlertAction(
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
}
