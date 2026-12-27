import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _page(String name, {FocusNode? field}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(title: Text(name)),
  child: ListView(
    children: [
      SizedBox(height: 120, child: Text('$name row')),
      if (field != null) GlassTextField(focusNode: field),
    ],
  ),
);

GlassTab _tab(String name, WidgetBuilder builder, {bool stacks = false}) =>
    GlassTab(
      id: name,
      icon: const SizedBox.square(dimension: 24),
      label: Text(name),
      builder: builder,
      detailPlaceholderBuilder: stacks
          ? (context) => const Text('Nothing open')
          : null,
    );

typedef _Scene = ({
  String name,
  GlassTab Function(FocusNode field, GlassSplitViewController split) tab,
  void Function(
    FocusNode field,
    GlassTabController tabs,
    GlassSplitViewController split,
  )
  open,
});

void _openNothing(
  FocusNode _,
  GlassTabController _,
  GlassSplitViewController _,
) {}

final List<_Scene> _scenes = [
  (
    name: 'the page of a tab',
    tab: (field, _) => _tab('Mail', (_) => _page('List', field: field)),
    open: _openNothing,
  ),
  (
    name: 'the list of a tab',
    tab: (field, _) =>
        _tab('Mail', (_) => _page('List', field: field), stacks: true),
    open: _openNothing,
  ),
  (
    name: 'a page open beside the list of a tab',
    tab: (_, _) => _tab('Mail', (_) => _page('List'), stacks: true),
    open: (field, tabs, _) =>
        tabs.push('Mail', GlassPage(child: _page('Letter', field: field))),
  ),
  (
    name: 'the second column of a split view in a tab',
    tab: (field, split) => _tab(
      'Mail',
      (_) => GlassSplitView(
        controller: split,
        primary: _page('List'),
        secondary: _page('Letter', field: field),
      ),
    ),
    open: (_, _, split) => split.show(GlassSplitViewColumn.secondary),
  ),
];

void main() {
  const phone = GlassTestWindows.iPadWindowCompactWidest;
  const pad = GlassTestWindows.iPadFull;

  for (final (:name, :tab, :open) in _scenes) {
    for (final (from, to, turn) in [
      (phone, pad, 'widens'),
      (pad, phone, 'narrows'),
    ]) {
      testWidgets('a field in $name keeps the keyboard as the window $turn', (
        tester,
      ) async {
        final field = FocusNode();
        final tabs = GlassTabController();
        final split = GlassSplitViewController();
        addTearDown(field.dispose);
        addTearDown(tabs.dispose);
        addTearDown(split.dispose);
        from.apply(tester);
        await tester.pumpWidget(
          GlassTestApp(
            home: GlassTabScaffold(
              controller: tabs,
              tabs: [
                _tab('Home', (_) => _page('Home')),
                tab(field, split),
              ],
            ),
          ),
        );
        await tester.settleMotion();
        tabs.selectedTab = 'Mail';
        await tester.settleMotion();
        open(field, tabs, split);
        await tester.settleMotion();
        field.requestFocus();
        await tester.settleMotion();
        expect(field.hasPrimaryFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        tester.testTextInput.log.clear();
        final heard = <bool>[];
        field.addListener(() => heard.add(field.hasPrimaryFocus));

        for (final window in [to, from, to]) {
          window.apply(tester);
          for (var frame = 1; frame <= 6; frame++) {
            await tester.pumpMotionFrames(1);
            expect(
              field.hasPrimaryFocus,
              isTrue,
              reason: 'frame $frame of ${window.name}',
            );
          }
          await tester.settleMotion();
          expect(field.hasPrimaryFocus, isTrue, reason: window.name);
        }
        expect(heard, isNot(contains(false)));
        expect(tester.testTextInput.isVisible, isTrue);
        expect(
          [for (final call in tester.testTextInput.log) call.method],
          isNot(
            anyOf(
              contains('TextInput.hide'),
              contains('TextInput.clearClient'),
            ),
          ),
        );
      });
    }
  }

  testWidgets('what the app gives the focus as the window changes has it', (
    tester,
  ) async {
    final field = FocusNode();
    final other = FocusNode();
    final tabs = GlassTabController();
    addTearDown(field.dispose);
    addTearDown(other.dispose);
    addTearDown(tabs.dispose);
    phone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: Column(
          children: [
            Expanded(
              child: GlassTabScaffold(
                controller: tabs,
                tabs: [
                  _tab('Home', (_) => _page('Home')),
                  _tab(
                    'Mail',
                    (_) => _page('List', field: field),
                    stacks: true,
                  ),
                ],
              ),
            ),
            GlassTextField(focusNode: other),
          ],
        ),
      ),
    );
    tabs.selectedTab = 'Mail';
    await tester.settleMotion();
    field.requestFocus();
    await tester.settleMotion();
    expect(field.hasPrimaryFocus, isTrue);

    pad.apply(tester);
    WidgetsBinding.instance.addPostFrameCallback((_) => other.requestFocus());
    await tester.settleMotion();
    expect(other.hasPrimaryFocus, isTrue);
  });
}
