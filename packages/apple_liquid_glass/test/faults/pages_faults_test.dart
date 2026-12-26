import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

const _icon = SizedBox.square(dimension: 24);

GlassPage<void> _page(String name) => GlassPage<void>(
  key: ValueKey(name),
  child: GlassPageScaffold(
    navigationBar: GlassNavigationBar(title: Text(name)),
    child: const SizedBox.expand(),
  ),
);

/// Holds the pages its app removes as they go, and pushes one more.
class const _Pages({
  required final AppCalls app,
  required final Widget Function(
    List<GlassPage<Object?>> pages,
    ValueChanged<GlassPage<Object?>> removed,
  )
  builder,
}) extends StatefulWidget {
  @override
  State<_Pages> createState() => _PagesState();
}

class _PagesState() extends State<_Pages> {
  List<GlassPage<Object?>> pages = const [];

  void push() => setState(() => pages = [...pages, _page('Detail')]);

  void _removed(GlassPage<Object?> page) {
    widget.app.add('removed');
    if (widget.app.ignores) return;
    setState(() => pages = [...pages]..remove(page));
  }

  @override
  Widget build(BuildContext context) => widget.builder(pages, _removed);
}

Future<void> _pushAndGoBack(WidgetTester tester) async {
  final state = tester.state<_PagesState>(find.byType(_Pages));
  // An app that kept the page has it still.
  if (state.pages.isEmpty) state.push();
  await tester.pumpMotionFrames(60);
  await tester.binding.handlePopRoute();
  await tester.pumpMotionFrames(60);
}

void main() {
  testFaults(
    Subject(
      'A tab whose app owns its pages',
      build: (app) => _Pages(
        app: app,
        builder: (pages, removed) => GlassTabScaffold(
          tabs: [
            GlassTab(
              id: 'home',
              icon: _icon,
              label: const Text('Home'),
              pages: pages,
              onDidRemovePage: removed,
              builder: (_) => const SizedBox.expand(),
            ),
            GlassTab(
              id: 'library',
              icon: _icon,
              label: const Text('Library'),
              builder: (_) => const SizedBox.expand(),
            ),
          ],
        ),
      ),
      uses: const {'back': _pushAndGoBack},
    ),
  );

  testFaults(
    Subject(
      'A split view whose app owns its pages',
      build: (app) => _Pages(
        app: app,
        builder: (pages, removed) => GlassSplitView(
          mode: GlassSplitViewMode.stacked,
          primary: const SizedBox.expand(),
          secondary: const SizedBox.expand(),
          secondaryPages: pages,
          onDidRemoveSecondaryPage: removed,
        ),
      ),
      uses: const {'back': _pushAndGoBack},
    ),
  );

  testFaults(
    Subject(
      'A tab chosen again',
      build: (app) => GlassTabScaffold(
        tabs: [
          for (final name in ['Home', 'Library'])
            GlassTab(
              id: name,
              icon: _icon,
              label: Text(name),
              onReselected: () => app.add('reselected'),
              builder: (_) => const SizedBox.expand(),
            ),
        ],
      ),
      uses: {
        'a tap': (tester) =>
            tester.tapAt(tester.getCenter(find.text('Home').last)),
      },
    ),
  );

  testFaults(
    Subject(
      "A context menu whose preview shows the app's page",
      build: (app) => GlassContextMenu(
        onClose: () => app.add('closed'),
        onPreviewPressed: (preview) => app.add('committed'),
        menuChildren: const [GlassMenuItem(title: 'First')],
        child: const SizedBox(width: 120, height: 80, child: Text('Open')),
      ),
      uses: {
        'a hold and a tap on it': (tester) async {
          final at = tester.getCenter(find.byType(GlassContextMenu));
          final finger = await tester.startGesture(at);
          await tester.pumpMotionFrames(80);
          await finger.up();
          await tester.pumpMotionFrames(40);
          await tester.tapAt(at);
          await tester.pumpMotionFrames(60);
        },
      },
    ),
  );
}
