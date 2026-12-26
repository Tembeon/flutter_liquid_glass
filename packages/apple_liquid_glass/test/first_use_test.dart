@Tags(['macos_pixels'])
library;

// What the frame that shows something for the first time costs the UI thread,
// as counts, beside the frame that shows it again: the widgets built, the
// render objects laid out and painted, the layers in the tree, and what the
// renderer made for its glass. test/first_use.txt holds them; any change, up
// or down, fails until it is written again with UPDATE_COST=1. They run with
// the tables of cost and of work, on the pinned Flutter only.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';

import 'motion/fixtures/count_table.dart';
import 'motion/fixtures/work_meter.dart';

final _table = CountTable(
  'test/first_use.txt',
  header: [
    'What the frame that opens something costs the UI thread, the first time',
    'and the second, over a tab with a list of controls: builds layouts',
    'paints layers atlases filters pictures (atlases: glass outlines drawn;',
    'filters, pictures: what the reads of glass made).',
  ],
);

final _navigator = GlobalKey<NavigatorState>();

BuildContext get _context => _navigator.currentState!.overlay!.context;

void _pop() => _navigator.currentState!.pop();

final _menu = GlassMenuController();
final _contextMenu = GlassMenuController();
final _tabs = GlassTabController();
final _search = GlassSearchController();

/// What opens over the app, and what closes it again.
final Map<String, (void Function(), void Function())> _openings = {
  'GlassContextMenu': (_contextMenu.open, _contextMenu.close),
  'GlassMenuAnchor': (_menu.open, _menu.close),
  'GlassPageRoute': (
    () => unawaited(
      _navigator.currentState!.push(
        GlassPageRoute<void>(builder: (context) => const _Page('Pushed')),
      ),
    ),
    _pop,
  ),
  'GlassTabScaffold search': (_search.openView, _search.closeView),
  'GlassTabScaffold tab': (
    () => _tabs.selectedTab = 'two',
    () => _tabs.selectedTab = 'one',
  ),
  'showGlassActionSheet': (
    () => unawaited(
      showGlassActionSheet(
        context: _context,
        title: const Text('Save the photo?'),
        actions: const [
          GlassAlertAction(value: 'Save', child: Text('Save')),
          GlassAlertCancel(child: Text('Cancel')),
        ],
      ),
    ),
    _pop,
  ),
  'showGlassAlert': (
    () => unawaited(
      showGlassAlert(
        context: _context,
        title: const Text('Allow notifications?'),
        actions: const [
          GlassAlertAction(value: 'No', child: Text('No')),
          GlassAlertAction(
            value: 'Allow',
            isDefaultAction: true,
            child: Text('Allow'),
          ),
        ],
      ),
    ),
    _pop,
  ),
  'showGlassPopover': (
    () => unawaited(
      showGlassPopover<void>(
        context: _context,
        anchor: const GlassAnchor.rect(Rect.fromLTWH(150, 300, 60, 40)),
        adaptation: GlassPopoverAdaptation.none,
        builder: (context) => const SizedBox(
          width: 220,
          height: 180,
          child: Center(child: Text('A popover')),
        ),
      ),
    ),
    _pop,
  ),
  'showGlassSheet': (
    () => unawaited(
      showGlassSheet<void>(
        context: _context,
        detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
        builder: (context) => ListView(
          children: [
            for (var i = 0; i < 30; i++)
              SizedBox(height: 44, child: Text('Row $i')),
          ],
        ),
      ),
    ),
    _pop,
  ),
};

class const _Page(final String title, {final bool menus = false})
    extends StatelessWidget {
  static List<GlassMenuEntry> get _entries => [
    for (final title in ['Copy', 'Paste', 'Rename', 'Move', 'Share'])
      GlassMenuItem(title: title, onPressed: () {}),
  ];

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(largeTitle: Text(title)),
    child: GlassContentScroll(
      child: ListView(
        children: [
          if (menus) ...[
            GlassMenuAnchor(
              controller: _menu,
              menuChildren: _entries,
              builder: (context, controller, child) => GlassButton(
                onPressed: controller.open,
                child: const Text('More'),
              ),
            ),
            GlassContextMenu(
              controller: _contextMenu,
              menuChildren: _entries,
              child: const SizedBox(
                height: 80,
                child: ColoredBox(color: Color(0xFF3478F6)),
              ),
            ),
          ],
          GlassListSection(
            children: [
              for (var i = 0; i < 8; i++)
                GlassListRow(
                  title: Text('Row $i'),
                  accessories: [
                    GlassListAccessory.custom(
                      GlassSwitch(value: i.isEven, onChanged: (_) {}),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

Widget _app() => WidgetsApp(
  color: const Color(0xFF000000),
  navigatorKey: _navigator,
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, page) => GlassScope(child: page!),
  home: GlassTabScaffold(
    controller: _tabs,
    search: GlassTabBarSearch(controller: _search),
    searchBuilder: (context) => const _Page('Search'),
    tabs: [
      for (final id in const ['one', 'two'])
        GlassTab(
          id: id,
          icon: const SizedBox.square(dimension: 24),
          label: Text(id),
          builder: (context) => _Page(id, menus: id == 'one'),
        ),
    ],
  ),
);

void main() {
  setUpAll(precacheGlass);
  setUp(() => debugLiquidGlassReadsCopies = true);

  for (final MapEntry(key: name, value: (open, close)) in _openings.entries) {
    testWidgets('$name opened for the first time and again', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      _tabs.selectedTab = 'one';
      var filters = 0;
      var pictures = 0;
      void hear(LiquidGlassFrameReport report) {
        filters += report.filtersBuilt;
        pictures += report.picturesRecorded;
      }

      LiquidGlassFrameReports.addListener(hear);
      addTearDown(() => LiquidGlassFrameReports.removeListener(hear));
      await tester.pumpWidget(_app());
      await tester.settleMotion();
      final meter = WorkMeter(
        counters: [
          () => FlutterGpuGeometryRenderer.debugTotalRenderCount,
          () => filters,
          () => pictures,
        ],
      )..start();
      try {
        for (final time in const ['first', 'again']) {
          open();
          await meter.pump(tester);
          final row = meter.take();
          // The frames are one: the column would say nothing.
          _table['$name $time'] = row.substring(0, row.lastIndexOf(' '));
          await tester.settleMotion();
          close();
          await tester.settleMotion();
        }
      } finally {
        meter.stop();
      }
    });
  }

  tearDownAll(_table.check);
}
