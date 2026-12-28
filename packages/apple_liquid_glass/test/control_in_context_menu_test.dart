import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _control = Key('control');
const _card = Key('card');

/// A control of a card, the finger's way over it and what it says of itself.
enum _Held({
  /// Where on its width the finger lands, from its leading end.
  required final double at,

  /// How far the finger goes toward the trailing end.
  required final double travel,
}) {
  selector(at: 1 / 6, travel: 180),
  segmented(at: 1 / 6, travel: 180),
  toggle(at: 0.3, travel: 60),
  slider(at: 0.2, travel: 180),
  stepper(at: 0.25, travel: 60),
  pageControl(at: 0.5, travel: 60),
  button(at: 0.1, travel: 60);

  Widget build(Object? value, ValueChanged<Object?> onChanged) =>
      switch (this) {
        selector => RawGlassSelector(
          key: _control,
          itemCount: 3,
          selectedIndex: value as int? ?? 0,
          onChanged: onChanged,
          itemBuilder: (_, item) => SizedBox(
            key: ValueKey(item.index),
            width: 100,
            height: 40,
          ),
          builder: (_, details) => details.items(),
        ),
        segmented => GlassSegmentedControl<int>(
          key: _control,
          segments: const [
            GlassSegment(value: 0, label: Text('A')),
            GlassSegment(value: 1, label: Text('B')),
            GlassSegment(value: 2, label: Text('C')),
          ],
          value: value as int? ?? 0,
          onChanged: onChanged,
        ),
        toggle => GlassSwitch(
          key: _control,
          value: value as bool? ?? false,
          onChanged: onChanged,
        ),
        slider => GlassSlider(
          key: _control,
          value: value as double? ?? 0.2,
          onChanged: onChanged,
        ),
        stepper => GlassStepper(
          key: _control,
          value: value as double? ?? 0,
          min: -10,
          max: 10,
          onChanged: onChanged,
        ),
        pageControl => GlassPageControl(
          key: _control,
          count: 5,
          page: value as int? ?? 0,
          onChanged: onChanged,
        ),
        button => GlassButton(
          key: _control,
          onPressed: () => onChanged((value as int? ?? 0) + 1),
          child: const SizedBox(width: 200, child: Text('Reply')),
        ),
      };
}

typedef _Outcome = ({Object? value, double cardMoved, bool menuOpened});

void main() {
  late List<Object?> values;
  late bool opened;

  Future<void> pump(
    WidgetTester tester,
    _Held held, {
    bool menu = true,
    bool menuOutside = false,
    bool scrolls = false,
    bool inSheet = false,
    bool swipes = true,
    TextDirection direction = TextDirection.ltr,
  }) async {
    const GlassTestWindow(
      '400 x 800',
      size: Size(400, 800),
      devicePixelRatio: 1,
    ).apply(tester);
    values = [];
    opened = false;
    Widget withMenu(Widget child) => GlassContextMenu(
      onOpen: () => opened = true,
      menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
      child: child,
    );
    final page = StatefulBuilder(
      builder: (context, setState) {
        Widget card = Container(
          key: _card,
          width: 400,
          padding: const EdgeInsets.all(20),
          color: const Color(0xFFDDDDDD),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Card'),
              held.build(
                values.lastOrNull,
                (value) => setState(() => values.add(value)),
              ),
            ],
          ),
        );
        if (menu && !menuOutside) card = withMenu(card);
        if (swipes) {
          card = GlassSwipeActions(
            leading: [GlassSwipeAction(title: 'Pin', onPressed: () {})],
            trailing: [GlassSwipeAction(title: 'Delete', onPressed: () {})],
            child: card,
          );
        }
        if (menu && menuOutside) card = withMenu(card);
        return scrolls
            ? ListView(children: [card, const SizedBox(height: 2000)])
            : Align(alignment: Alignment.topCenter, child: card);
      },
    );
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(
        key: UniqueKey(),
        navigatorKey: navigator,
        textDirection: direction,
        home: inSheet ? const SizedBox.expand() : page,
      ),
    );
    if (inSheet) {
      showGlassSheet<void>(
        context: navigator.currentContext!,
        builder: (_) => page,
      ).ignore();
      await tester.pump();
    }
    await tester.settleMotion();
  }

  Offset landing(WidgetTester tester, _Held held, TextDirection direction) {
    final rect = tester.getRect(find.byKey(_control));
    final along = rect.width * held.at;
    return switch (direction) {
      TextDirection.ltr => Offset(rect.left + along, rect.center.dy),
      TextDirection.rtl => Offset(rect.right - along, rect.center.dy),
    };
  }

  Future<_Outcome> drag(
    WidgetTester tester,
    _Held held, {
    required double step,
    TextDirection direction = TextDirection.ltr,
  }) async {
    double left() => tester.getTopLeft(find.byKey(_card)).dx;
    final from = left();
    var moved = 0.0;
    final finger = await tester.startGesture(landing(tester, held, direction));
    await tester.pump(const Duration(milliseconds: 32));
    for (var gone = 0.0; gone < held.travel; gone += step) {
      await finger.moveBy(
        Offset(direction == TextDirection.ltr ? step : -step, 0),
      );
      await tester.pump(const Duration(milliseconds: 16));
      if ((left() - from).abs() > moved.abs()) moved = left() - from;
    }
    await finger.up();
    await tester.settleMotion();
    return (value: values.lastOrNull, cardMoved: moved, menuOpened: opened);
  }

  for (final held in _Held.values) {
    testWidgets('${held.name}: a drag that begins on a control stays with it, '
        'as without the menu around it', (tester) async {
      for (final direction in TextDirection.values) {
        for (final scrolls in [false, true]) {
          for (final step in [3.0, 10.0, 30.0]) {
            final reason = '${direction.name}, scrolls: $scrolls, step: $step';
            await pump(
              tester,
              held,
              menu: false,
              scrolls: scrolls,
              direction: direction,
            );
            final bare = await drag(
              tester,
              held,
              step: step,
              direction: direction,
            );
            for (final outside in [false, true]) {
              await pump(
                tester,
                held,
                menuOutside: outside,
                scrolls: scrolls,
                direction: direction,
              );
              final inMenu = await drag(
                tester,
                held,
                step: step,
                direction: direction,
              );
              final said = '$reason, menu around the swipe: $outside';
              expect(
                inMenu.value,
                switch (bare.value) {
                  final double value => moreOrLessEquals(value),
                  final value => value,
                },
                reason: said,
              );
              expect(
                inMenu.cardMoved,
                moreOrLessEquals(bare.cardMoved),
                reason: said,
              );
              expect(inMenu.menuOpened, isFalse, reason: said);
            }
          }
        }
      }
    });

    testWidgets('${held.name}: a finger that rests on a control opens the '
        'menu', (tester) async {
      await pump(tester, held);
      final finger = await tester.startGesture(
        landing(tester, held, TextDirection.ltr),
      );
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(opened, isTrue);
      await finger.up();
      await tester.settleMotion();
    });
  }

  // A switch and a stepper leave a finger along a row to its swipe, and a
  // slider leaves its finger to nothing.
  for (final (held, swipes) in const [
    (_Held.selector, true),
    (_Held.segmented, true),
    (_Held.toggle, false),
    (_Held.slider, true),
    (_Held.stepper, false),
  ]) {
    final down = held == _Held.slider
        ? 'so does one down'
        : 'one down pulls the sheet';
    testWidgets('${held.name}: on a sheet, which goes up and down, a drag '
        'along the control stays with it and $down', (
      tester,
    ) async {
      for (final menu in [false, true]) {
        for (final step in [3.0, 10.0, 30.0]) {
          await pump(
            tester,
            held,
            menu: menu,
            inSheet: true,
            swipes: swipes,
          );
          final top = tester.getTopLeft(find.byKey(_card)).dy;
          final along = await drag(tester, held, step: step);
          final reason = 'menu: $menu, step: $step';
          expect(along.cardMoved, 0, reason: reason);
          expect(along.value, isNotNull, reason: reason);
          expect(
            tester.getTopLeft(find.byKey(_card)).dy,
            moreOrLessEquals(top),
            reason: reason,
          );

          await pump(
            tester,
            held,
            menu: menu,
            inSheet: true,
            swipes: swipes,
          );
          final finger = await tester.startGesture(
            landing(tester, held, TextDirection.ltr),
          );
          for (var gone = 0.0; gone < 90; gone += step) {
            await finger.moveBy(Offset(0, step));
            await tester.pump(const Duration(milliseconds: 16));
          }
          await tester.settleMotion();
          expect(
            tester.getTopLeft(find.byKey(_card)).dy,
            held == _Held.slider
                ? moreOrLessEquals(top)
                : greaterThan(top + 40),
            reason: reason,
          );
          await finger.up();
          await tester.settleMotion();
        }
      }
    });
  }

  for (final held in const [_Held.toggle, _Held.stepper]) {
    testWidgets('${held.name}: on a sheet a swipe of the row begins on the '
        'control, and the sheet stands', (tester) async {
      for (final menu in [false, true]) {
        for (final step in [3.0, 10.0, 30.0]) {
          final reason = 'menu: $menu, step: $step';
          await pump(tester, held, menu: menu, inSheet: true);
          final top = tester.getTopLeft(find.byKey(_card)).dy;
          final along = await drag(tester, held, step: step);
          expect(along.cardMoved, greaterThan(0), reason: reason);
          expect(along.value, isNull, reason: reason);
          expect(
            tester.getTopLeft(find.byKey(_card)).dy,
            moreOrLessEquals(top),
            reason: reason,
          );
        }
      }
    });
  }
}
