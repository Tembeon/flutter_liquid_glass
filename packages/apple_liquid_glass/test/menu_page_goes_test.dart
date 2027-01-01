// The menu of a control on a page, and that of the page's title, as the page
// starts to go: popped, or under another page that comes over it. An open one
// goes with it, and none opens on it for a touch from before.
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

/// Where a page of the stage holds its menu.
enum _Holder() {
  button,
  context,
  popUp,
  title,
}

/// The way the page goes.
enum _Leave() {
  popped,
  covered,
}

double _shown(GlassContinuityProbe probe, String text) {
  final opacity = RegExp(r'opacity ([\d.]+)');
  return probe.drawn
      .where((line) => line.startsWith('"$text"'))
      .map((line) => double.parse(opacity.firstMatch(line)![1]!))
      .fold(0, (most, one) => one > most ? one : most);
}

final class _Stage(
  final WidgetTester tester, {
  required final _Holder holder,
  final TextDirection direction = TextDirection.ltr,
  final bool reduced = false,
  final bool nested = false,
  final bool accessory = false,
  final VoidCallback? onRow,
  final bool keepsMenuOpen = false,
  final Route<void> Function(Widget page) route = _glass,
}) {
  static Route<void> _glass(Widget page) =>
      GlassPageRoute<void>(builder: (_) => page);

  final navigator = GlobalKey<NavigatorState>();
  final root = GlobalKey<NavigatorState>();
  final log = <String>[];

  late final List<GlassMenuEntry> _rows = [
    GlassMenuItem(
      title: 'Rename',
      keepsMenuOpen: keepsMenuOpen,
      onPressed: onRow ?? () {},
    ),
  ];

  Widget _control() => switch (holder) {
    _Holder.button => GlassMenuAnchor(
      onOpen: () => log.add('opened'),
      onClose: () => log.add('closed'),
      menuChildren: _rows,
      builder: (_, controller, _) => GlassButton(
        onPressed: controller.open,
        child: const Text('Holder'),
      ),
    ),
    _Holder.context => GlassContextMenu(
      onOpen: () => log.add('opened'),
      onClose: () => log.add('closed'),
      accessoryBuilder: accessory ? (_) => const Text('Accessory') : null,
      menuChildren: _rows,
      child: const SizedBox(
        width: 200,
        height: 60,
        child: Center(child: Text('Holder')),
      ),
    ),
    _Holder.popUp => GlassPopUpButton<String>(
      value: 'Holder',
      onChanged: (_) {},
      menuChildren: const [
        GlassPopUpItem(value: 'Holder', title: 'Holder'),
        GlassPopUpItem(value: 'Rename', title: 'Rename'),
      ],
    ),
    _Holder.title => const Text('Content'),
  };

  Widget page(int depth) {
    final titled = depth == 1 && holder == _Holder.title;
    return GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text(titled ? 'Holder' : 'Page $depth'),
        titleMenu: titled ? _rows : null,
      ),
      child: Center(child: depth == 1 ? _control() : Text('Content $depth')),
    );
  }

  Widget _navigator() => Navigator(
    key: navigator,
    onGenerateInitialRoutes: (_, _) => [
      for (final depth in [0, 1]) route(page(depth)),
    ],
  );

  Future<void> pump() async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: Directionality(
          textDirection: direction,
          child: MotionTraitsOverride(
            reduceMotion: reduced,
            prefersCrossFade: reduced,
            child: nested
                ? Navigator(
                    key: root,
                    onGenerateInitialRoutes: (_, _) => [
                      GlassPageRoute<void>(builder: (_) => page(0)),
                      GlassPageRoute<void>(builder: (_) => _navigator()),
                    ],
                  )
                : _navigator(),
          ),
        ),
      ),
    );
    await tester.settleMotion();
  }

  Finder get holderText => find.text('Holder').hitTestable();

  Future<void> open() async {
    holder == _Holder.context
        ? await tester.longPress(holderText)
        : await tester.tap(holderText);
    await tester.settleMotion();
    expect(find.text('Rename'), findsOneWidget);
  }

  void leave(_Leave how, {bool around = false}) {
    final state = (around ? root : navigator).currentState!;
    switch (how) {
      case _Leave.popped:
        state.pop();
      case _Leave.covered:
        state.push(route(page(2))).ignore();
    }
  }
}

void main() {
  // The menu goes as a fade of 0.35 seconds that begins with the page's way,
  // which takes longer, and its control comes back by as much. The view a
  // context menu holds is back at once under its picture. Over a page that
  // comes under it, in a navigator of its own, the menu goes faster, as what an
  // item of it opens has it go.
  Future<void> expectGoes(_Stage stage, {bool over = false}) async {
    final probe = GlassContinuityProbe(stage.tester)..sample();
    var before = _shown(probe, 'Rename');
    expect(before, 1);
    for (var frame = 1; frame <= 24; frame++) {
      await probe.pump(1);
      final now = _shown(probe, 'Rename');
      expect(
        now,
        inInclusiveRange(before - (over ? 0.3 : 0.12), before),
        reason: '$frame',
      );
      if (frame == (over ? 6 : 12)) expect(now, lessThan(over ? 0.2 : 0.5));
      before = now;
    }
    expect(before, lessThan(0.05));
    await stage.tester.settleMotion();
    expect(find.text('Rename'), findsNothing);
    expect(
      probe.takeJumps().where(
        (jump) =>
            // How a page of Material comes and goes is Flutter's.
            !jump.widget.contains('_PageTransitionsThemeTransitions') &&
            (stage.holder != _Holder.context ||
                jump.value != 'appears' ||
                !jump.widget.startsWith('"Holder"')),
      ),
      isEmpty,
    );
  }

  for (final holder in _Holder.values) {
    for (final how in _Leave.values) {
      for (final (variant, direction, reduced) in [
        ('', TextDirection.ltr, false),
        (', right to left', TextDirection.rtl, false),
        (', under Reduce Motion', TextDirection.ltr, true),
      ]) {
        final name =
            'the menu of a ${holder.name} on a page that is '
            '${how.name}$variant';

        testWidgets('$name fades out as the page goes', (tester) async {
          final stage = _Stage(
            tester,
            holder: holder,
            direction: direction,
            reduced: reduced,
          );
          await stage.pump();
          await stage.open();
          stage
            ..log.clear()
            ..leave(how);
          await expectGoes(stage, over: how == _Leave.covered);
          expect(stage.log, [
            if (holder case _Holder.button || _Holder.context) 'closed',
          ]);
          final focused = FocusManager.instance.primaryFocus!.context!;
          expect(ModalRoute.of(focused)!.isCurrent, isTrue);
        });

        testWidgets('$name does not open for a touch from before', (
          tester,
        ) async {
          final stage = _Stage(
            tester,
            holder: holder,
            direction: direction,
            reduced: reduced,
          );
          await stage.pump();
          final touch = await tester.startGesture(
            tester.getCenter(stage.holderText),
          );
          await tester.pump(const Duration(milliseconds: 60));
          if (holder != _Holder.context) await touch.up();
          stage.leave(how);
          for (var frame = 0; frame < 120; frame++) {
            await tester.pump(glassPumpStep);
            expect(find.text('Rename'), findsNothing, reason: 'frame $frame');
          }
          if (holder == _Holder.context) await touch.up();
          await tester.settleMotion();
          expect(stage.log, isEmpty);
        });
      }
    }
  }

  for (final how in _Leave.values) {
    testWidgets('a menu goes with the page around its navigator that is '
        '${how.name}', (tester) async {
      final stage = _Stage(tester, holder: _Holder.button, nested: true);
      await stage.pump();
      await stage.open();
      stage.leave(how, around: true);
      await expectGoes(stage, over: how == _Leave.covered);
    });
  }

  testWidgets('a menu goes with the page of a Material route', (tester) async {
    final stage = _Stage(
      tester,
      holder: _Holder.button,
      route: (page) => MaterialPageRoute<void>(builder: (_) => page),
    );
    await stage.pump();
    await stage.open();
    stage.leave(_Leave.covered);
    await expectGoes(stage, over: true);
  });

  testWidgets('a page that a row of its own menu opens takes a menu along that '
      'the row keeps open', (tester) async {
    late final _Stage stage;
    stage = _Stage(
      tester,
      holder: _Holder.button,
      keepsMenuOpen: true,
      onRow: () => stage.leave(_Leave.covered),
    );
    await stage.pump();
    await stage.open();
    await tester.tap(find.text('Rename'));
    await tester.settleMotion();
    expect(find.text('Rename'), findsNothing);
    expect(find.text('Content 2'), findsOneWidget);
  });

  testWidgets('a menu whose row opens a page closes into its button', (
    tester,
  ) async {
    late final _Stage stage;
    stage = _Stage(
      tester,
      holder: _Holder.button,
      onRow: () => stage.leave(_Leave.covered),
    );
    await stage.pump();
    await stage.open();
    await tester.tap(find.text('Rename'));
    final probe = GlassContinuityProbe(tester)..sample();
    var narrow = false;
    for (var frame = 0; frame < 60; frame++) {
      await probe.pump(1);
      if (find.text('Rename').evaluate().isEmpty) break;
      narrow |= tester.getRect(find.text('Rename')).width < 20;
    }
    expect(narrow, isTrue);
  });

  testWidgets('a menu stays open under a dialog', (tester) async {
    final stage = _Stage(tester, holder: _Holder.button);
    await stage.pump();
    await stage.open();
    showGlassAlert<Object>(
      context: stage.navigator.currentContext!,
      title: const Text('Alert'),
    ).ignore();
    await tester.settleMotion();
    expect(find.text('Alert'), findsOneWidget);
    expect(find.text('Rename'), findsOneWidget);
  });

  for (final how in _Leave.values) {
    testWidgets('the accessory of a context menu fades above its preview, '
        'which goes along with the page that is ${how.name}', (tester) async {
      final stage = _Stage(tester, holder: _Holder.context, accessory: true);
      await stage.pump();
      await stage.open();
      Rect shown(String text) => MatrixUtils.transformRect(
        tester.renderObject(find.text(text).last).getTransformTo(null),
        Offset.zero & tester.getSize(find.text(text).last),
      );
      final beside = shown('Accessory').center - shown('Holder').center;
      stage.leave(how);
      final probe = GlassContinuityProbe(tester)..sample();
      for (var frame = 1; frame <= 24; frame++) {
        await probe.pump(1);
        expect(
          shown('Accessory').center - shown('Holder').center,
          // The preview comes back to the size of the held view meanwhile.
          offsetMoreOrLessEquals(beside, epsilon: 20),
          reason: '$frame',
        );
      }
      expect(shown('Holder').center.dx, isNot(closeTo(201, 50)));
      expect(_shown(probe, 'Accessory'), lessThan(0.05));
      await probe.pump(60);
      expect(
        probe.takeJumps().where((jump) => jump.widget.contains('Accessory')),
        isEmpty,
      );
    });
  }

  testWidgets('the menu of a page that comes back opens again', (tester) async {
    for (final holder in _Holder.values) {
      final stage = _Stage(tester, holder: holder);
      await stage.pump();
      await stage.open();
      stage.leave(_Leave.covered);
      await tester.pumpMotionFrames(10);
      stage.navigator.currentState!.pop();
      await tester.settleMotion();
      expect(find.text('Rename'), findsNothing);
      await stage.open();
      await tester.pumpWidget(const SizedBox());
      await tester.settleMotion();
    }
  });

  testWidgets('a button pressed on a page that comes back rises under the '
      'finger while its menu still fades', (tester) async {
    final stage = _Stage(tester, holder: _Holder.button);
    await stage.pump();
    final button = tester.getCenter(stage.holderText);
    double width() {
      final box = tester.renderObject<RenderBox>(find.text('Holder'));
      return MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      ).width;
    }

    final rest = width();
    await stage.open();
    stage.leave(_Leave.covered);
    await tester.pumpMotionFrames(2);
    stage.navigator.currentState!.pop();
    await tester.pumpMotionFrames(20);
    expect(find.text('Rename'), findsOneWidget);
    final probe = GlassContinuityProbe(tester)..sample();
    final finger = await tester.startGesture(button);
    final widths = [rest];
    for (var i = 0; i < 12; i++) {
      await probe.pump(1);
      widths.add(width());
    }
    expect(widths[6], greaterThan(rest * 1.05));
    expect(widths.last, greaterThan(rest * 1.12));
    for (final (i, now) in widths.indexed.skip(1)) {
      expect((now - widths[i - 1]).abs(), lessThan(4), reason: 'frame $i');
    }
    expect(probe.takeJumps(), isEmpty);
    await finger.up();
    await tester.settleMotion();
  });
}
