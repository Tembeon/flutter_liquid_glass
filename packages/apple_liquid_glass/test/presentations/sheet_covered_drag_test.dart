import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _detents = [
  GlassSheetDetent.height(76),
  GlassSheetDetent.medium,
  GlassSheetDetent.large,
];

void main() {
  final app = GlobalKey<NavigatorState>();
  final tab = GlobalKey<NavigatorState>();
  final page = GlobalKey();
  final inSheet = GlobalKey();
  final source = MotionSource();
  final menu = GlassMenuController();
  late GlassSheetController sheet;

  BuildContext context() => inSheet.currentContext!;

  // What comes over the sheet.
  final covers = <String, VoidCallback>{
    'a full screen page': () => showGlassFullScreen<void>(
      context: context(),
      builder: (_) => const SizedBox.expand(),
    ).ignore(),
    'a full screen page that grew out of its source': () =>
        showGlassFullScreen<void>(
          context: context(),
          source: source,
          builder: (_) => const SizedBox.expand(),
        ).ignore(),
    'a page': () =>
        Navigator.of(context())
            .push(GlassPageRoute<void>(builder: (_) => const SizedBox.expand()))
            .ignore(),
    'a page over the whole app': () => app.currentState!
        .push(GlassPageRoute<void>(builder: (_) => const SizedBox.expand()))
        .ignore(),
    'another sheet': () => showGlassSheet<void>(
      context: context(),
      detents: const [GlassSheetDetent.medium],
      builder: (_) => const SizedBox.expand(),
    ).ignore(),
    'another sheet that leaves the page live': () => showGlassSheet<void>(
      context: context(),
      detents: const [GlassSheetDetent.medium],
      largestUndimmedDetent: GlassSheetDetent.medium,
      builder: (_) => const SizedBox.expand(),
    ).ignore(),
    'an alert': () => showGlassAlert<int>(
      context: context(),
      title: const Text('Alert'),
      actions: const [GlassAlertAction(value: 1, child: Text('OK'))],
    ).ignore(),
    'the open menu of its content': menu.open,
  };

  Future<double> present(WidgetTester tester, PresentationLevel level) async {
    GlassTestWindows.iPhone.apply(tester);
    sheet = GlassSheetController();
    addTearDown(sheet.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: app,
        home: Navigator(
          key: tab,
          onGenerateRoute: (settings) => GlassPageRoute<void>(
            settings: settings,
            builder: (_) =>
                ColoredBox(key: page, color: const Color(0xFFFFFFFF)),
          ),
        ),
      ),
    );
    showGlassSheet<void>(
      context: tab.currentState!.context,
      level: level,
      controller: sheet,
      detents: _detents,
      initialDetent: GlassSheetDetent.medium,
      largestUndimmedDetent: GlassSheetDetent.large,
      isDismissible: false,
      builder: (_) => Stack(
        key: inSheet,
        alignment: Alignment.center,
        children: [
          MotionSourceBox(
            source: source,
            child: const SizedBox.square(dimension: 60),
          ),
          GlassMenuAnchor(
            controller: menu,
            menuChildren: const [
              GlassMenuItem(title: 'One'),
              GlassMenuItem(title: 'Two'),
            ],
            child: const Text('Menu'),
          ),
        ],
      ),
    ).ignore();
    await tester.settleMotion();
    return sheet.rect.value!.top;
  }

  Future<void> drag(WidgetTester tester, double top) async {
    final finger = await tester.startGesture(Offset(200, top - 96));
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(0, 12.6));
      await tester.pump(glassPumpStep);
    }
    await finger.up();
    await tester.settleMotion();
  }

  for (final level in PresentationLevel.values) {
    testWidgets('a drag on the page above a sheet of the ${level.name} picks '
        'it up', (tester) async {
      final top = await present(tester, level);
      await drag(tester, top);
      expect(sheet.rect.value!.top, greaterThan(top + 100));
    });

    testWidgets('a touch above a sheet of the ${level.name} finds the page '
        'before the sheet', (tester) async {
      final top = await present(tester, level);
      expect(
        tester.hitTestOnBinding(Offset(200, top - 96)).path.first.target,
        same(page.currentContext!.findRenderObject()),
      );
    });

    for (final MapEntry(key: name, value: cover) in covers.entries) {
      testWidgets('a drag on $name over a sheet of the ${level.name} that '
          'leaves the page live does not move it', (tester) async {
        final top = await present(tester, level);
        cover();
        await tester.settleMotion();
        final detent = sheet.detent;
        await drag(tester, top);
        expect(sheet.detent, detent);
      });
    }
  }
}
