import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'menu/menu_stage.dart';

const _held = Key('held');
const _preview = Key('preview');
const _accessory = Key('accessory');
const _reaction = Key('reaction');

const _gap = 16.0;

final class _Page() {
  final log = <String>[];
  final menu = GlassMenuController();

  Widget call({
    double y = 0,
    double x = 0,
    Size held = const Size(200, 80),
    Size? preview,
    Size? accessory = const Size(150, 44),
    WidgetBuilder? accessoryBuilder,
    GlassMenuAccessoryAlignment alignment = GlassMenuAccessoryAlignment.start,
    TextDirection direction = TextDirection.ltr,
    GlassMenuOrder order = GlassMenuOrder.automatic,
    ValueChanged<MotionSource>? onPreviewPressed,
  }) => GlassTestApp(
    home: Directionality(
      textDirection: direction,
      child: Align(
        alignment: Alignment(x, y),
        child: GlassContextMenu(
          controller: menu,
          menuOrder: order,
          onOpen: () => log.add('open'),
          onClose: () => log.add('closed'),
          onPreviewPressed: onPreviewPressed,
          accessoryAlignment: alignment,
          accessoryBuilder:
              accessoryBuilder ??
              switch (accessory) {
                final size? => (_) => SizedBox.fromSize(
                  key: _accessory,
                  size: size,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: GlassButton.plain(
                      key: _reaction,
                      onPressed: () => log.add('heart'),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Text('<3'),
                      ),
                    ),
                  ),
                ),
                null => null,
              },
          previewBuilder: switch (preview) {
            final size? => (_) => SizedBox.fromSize(
              key: _preview,
              size: size,
              child: const ColoredBox(color: Color(0xFF34C759)),
            ),
            null => null,
          },
          menuChildren: [
            for (final title in ['Copy', 'Share', 'Delete'])
              GlassMenuItem(title: title, onPressed: () => log.add(title)),
          ],
          child: SizedBox.fromSize(
            key: _held,
            size: held,
            child: const ColoredBox(
              color: Color(0xFF3478F6),
              child: Text('Row'),
            ),
          ),
        ),
      ),
    ),
  );
}

enum _How() {
  hold,
  secondaryClick,
  menuKey,
  shiftF10;

  Future<void> open(WidgetTester tester) async {
    switch (this) {
      case hold:
        await tester.openGlassContextMenu(find.byKey(_held));
      case secondaryClick:
        await _secondaryClick(tester, tester.getCenter(find.byKey(_held)));
        await tester.settleMotion();
      case menuKey:
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
        await tester.settleMotion();
      case shiftF10:
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.f10);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.settleMotion();
    }
  }
}

Future<void> _secondaryClick(WidgetTester tester, Offset at) async {
  final mouse = await tester.startGesture(
    at,
    kind: PointerDeviceKind.mouse,
    buttons: kSecondaryButton,
  );
  await tester.pump(const Duration(milliseconds: 50));
  await mouse.up();
  await mouse.removePointer();
}

Rect _menuRect(WidgetTester tester) => menuPanels(tester).single.rect!;

bool _isOpen(WidgetTester tester) => menuLayerMotion(tester)?.isOpen ?? false;

Iterable<RenderObject> _around(Finder finder) sync* {
  var next = finder.evaluate().single.renderObject;
  while (next != null) {
    yield next;
    next = next.parent;
  }
}

double _opacityOf(Finder finder) =>
    _around(finder)
        .whereType<RenderOpacity>()
        .fold(1, (product, opacity) => product * opacity.opacity);

/// The shape the app's own preview fills, which clips it as it grows out of
/// the held view.
Rect _shape() {
  final clip = _around(
    find.byKey(_preview),
  ).whereType<RenderClipRSuperellipse>().first;
  return MatrixUtils.transformRect(
    clip.getTransformTo(null),
    Offset.zero & clip.size,
  );
}

Matcher _near(double value) => closeTo(value, 0.01);

void main() {
  const phone = GlassTestWindows.iPhone;
  final safe = phone.padding.deflateRect(Offset.zero & phone.size).deflate(16);

  for (final how in _How.values) {
    for (final y in [0.0, 0.55, 0.85, 1.0]) {
      testWidgets('${how.name} at $y: the accessory stands above the lifted '
          'view at its own size, the menu below it, all in the safe area', (
        tester,
      ) async {
        phone.apply(tester);
        final page = _Page();
        await tester.pumpWidget(
          page(y: y, preview: const Size(240, 160)),
        );
        await how.open(tester);
        final accessory = tester.getRect(find.byKey(_accessory));
        final preview = tester.getRect(find.byKey(_preview));
        final menu = _menuRect(tester);
        expect(accessory.size, const Size(150, 44));
        expect(accessory.left, _near(preview.left));
        expect(preview.top - accessory.bottom, _near(_gap));
        expect(menu.top - preview.bottom, _near(_gap));
        expect(accessory.top, greaterThanOrEqualTo(safe.top - 0.01));
        expect(menu.bottom, lessThanOrEqualTo(safe.bottom + 0.01));
        expect(preview.size.width, _near(240));
        expect(page.log, ['open']);
      });
    }
  }

  testWidgets('without an accessory a secondary click still opens the menu '
      'alone, and a hold low on the screen opens it above', (tester) async {
    phone.apply(tester);
    final page = _Page();
    await tester.pumpWidget(
      page(y: 0.55, preview: const Size(240, 160), accessory: null),
    );
    await _How.secondaryClick.open(tester);
    expect(find.byKey(_preview), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    await _How.hold.open(tester);
    expect(
      _menuRect(tester).bottom,
      lessThan(tester.getRect(find.byKey(_preview)).top),
    );
  });

  testWidgets('a held copy of the child scales, the accessory above it does '
      'not', (tester) async {
    phone.apply(tester);
    await tester.pumpWidget(_Page()());
    await tester.openGlassContextMenu(find.byKey(_held));
    final lifted = tester.getRect(find.byKey(_held).last);
    final accessory = tester.getRect(find.byKey(_accessory));
    expect(lifted.width, _near(226));
    expect(accessory.size, const Size(150, 44));
    expect(lifted.top - accessory.bottom, _near(_gap));
    expect(accessory.left, _near(lifted.left));
  });

  for (final (alignment, direction, edge) in [
    (GlassMenuAccessoryAlignment.start, TextDirection.ltr, -1),
    (GlassMenuAccessoryAlignment.center, TextDirection.ltr, 0),
    (GlassMenuAccessoryAlignment.end, TextDirection.ltr, 1),
    (GlassMenuAccessoryAlignment.start, TextDirection.rtl, 1),
    (GlassMenuAccessoryAlignment.center, TextDirection.rtl, 0),
    (GlassMenuAccessoryAlignment.end, TextDirection.rtl, -1),
  ]) {
    testWidgets('${alignment.name} in ${direction.name}: the accessory shares '
        'that edge of the preview, and is drawn from its corner', (
      tester,
    ) async {
      phone.apply(tester);
      await tester.pumpWidget(
        _Page()(
          preview: const Size(240, 160),
          alignment: alignment,
          direction: direction,
        ),
      );
      double on(Rect rect) => switch (edge) {
        -1 => rect.left,
        0 => rect.center.dx,
        _ => rect.right,
      };
      final hold = await tester.startGesture(
        tester.getCenter(find.byKey(_held)),
      );
      var frames = 0;
      for (var i = 0; i < 120; i++) {
        await tester.pump(glassPumpStep);
        if (find.byKey(_accessory).evaluate().isEmpty) continue;
        frames++;
        final accessory = tester.getRect(find.byKey(_accessory));
        final preview = _shape();
        expect(on(accessory), _near(on(preview)));
        expect(preview.top - accessory.bottom, _near(_gap));
      }
      expect(frames, greaterThan(20));
      await hold.up();
      await tester.settleMotion();
      expect(tester.getSize(find.byKey(_accessory)), const Size(150, 44));
    });
  }

  for (final (alignment, x) in [
    (GlassMenuAccessoryAlignment.start, 1.0),
    (GlassMenuAccessoryAlignment.end, -1.0),
  ]) {
    testWidgets('an accessory wider than a view at the side of the screen '
        'moves in to stay in the safe area ($alignment)', (tester) async {
      phone.apply(tester);
      await tester.pumpWidget(
        _Page()(
          x: x,
          held: const Size(80, 80),
          accessory: const Size(300, 44),
          alignment: alignment,
        ),
      );
      await tester.openGlassContextMenu(find.byKey(_held));
      final accessory = tester.getRect(find.byKey(_accessory));
      expect(accessory.width, 300);
      expect(accessory.left, greaterThanOrEqualTo(safe.left - 0.01));
      expect(accessory.right, lessThanOrEqualTo(safe.right + 0.01));
    });
  }

  testWidgets('an accessory that takes all the room it gets leaves some for '
      'the preview and the menu', (tester) async {
    phone.apply(tester);
    await tester.pumpWidget(
      _Page()(
        preview: const Size(300, 600),
        accessoryBuilder: (_) => const SizedBox.expand(key: _accessory),
      ),
    );
    await tester.openGlassContextMenu(find.byKey(_held));
    final accessory = tester.getRect(find.byKey(_accessory));
    final preview = tester.getRect(find.byKey(_preview));
    expect(accessory.width, _near(safe.width));
    expect(accessory.height, _near(safe.height / 2));
    expect(accessory.top, _near(safe.top));
    expect(preview.top, _near(accessory.bottom + _gap));
    expect(preview.height, greaterThan(300));
    expect(preview.bottom, lessThanOrEqualTo(safe.bottom + 0.01));
    expect(_menuRect(tester).bottom, _near(safe.bottom));
  });

  testWidgets('the accessory comes in and goes with the menu, and is gone '
      'with it', (tester) async {
    phone.apply(tester);
    final page = _Page();
    await tester.pumpWidget(page(y: 0.55));
    final mouse = await tester.startGesture(
      tester.getCenter(find.byKey(_held)),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryButton,
    );
    final accessory = find.byKey(_accessory);
    var last = 0.0;
    var height = 0.0;
    for (var i = 0; last < 1 && i < 120; i++) {
      await tester.pump(glassPumpStep);
      final shown = _opacityOf(accessory);
      final tall = tester.getRect(accessory).height;
      expect(shown, greaterThanOrEqualTo(last));
      expect(tall, greaterThanOrEqualTo(height - 0.01));
      if (i == 0) expect(shown, lessThan(0.2));
      if (i == 0) expect(tall, lessThan(44 / 3));
      (last, height) = (shown, tall);
    }
    await mouse.up();
    await tester.settleMotion();
    expect(_opacityOf(accessory), 1);
    page.menu.close();
    var frames = 0;
    while (accessory.evaluate().isNotEmpty) {
      await tester.pump(glassPumpStep);
      if (accessory.evaluate().isEmpty) break;
      final shown = _opacityOf(accessory);
      expect(shown, lessThanOrEqualTo(last + 0.001));
      expect(
        tester.getRect(find.byKey(_held).last).top -
            tester.getRect(accessory).bottom,
        _near(_gap),
      );
      last = shown;
      frames++;
    }
    expect(frames, greaterThan(5));
    expect(last, lessThan(0.1));
    await tester.settleMotion();
    expect(page.log, ['open', 'closed']);
  });

  testWidgets('under Reduce Motion the accessory only fades', (tester) async {
    phone.apply(tester);
    final page = _Page();
    await tester.pumpWidget(
      MotionTraitsOverride(reduceMotion: true, child: page()),
    );
    await _secondaryClick(tester, tester.getCenter(find.byKey(_held)));
    final accessory = find.byKey(_accessory);
    final seen = <double>{};
    Future<void> frame() async {
      await tester.pump(glassPumpStep);
      if (accessory.evaluate().isEmpty) return;
      seen.add(_opacityOf(accessory));
      expect(tester.getRect(accessory).size.width, _near(150));
    }

    for (var i = 0; i < 80; i++) {
      await frame();
    }
    page.menu.close();
    for (var i = 0; i < 80; i++) {
      await frame();
    }
    expect(seen.where((shown) => shown > 0.1 && shown < 0.9), isNotEmpty);
    expect(accessory, findsNothing);
  });

  testWidgets('a control on the accessory takes its touch, and neither it nor '
      'the space beside it closes the menu or pulls the preview', (
    tester,
  ) async {
    phone.apply(tester);
    final page = _Page();
    await tester.pumpWidget(page(preview: const Size(240, 160)));
    await tester.openGlassContextMenu(find.byKey(_held));
    final preview = tester.getRect(find.byKey(_preview));
    await tester.tap(find.byKey(_reaction));
    await tester.settleMotion();
    expect(page.log, ['open', 'heart']);
    expect(_isOpen(tester), isTrue);

    final accessory = tester.getRect(find.byKey(_accessory));
    await tester.tapAt(accessory.centerRight - const Offset(10, 0));
    await tester.settleMotion();
    expect(_isOpen(tester), isTrue);
    await _secondaryClick(
      tester,
      accessory.centerRight - const Offset(10, 0),
    );
    await tester.settleMotion();
    expect(_isOpen(tester), isTrue);

    final drag = await tester.startGesture(
      accessory.centerRight - const Offset(10, 0),
    );
    for (var i = 0; i < 20; i++) {
      await drag.moveBy(const Offset(0, -3));
      await tester.pump(glassPumpStep);
      expect(tester.getRect(find.byKey(_preview)), preview);
    }
    await drag.up();
    await tester.settleMotion();
    expect(_isOpen(tester), isTrue);

    await tester.tapAt(accessory.topRight + const Offset(20, 10));
    await tester.settleMotion();
    expect(find.byKey(_accessory), findsNothing);
    expect(page.log, ['open', 'heart', 'closed']);
  });

  testWidgets('a control on the accessory closes the menu through its '
      'controller', (tester) async {
    phone.apply(tester);
    final page = _Page();
    await tester.pumpWidget(
      page(
        accessoryBuilder: (_) => GlassButton.plain(
          key: _reaction,
          onPressed: () {
            page.log.add('heart');
            page.menu.close();
          },
          child: const SizedBox(width: 44, height: 44),
        ),
      ),
    );
    await tester.openGlassContextMenu(find.byKey(_held));
    await tester.tap(find.byKey(_reaction));
    await tester.settleMotion();
    expect(page.log, ['open', 'heart', 'closed']);
    expect(find.byKey(_reaction), findsNothing);
  });

  testWidgets('the finger that held the menu open lifts over the accessory: '
      'the menu stays, and it still chooses a row', (tester) async {
    phone.apply(tester);
    final page = _Page();
    await tester.pumpWidget(page());
    final center = tester.getCenter(find.byKey(_held));
    var hold = await tester.startGesture(center);
    await tester.pumpMotionFrames(200);
    await hold.moveTo(tester.getCenter(find.byKey(_accessory)));
    await tester.pumpMotionFrames(4);
    await hold.up();
    await tester.settleMotion();
    expect(_isOpen(tester), isTrue);
    expect(page.log, ['open']);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();

    hold = await tester.startGesture(center);
    await tester.pumpMotionFrames(200);
    await hold.moveTo(tester.getCenter(find.text('Share')));
    await tester.pumpMotionFrames(4);
    await hold.up();
    await tester.settleMotion();
    expect(page.log, ['open', 'closed', 'open', 'Share', 'closed']);
  });

  testWidgets('the accessory goes along with a preview a finger pulls', (
    tester,
  ) async {
    phone.apply(tester);
    await tester.pumpWidget(_Page()(preview: const Size(240, 160)));
    await tester.openGlassContextMenu(find.byKey(_held));
    final rest = tester.getRect(find.byKey(_accessory));
    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(_preview)),
    );
    var pulled = 0.0;
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(0, -5));
      await tester.pump(glassPumpStep);
      final now = tester.getRect(find.byKey(_accessory));
      pulled = math.max(pulled, rest.top - now.top);
      expect(
        tester.getRect(find.byKey(_preview)).top - now.bottom,
        _near(_gap),
      );
    }
    expect(pulled, greaterThan(3));
    await finger.up();
    await tester.settleMotion();
    expect(
      tester.getRect(find.byKey(_accessory)),
      rectMoreOrLessEquals(rest, epsilon: 0.1),
    );
  });

  testWidgets('an accessory that changes its size takes the column along in '
      'that frame', (tester) async {
    phone.apply(tester);
    final size = ValueNotifier(const Size(150, 44));
    addTearDown(size.dispose);
    await tester.pumpWidget(
      _Page()(
        y: 1,
        preview: const Size(240, 160),
        accessoryBuilder: (_) => ValueListenableBuilder(
          valueListenable: size,
          builder: (_, size, _) => SizedBox.fromSize(
            key: _accessory,
            size: size,
          ),
        ),
      ),
    );
    await tester.openGlassContextMenu(find.byKey(_held));
    void stands() {
      final accessory = tester.getRect(find.byKey(_accessory));
      final preview = tester.getRect(find.byKey(_preview));
      expect(accessory.size, size.value);
      expect(accessory.top, greaterThanOrEqualTo(safe.top - 0.01));
      expect(preview.top - accessory.bottom, _near(_gap));
      expect(preview.right, lessThanOrEqualTo(safe.right + 0.01));
      expect(_menuRect(tester).top, _near(preview.bottom + _gap));
    }

    stands();
    for (final next in const [Size(300, 200), Size(40, 340), Size(150, 44)]) {
      size.value = next;
      await tester.pump();
      stands();
    }
  });

  testWidgets('a held view that changes its size under the open menu stays as '
      'it was lifted as the accessory changes its own', (tester) async {
    phone.apply(tester);
    final height = ValueNotifier<double>(44);
    addTearDown(height.dispose);
    final page = _Page();
    Widget built(Size held) => page(
      held: held,
      accessoryBuilder: (_) => ValueListenableBuilder(
        valueListenable: height,
        builder: (_, height, _) =>
            SizedBox(key: _accessory, width: 150, height: height),
      ),
    );
    await tester.pumpWidget(built(const Size(200, 80)));
    await tester.openGlassContextMenu(find.byKey(_held));
    final lifted = tester.getRect(find.byKey(_held).last);
    await tester.pumpWidget(built(const Size(120, 80)));
    await tester.settleMotion();
    height.value = 90;
    await tester.pump();
    final preview = tester.getRect(find.byKey(_held).last);
    expect(preview.center.dx, _near(lifted.center.dx));
    expect(preview.width, _near(lifted.width));
    expect(
      preview.top - tester.getRect(find.byKey(_accessory)).bottom,
      _near(_gap),
    );
  });

  testWidgets('an accessory comes and goes under the open menu: the rows stand '
      'still as it goes', (tester) async {
    phone.apply(tester);
    final page = _Page();
    Widget built({required bool accessory}) => page(
      preview: const Size(240, 160),
      y: 0.55,
      accessory: accessory ? const Size(150, 44) : null,
    );
    await tester.pumpWidget(built(accessory: true));
    await tester.openGlassContextMenu(find.byKey(_held));
    final menu = _menuRect(tester);
    await tester.pumpWidget(built(accessory: false));
    await tester.settleMotion();
    expect(find.byKey(_accessory), findsNothing);
    expect(_menuRect(tester), menu);
    await tester.pumpWidget(built(accessory: true));
    await tester.settleMotion();
    expect(_menuRect(tester), menu);
    expect(
      tester.getRect(find.byKey(_preview)).top -
          tester.getRect(find.byKey(_accessory)).bottom,
      _near(_gap),
    );
    await tester.pumpWidget(built(accessory: false));
    page.menu.close();
    await tester.settleMotion();
    await tester.openGlassContextMenu(find.byKey(_held));
    expect(
      _menuRect(tester).bottom,
      lessThan(tester.getRect(find.byKey(_preview)).top),
    );
  });

  testWidgets('a menu above its preview keeps the order of a menu below it '
      'with an accessory', (tester) async {
    phone.apply(tester);
    await tester.pumpWidget(_Page()(y: 1, order: GlassMenuOrder.priority));
    await tester.openGlassContextMenu(find.byKey(_held));
    expect(
      tester.getRect(find.text('Copy')).top,
      lessThan(tester.getRect(find.text('Delete')).top),
    );
  });

  testWidgets('Tab goes from the rows to the accessory and back, Enter presses '
      'it and Escape closes the menu from it', (tester) async {
    phone.apply(tester);
    final page = _Page();
    await tester.pumpWidget(page());
    await _How.menuKey.open(tester);
    final reaction = tester.element(find.text('<3'));
    bool onReaction() => Focus.of(reaction).hasFocus;
    var tabs = 0;
    while (!onReaction() && tabs < 6) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      tabs++;
    }
    expect(onReaction(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.settleMotion();
    expect(page.log, ['open', 'heart']);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(onReaction(), isFalse);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(onReaction(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(page.log, ['open', 'heart', 'closed']);
  });

  testWidgets('screen readers find the accessory and the rows of the open '
      'menu', (tester) async {
    final semantics = tester.ensureSemantics();
    phone.apply(tester);
    final page = _Page();
    await tester.pumpWidget(page());
    await tester.openGlassContextMenu(find.byKey(_held));
    expect(
      tester.getSemantics(find.byKey(_reaction)),
      isSemantics(isButton: true, label: '<3', hasTapAction: true),
    );
    expect(find.semantics.byLabel('Copy'), findsOne);
    semantics.dispose();
  });

  testWidgets('a tap on the preview still commits it, the accessory gone with '
      'the menu', (tester) async {
    phone.apply(tester);
    final page = _Page();
    await tester.pumpWidget(
      page(
        preview: const Size(240, 160),
        onPreviewPressed: (_) => page.log.add('preview'),
      ),
    );
    await tester.openGlassContextMenu(find.byKey(_held));
    await tester.tapAt(tester.getCenter(find.byKey(_preview)));
    await tester.settleMotion();
    expect(page.log, ['open', 'preview', 'closed']);
    expect(find.byKey(_accessory), findsNothing);
  });

  testWidgets('in a window too low for the column the menu covers the preview '
      'and the accessory stays in the safe area', (tester) async {
    const GlassTestWindow('low', size: Size(874, 402)).apply(tester);
    await tester.pumpWidget(_Page()(preview: const Size(240, 160)));
    await tester.openGlassContextMenu(find.byKey(_held));
    final accessory = tester.getRect(find.byKey(_accessory));
    expect(accessory.top, _near(16));
    expect(
      tester.getRect(find.byKey(_preview)).top - accessory.bottom,
      _near(_gap),
    );
    expect(_menuRect(tester).bottom, _near(402 - 16));
  });
}
