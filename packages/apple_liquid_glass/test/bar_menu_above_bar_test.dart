// A menu of a bar button that goes along with the bar to another page: it
// stays above the bar there, for the eye, a finger and a screen reader.

import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screen_reader.dart';

const _side = 20;

Widget _icon(String name, Color color) => ColoredBox(
  key: ValueKey(name),
  color: color,
  child: SizedBox.square(dimension: _side.toDouble()),
);

/// Pages that share the buttons of their bar: a red one, and beside it one with
/// a menu that covers the red one.
final class _App(final WidgetTester tester) {
  final _navigator = GlobalKey<NavigatorState>();
  final _picture = GlobalKey();

  int pressed = 0;
  late final Offset opener;
  late final Offset beside;

  Widget _page(String title) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: Text(title),
      trailing: [
        GlassBarItem(
          key: const ValueKey('flag'),
          icon: _icon('Flag', const Color(0xFFFF0000)),
          semanticLabel: 'Flag',
          onPressed: () => pressed++,
        ),
        const GlassBarSpacer(),
        GlassBarItem(
          key: const ValueKey('mark'),
          icon: _icon('Mark', const Color(0xFF0000FF)),
          semanticLabel: 'Mark',
          menuChildren: [
            for (final row in const ['Copy', 'Move', 'Share'])
              GlassMenuItem(title: row, onPressed: () {}),
          ],
        ),
      ],
    ),
    child: const SizedBox.expand(),
  );

  Future<void> show({bool reduced = false, TextDirection? direction}) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _picture,
        child: GlassTestApp(
          navigatorKey: _navigator,
          textDirection: direction ?? TextDirection.ltr,
          builder: (context, child) => MotionTraitsOverride(
            reduceMotion: reduced,
            prefersCrossFade: reduced,
            child: child!,
          ),
          home: _page('One'),
        ),
      ),
    );
    await tester.settleMotion();
    opener = tester.getCenter(find.byKey(const ValueKey('Mark')));
    beside = tester.getCenter(find.byKey(const ValueKey('Flag')));
  }

  void push() => _navigator.currentState!.push(
    GlassPageRoute<void>(builder: (_) => _page('Two')),
  );

  void pop() => _navigator.currentState!.pop();

  /// How many pixels of the red button show with nothing over them.
  Future<int> bare() async {
    final picture =
        _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final pixels = await tester.runAsync(() async {
      final image = await picture.toImage();
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      image.dispose();
      return data!.buffer.asUint32List();
    });
    return pixels!.where((pixel) => pixel == 0xFF0000FF).length;
  }
}

void main() {
  for (final frames in [10, 12, 14, 16, 18]) {
    testWidgets('a menu that has opened for $frames frames as the next page '
        'takes its bar closes above the bar', (tester) async {
      final app = _App(tester);
      await app.show();
      expect(await app.bare(), _side * _side);
      await tester.tapAt(app.opener);
      await tester.pumpMotionFrames(frames);
      expect(await app.bare(), lessThan(_side * _side));
      app.push();
      await tester.pump(glassPumpStep);
      expect(await app.bare(), lessThan(_side * _side));
      await tester.settleMotion();
      expect(await app.bare(), _side * _side);
    });
  }

  for (final (goes, direction, reduced) in [
    for (final goes in ['push', 'pop'])
      for (final direction in TextDirection.values)
        for (final reduced in [false, true]) (goes, direction, reduced),
  ]) {
    testWidgets('a menu opened again in the middle of a $goes opens above the '
        'bar, ${direction.name}${reduced ? ', under Reduce Motion' : ''}', (
      tester,
    ) async {
      final app = _App(tester);
      await app.show(reduced: reduced, direction: direction);
      if (goes == 'pop') {
        app.push();
        await tester.settleMotion();
      }
      final reader = ScreenReader(tester);
      await tester.tapAt(app.opener);
      await tester.pumpMotionFrames(14);
      goes == 'pop' ? app.pop() : app.push();
      await tester.pumpMotionFrames(1);
      await tester.tapAt(app.opener);
      await reader.settle();

      expect(reader.reads, ['Copy', 'Move', 'Share', 'Dismiss menu']);
      expect(await app.bare(), 0);
      await tester.tapAt(app.beside);
      await reader.settle();
      expect(app.pressed, 0);
      reader.dispose();
    });
  }
}
