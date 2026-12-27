import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screen_reader.dart';

const _platforms = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

void _nothing() {}

const _menu = [
  GlassMenuItem(title: 'Copy', onPressed: _nothing),
  GlassMenuItem(title: 'Share', onPressed: _nothing),
];

Widget _page(Widget child, {List<GlassBarEntry> trailing = const []}) =>
    GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Title'),
        trailing: trailing,
      ),
      child: ListView(
        children: [
          const Text('First'),
          Align(alignment: AlignmentDirectional.centerStart, child: child),
          const Text('Last'),
        ],
      ),
    );

Widget _button(BuildContext _, GlassMenuController controller, Widget? _) =>
    GlassButton(onPressed: controller.open, child: const Text('Open'));

const _anchor = GlassMenuAnchor(menuChildren: _menu, builder: _button);

final class _Panel({super.clock}) extends PresentedProgress {
  this : super(openAnimation: Spring.snappy, leaveAnimation: Spring.snappy);

  bool _modal = true;
  bool get modal => _modal;
  set modal(bool value) {
    _modal = value;
    changed();
  }
}

Future<ScreenReader> _show(WidgetTester tester, Widget home) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(GlassTestApp(home: home));
  final reader = ScreenReader(tester);
  await reader.settle();
  return reader;
}

void main() {
  for (final (name, home, source, action)
      in <
        (
          String,
          Widget,
          String,
          SemanticsAction,
        )
      >[
        ('a menu', _page(_anchor), 'Open', SemanticsAction.tap),
        (
          'a context menu',
          _page(
            const GlassContextMenu(
              menuChildren: _menu,
              child: SizedBox(width: 100, height: 50, child: Text('Photo')),
            ),
          ),
          'Photo',
          SemanticsAction.longPress,
        ),
        (
          'the menu of a bar item',
          _page(
            const SizedBox.shrink(),
            trailing: const [
              GlassBarItem(label: Text('More'), menuChildren: _menu),
            ],
          ),
          'More',
          SemanticsAction.tap,
        ),
      ]) {
    testWidgets('a screen reader finds $name alone while it is open', (
      tester,
    ) async {
      final reader = await _show(tester, home);
      final page = reader.reads;

      reader.perform(source, action);
      final heard = <String>{};
      await reader.settle(() => heard.add(reader.reads.join(', ')));

      expect(heard, {'Copy, Share, Dismiss menu'});
      expect(reader.focus, 'Copy');

      reader.perform('Dismiss menu');
      await reader.settle(() => heard.add(reader.reads.join(', ')));

      expect(heard, {'Copy, Share, Dismiss menu', page.join(', ')});
      expect(reader.focus, source);
      reader.dispose();
    }, variant: _platforms);
  }

  testWidgets('a screen reader finds a menu alone in a sheet', (tester) async {
    final reader = await _show(
      tester,
      _page(
        Builder(
          builder: (context) => GlassButton(
            onPressed: () => showGlassSheet<void>(
              context: context,
              builder: (_) => _page(_anchor),
            ),
            child: const Text('Sheet'),
          ),
        ),
      ),
    );
    reader.perform('Sheet');
    await reader.settle();
    final sheet = reader.reads;

    reader.perform('Open');
    await reader.settle();
    expect(reader.reads, ['Copy', 'Share', 'Dismiss menu']);

    reader.perform('Copy');
    await reader.settle();
    expect(reader.reads, sheet);
    reader.dispose();
  }, variant: _platforms);

  testWidgets('a screen reader finds the page again once the control of an '
      'open menu is gone', (tester) async {
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    final reader = await _show(
      tester,
      _page(
        ValueListenableBuilder(
          valueListenable: shown,
          builder: (_, shown, _) => shown ? _anchor : const Text('Gone'),
        ),
      ),
    );
    reader.perform('Open');
    await reader.settle();

    shown.value = false;
    final heard = <String>{};
    await reader.settle(() => heard.add(reader.reads.join(', ')));

    expect(heard, {'Title, First, Gone, Last'});
    reader.dispose();
  }, variant: _platforms);

  testWidgets('a screen reader finds a presentation of an app alone while it '
      'is modal, and beside the page while it is not', (tester) async {
    final portal = PresentationPortalController();
    late _Panel panel;
    final reader = await _show(
      tester,
      _page(
        PresentationPortal(
          controller: portal,
          presentation: Presentation<void, _Panel>(
            motion: (environment) => panel = _Panel(clock: environment.clock),
            modal: (panel) => panel.modal,
            builder: (_, _) => const Center(child: Text('Panel')),
          ),
          child: const Text('Source'),
        ),
      ),
    );
    portal.present();
    await reader.settle();
    expect(reader.reads, ['Panel']);

    panel.modal = false;
    await reader.settle();
    expect(reader.reads, ['Title', 'First', 'Source', 'Panel', 'Last']);

    panel.modal = true;
    await reader.settle();
    expect(reader.reads, ['Panel']);
    reader.dispose();
  }, variant: _platforms);
}
