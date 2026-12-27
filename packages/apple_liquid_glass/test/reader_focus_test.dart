import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screen_reader.dart';

const _platforms = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

Widget _page(String name, List<Widget> children) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(title: Text('$name title')),
  child: ListView(
    children: [
      Text('$name first'),
      for (final child in children)
        Align(alignment: AlignmentDirectional.centerStart, child: child),
      Text('$name last'),
    ],
  ),
);

Widget _closing(BuildContext context) => _page('Over', [
  GlassButton(
    onPressed: () => Navigator.pop(context),
    child: const Text('Done'),
  ),
]);

Widget _opener(void Function(BuildContext context) open) => Builder(
  builder: (context) =>
      GlassButton(onPressed: () => open(context), child: const Text('Open')),
);

void _nothing() {}

const _menu = [
  GlassMenuItem(title: 'Copy', onPressed: _nothing),
  GlassMenuItem(title: 'Share', onPressed: _nothing),
];

Future<ScreenReader> _host(WidgetTester tester, Widget child) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(
    GlassTestApp(
      home: GlassToaster(child: _page('Home', [child])),
    ),
  );
  final reader = ScreenReader(tester);
  await reader.settle();
  return reader;
}

void main() {
  final source = MotionSource();
  Widget zoomed(Widget child) => GlassZoomSource(source: source, child: child);

  for (final (name, child, close) in <(String, Widget, String)>[
    (
      'a sheet',
      _opener(
        (context) => showGlassSheet<void>(context: context, builder: _closing),
      ),
      'Done',
    ),
    (
      'a sheet that zooms',
      zoomed(
        _opener(
          (context) => showGlassSheet<void>(
            context: context,
            source: source,
            builder: _closing,
          ),
        ),
      ),
      'Done',
    ),
    (
      'a full screen',
      _opener(
        (context) =>
            showGlassFullScreen<void>(context: context, builder: _closing),
      ),
      'Done',
    ),
    (
      'a page',
      _opener(
        (context) => Navigator.push(
          context,
          GlassPageRoute<void>(builder: _closing),
        ),
      ),
      'Done',
    ),
    (
      'a page that zooms',
      zoomed(
        _opener(
          (context) => Navigator.push(
            context,
            GlassPageRoute<void>(source: source, builder: _closing),
          ),
        ),
      ),
      'Done',
    ),
    (
      'an alert',
      _opener(
        (context) => showGlassAlert<int>(
          context: context,
          title: const Text('Sure?'),
          actions: const [GlassAlertCancel(child: Text('Cancel'))],
        ),
      ),
      'Cancel',
    ),
    (
      'an action sheet',
      _opener(
        (context) => showGlassActionSheet<int>(
          context: context,
          title: const Text('Sure?'),
          actions: const [GlassAlertAction(value: 1, child: Text('Delete'))],
        ),
      ),
      'Delete',
    ),
    (
      'a popover',
      _opener(
        (context) => showGlassPopover<void>(
          context: context,
          anchor: GlassAnchor.context(context),
          adaptation: GlassPopoverAdaptation.none,
          builder: (context) => GlassButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ),
      ),
      'Done',
    ),
    (
      'a menu',
      GlassMenuAnchor(
        menuChildren: _menu,
        builder: (_, controller, _) =>
            GlassButton(onPressed: controller.open, child: const Text('Open')),
      ),
      'Share',
    ),
    (
      'a toast',
      _opener(
        (context) => showGlassToast(
          context: context,
          duration: null,
          toast: const GlassToast(
            title: Text('Added'),
            action: GlassToastAction(
              onPressed: _nothing,
              child: Text('Undo'),
            ),
          ),
        ),
      ),
      'Undo',
    ),
  ]) {
    testWidgets('a screen reader goes back to what opened $name', (
      tester,
    ) async {
      final reader = await _host(tester, child);

      reader.perform('Open');
      await reader.settle();
      reader.perform(close);
      await reader.settle();

      expect(reader.reads, isNot(contains(close)));
      expect(reader.focus, 'Open');
      reader.dispose();
    }, variant: _platforms);
  }

  testWidgets('a screen reader goes back to the view of a context menu', (
    tester,
  ) async {
    final reader = await _host(
      tester,
      const GlassContextMenu(
        menuChildren: _menu,
        child: SizedBox(width: 100, height: 50, child: Text('Photo')),
      ),
    );

    reader.perform('Photo', SemanticsAction.longPress);
    await reader.settle();
    reader.perform('Share');
    await reader.settle();

    expect(reader.focus, 'Photo');
    reader.dispose();
  }, variant: _platforms);

  testWidgets('a screen reader goes back to the control of a menu from the '
      'sheet a row of it opened', (tester) async {
    final reader = await _host(
      tester,
      Builder(
        builder: (context) => GlassMenuAnchor(
          menuChildren: [
            GlassMenuItem(
              title: 'Filter',
              onPressed: () =>
                  showGlassSheet<void>(context: context, builder: _closing),
            ),
          ],
          builder: (_, controller, _) => GlassButton(
            onPressed: controller.open,
            child: const Text('Open'),
          ),
        ),
      ),
    );

    reader.perform('Open');
    await reader.settle();
    reader.perform('Filter');
    await reader.settle();
    expect(reader.reads, contains('Over first'));
    reader.perform('Done');
    await reader.settle();

    expect(reader.focus, 'Open');
    reader.dispose();
  }, variant: _platforms);

  testWidgets(
    'a screen reader stays where it is as a toast it is not on goes',
    (
      tester,
    ) async {
      late GlassToastEntry toast;
      final reader = await _host(
        tester,
        _opener(
          (context) => toast = showGlassToast(
            context: context,
            duration: null,
            toast: const GlassToast(title: Text('Added')),
          ),
        ),
      );

      reader.perform('Open');
      await reader.settle();
      reader.goTo('Home last');
      toast.dismiss();
      await reader.settle();

      expect(reader.reads, isNot(contains('Added')));
      expect(reader.focus, 'Home last');
      reader.dispose();
    },
    variant: _platforms,
  );

  testWidgets('a screen reader stays in a menu that is opened again as it is '
      'closed', (tester) async {
    final controller = GlassMenuController();
    final reader = await _host(
      tester,
      GlassMenuAnchor(
        controller: controller,
        menuChildren: _menu,
        builder: (_, controller, _) =>
            GlassButton(onPressed: controller.open, child: const Text('Open')),
      ),
    );

    reader.perform('Open');
    await reader.settle();
    reader.goTo('Share');
    controller
      ..close()
      ..open();
    await reader.settle();

    expect(reader.focus, 'Share');
    reader.dispose();
  }, variant: _platforms);
}
