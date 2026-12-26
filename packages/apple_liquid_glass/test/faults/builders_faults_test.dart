import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/widgets.dart' show InputRegion;
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

/// Widgets that build a part of the app's, which throws or gives a box, each
/// telling the app when it is used, and what is done with them.
final _built =
    <
      String,
      (
        Widget Function(Widget Function() part, AppCalls app),
        Future<void> Function(WidgetTester tester),
      )
    >{
      'a button': (
        (part, app) => GlassButton(
          onPressed: () => app.add('pressed'),
          style: GlassButtonStyle(builder: (_, _) => part()),
          child: const Text('Press'),
        ),
        _tap,
      ),
      'a switch': (
        (part, app) => GlassSwitch(
          value: false,
          style: GlassSwitchStyle(builder: (_, _) => part()),
          onChanged: (_) => app.add('changed'),
        ),
        _tap,
      ),
      'a slider': (
        (part, app) => GlassSlider(
          value: 0.5,
          style: GlassSliderStyle(builder: (_, _) => part()),
          onChanged: (_) => app.add('changed'),
        ),
        _drag,
      ),
      'an item of a selector': (
        (part, app) => SizedBox(
          width: 300,
          height: 36,
          child: RawGlassSelector(
            itemCount: 3,
            selectedIndex: 1,
            itemLabels: const ['Day', 'Week', 'Month'],
            onChanged: (_) => app.add('changed'),
            itemBuilder: (_, item) => part(),
            builder: (context, details) => details.items(),
          ),
        ),
        _drag,
      ),
      'a page control': (
        (part, app) => GlassPageControl(
          count: 5,
          page: 2,
          style: GlassPageControlStyle(builder: (_, _) => part()),
          onChanged: (_) => app.add('changed'),
        ),
        _drag,
      ),
      'swipe actions': (
        (part, app) => GlassSwipeActions(
          style: GlassSwipeActionsStyle(builder: (_, _) => part()),
          trailing: [
            GlassSwipeAction(
              title: 'Flag',
              onPressed: () => app.add('pressed'),
            ),
          ],
          child: const GlassListRow(title: Text('Message')),
        ),
        (tester) =>
            _pull(tester, const Offset(300, 437), const Offset(-280, 0)),
      ),
      'a wheel': (
        (part, app) => SizedBox(
          width: 100,
          height: 200,
          child: RawGlassWheel(
            itemCount: 12,
            looping: true,
            value: 4,
            rowLabel: (row) => '$row',
            rowBuilder: (_, _) => part(),
            onChanged: (_) => app.add('changed'),
          ),
        ),
        (tester) => _pull(tester, const Offset(201, 437), const Offset(0, -40)),
      ),
      'a weekday of a calendar': (
        (part, app) => GlassDatePicker(
          value: DateTime(2026, 10, 3),
          today: DateTime(2026, 10, 3),
          style: GlassDatePickerStyle(weekdayBuilder: (_, _) => part()),
          onChanged: (_) => app.add('changed'),
        ),
        (tester) async {
          // The weekdays take their calendar with them.
          final day = find.text('15');
          if (day.evaluate().isEmpty) return;
          await tester.tapAt(tester.getCenter(day));
        },
      ),
      'a row of a list': (
        (part, app) => CustomScrollView(
          slivers: [
            GlassSliverListSection(
              itemCount: 3,
              itemBuilder: (_, i) => i == 1
                  ? part()
                  : GlassListRow(
                      title: Text('Row $i'),
                      onPressed: () => app.add('pressed'),
                    ),
            ),
          ],
        ),
        (tester) => tester.tapAt(tester.getCenter(find.text('Row 0'))),
      ),
      'a page of a view': (
        (part, app) => SizedBox(
          height: 300,
          child: GlassPageView.builder(
            itemCount: 3,
            itemBuilder: (_, i) => i == 1 ? part() : Text('Page $i'),
            onPageChanged: (_) => app.add('changed'),
          ),
        ),
        (tester) async {
          await _pull(tester, const Offset(300, 437), const Offset(-250, 0));
          await tester.pumpMotionFrames(60);
          await _pull(tester, const Offset(100, 437), const Offset(250, 0));
        },
      ),
      'the spinner of a refresh': (
        (part, app) => CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            RawGlassSliverRefreshControl(
              extent: 60,
              builder: (_, _) => part(),
              onRefresh: () async => app.add('refreshed'),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 300)),
          ],
        ),
        (tester) => _pull(tester, const Offset(201, 150), const Offset(0, 600)),
      ),
      "a menu's row": (
        (part, app) => GlassMenuAnchor(
          onClose: () => app.add('closed'),
          style: GlassMenuStyle(rowBuilder: (_, _) => part()),
          menuChildren: [
            GlassMenuItem(title: 'First', onPressed: () => app.add('pressed')),
          ],
          builder: (context, controller, _) => GlassButton(
            onPressed: controller.open,
            child: const Text('Open'),
          ),
        ),
        _openAndClose,
      ),
      "a menu's own widget": (
        (part, app) => GlassMenuAnchor(
          onClose: () => app.add('closed'),
          menuChildren: [
            GlassMenuItem(title: 'First', onPressed: () => app.add('pressed')),
            GlassMenuWidget(height: 44, builder: (_) => part()),
          ],
          builder: (context, controller, _) => GlassButton(
            onPressed: controller.open,
            child: const Text('Open'),
          ),
        ),
        _openAndClose,
      ),
      "a context menu's preview": (
        (part, app) => GlassContextMenu(
          onClose: () => app.add('closed'),
          previewBuilder: (_) => part(),
          menuChildren: [
            GlassMenuItem(title: 'First', onPressed: () => app.add('pressed')),
          ],
          child: const SizedBox(width: 120, height: 80, child: Text('Open')),
        ),
        _holdAndClose,
      ),
      "a context menu's accessory": (
        (part, app) => GlassContextMenu(
          onClose: () => app.add('closed'),
          accessoryBuilder: (_) => part(),
          menuChildren: [
            GlassMenuItem(title: 'First', onPressed: () => app.add('pressed')),
          ],
          child: const SizedBox(width: 120, height: 80, child: Text('Open')),
        ),
        _holdAndClose,
      ),
      'a sheet': (
        (part, app) => _shows(
          (context) => showGlassSheet<void>(
            context: context,
            onDismissed: () => app.add('dismissed'),
            builder: (_) => part(),
          ),
        ),
        _openAndClose,
      ),
      "a sheet's background": (
        (part, app) => _shows(
          (context) => showGlassSheet<void>(
            context: context,
            style: GlassSheetStyle(backgroundBuilder: (_, _) => part()),
            onDismissed: () => app.add('dismissed'),
            builder: (_) => const Text('Content'),
          ),
        ),
        _openAndClose,
      ),
      "a sheet's detent": (
        (part, app) => _shows(
          (context) => showGlassSheet<void>(
            context: context,
            detents: [
              GlassSheetDetent.custom((_) {
                part();
                return 300;
              }),
            ],
            onDismissed: () => app.add('dismissed'),
            builder: (_) => const Text('Content'),
          ),
        ),
        _openAndClose,
      ),
      'a popover': (
        (part, app) => _shows(
          (context) => showGlassPopover<void>(
            context: context,
            anchor: GlassAnchor.context(context),
            adaptation: GlassPopoverAdaptation.none,
            onDismissed: () => app.add('dismissed'),
            builder: (_) => part(),
          ),
        ),
        _openAndClose,
      ),
      'a full screen': (
        (part, app) => _shows(
          (context) => showGlassFullScreen<void>(
            context: context,
            onDismissed: () => app.add('dismissed'),
            builder: (_) => part(),
          ),
        ),
        (tester) async {
          await tester.tapAt(tester.getCenter(find.text('Open')));
          await tester.pumpMotionFrames(60);
          await tester.binding.handlePopRoute();
        },
      ),
      'an alert': (
        (part, app) => _shows(
          (context) => showGlassAlert(
            context: context,
            title: const Text('Alert'),
            style: GlassAlertStyle(builder: (_, _) => part()),
            onDismissed: () => app.add('dismissed'),
            actions: const [GlassAlertCancel(child: Text('Cancel'))],
          ),
        ),
        _openAndClose,
      ),
      'a toast': (
        (part, app) => GlassToaster(
          child: _shows(
            (context) {
              app.add('shown');
              showGlassToast(
                context: context,
                duration: const Duration(milliseconds: 500),
                toast: part(),
              );
            },
          ),
        ),
        (tester) => tester.tapAt(tester.getCenter(find.text('Open'))),
      ),
      'a pushed page': (
        (part, app) => _shows(
          (context) => unawaited(
            Navigator.of(context)
                .push(GlassPageRoute<void>(builder: (_) => part()))
                .then((_) => app.add('popped')),
          ),
        ),
        (tester) async {
          await tester.tapAt(tester.getCenter(find.text('Open')));
          await tester.pumpMotionFrames(60);
          await tester.binding.handlePopRoute();
        },
      ),
      'a tab': (
        (part, app) => GlassTabScaffold(
          tabs: [
            GlassTab(
              id: 'home',
              icon: const SizedBox.square(dimension: 24),
              label: const Text('Home'),
              onReselected: () => app.add('reselected'),
              builder: (_) => part(),
            ),
            GlassTab(
              id: 'library',
              icon: const SizedBox.square(dimension: 24),
              label: const Text('Library'),
              builder: (_) => const SizedBox.expand(),
            ),
          ],
        ),
        (tester) async {
          await tester.tapAt(tester.getCenter(find.text('Library').last));
          await tester.pumpMotionFrames(60);
          await tester.tapAt(tester.getCenter(find.text('Home').last));
          await tester.pumpMotionFrames(60);
          await tester.tapAt(tester.getCenter(find.text('Home').last));
        },
      ),
    };

Widget _shows(void Function(BuildContext context) show) => Align(
  alignment: const Alignment(0, -0.8),
  child: Builder(
    builder: (context) =>
        GlassButton(onPressed: () => show(context), child: const Text('Open')),
  ),
);

Future<void> _tap(WidgetTester tester) =>
    tester.tapAt(tester.getCenter(find.byType(InputRegion).last));

Future<void> _drag(WidgetTester tester) => _pull(
  tester,
  tester.getCenter(find.byType(InputRegion).first),
  const Offset(80, 0),
);

Future<void> _pull(WidgetTester tester, Offset from, Offset by) async {
  final finger = await tester.startGesture(from);
  await tester.pumpMotionFrames(4);
  for (var i = 0; i < 20; i++) {
    await finger.moveBy(by / 20);
    await tester.pumpMotionFrames(1);
  }
  await finger.up();
}

Future<void> _holdAndClose(WidgetTester tester) async {
  final finger = await tester.startGesture(tester.getCenter(find.text('Open')));
  await tester.pumpMotionFrames(80);
  await finger.up();
  await tester.pumpMotionFrames(40);
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
}

Future<void> _openAndClose(WidgetTester tester) async {
  await tester.tapAt(tester.getCenter(find.text('Open')));
  await tester.pumpMotionFrames(80);
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
}

void main() {
  for (final MapEntry(key: name, value: (build, use)) in _built.entries) {
    testWidgets('$name whose builder throws leaves nothing up or moving, and '
        'works once it builds', (tester) async {
      Widget Function(AppCalls app) broken(ValueGetter<bool> isBroken) =>
          (app) => build(
            () => isBroken()
                ? throw const InjectedError('builder')
                : const SizedBox(width: 40, height: 16),
            app,
          );
      final sound = await runTwice(tester, broken(() => false), use);
      expect(sound.errors, isEmpty);
      expect(sound.second, isNotEmpty, reason: 'the use calls no app');
      var fails = true;
      final mended = await runTwice(
        tester,
        broken(() => fails),
        use,
        between: () => fails = false,
      );
      expect(mended.errors, isNotEmpty);
      expect(mended.errors.toSet(), {'the app failed in "builder"'});
      expect(mended.second, sound.second);
      expect(mended.leftAgain, sound.leftAgain);
    });
  }
}
