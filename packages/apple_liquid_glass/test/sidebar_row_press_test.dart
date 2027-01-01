import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _window = Size(320, 500);
const _light = 0xF2F2F7;
const _dark = 0x1C1C1E;
const _mark = Color(0xFF2040C0);
const _wash = Color(0xFF00FF00);

/// One of the two widgets that draw the rows of a sidebar, with a mark of
/// [_mark] in each row.
enum _Kind() {
  list,
  tabs;

  Widget build({
    int? selected,
    bool menu = false,
    bool washes = false,
    ValueChanged<int>? onPressed,
  }) {
    List<GlassMenuEntry> entries() => [
      GlassMenuItem(title: 'Delete', onPressed: () {}),
    ];
    switch (this) {
      case _Kind.list:
        final section = GlassListSection(
          layout: GlassListLayout.sidebar,
          style: washes
              ? GlassListSection.styleFrom(overlayColor: _wash)
              : null,
          children: [
            for (final (i, title) in _titles.indexed)
              GlassListRow(
                id: i,
                leading: _Mark(title),
                title: const SizedBox.shrink(),
                isSelected: i == selected,
                onPressed: () => onPressed?.call(i),
              ),
          ],
        );
        return ListView(
          padding: const EdgeInsets.only(top: 60),
          children: [
            if (menu)
              GlassListContextMenu<int>(
                menuBuilder: (context, ids) => entries(),
                child: section,
              )
            else
              section,
          ],
        );
      case _Kind.tabs:
        return GlassTabSidebar(
          destinations: [
            for (final title in _titles)
              GlassTabDestination(
                icon: _Mark(title),
                label: const SizedBox.shrink(),
                semanticLabel: title,
                group: const GlassTabGroup(
                  id: 'group',
                  label: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _Mark('Header'),
                  ),
                  semanticLabel: 'Header',
                ),
                menuChildren: menu ? entries() : const [],
              ),
          ],
          selectedIndex: selected,
          onDestinationSelected: (i) => onPressed?.call(i),
          onCollapsedGroupsChanged: (_) {},
          action: GlassTabBarAction(
            icon: const _Mark('Action'),
            semanticLabel: 'Compose',
            onPressed: () {},
          ),
          quietSelection: true,
          panel: null,
          style: washes ? GlassTabSidebar.styleFrom(overlayColor: _wash) : null,
        );
    }
  }
}

const _titles = ['One', 'Two', 'Three'];

class const _Mark(final String name) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SizedBox.square(
    key: ValueKey(name),
    dimension: 20,
    child: const ColoredBox(color: _mark),
  );
}

int _rgb(Color color) => color.toARGB32() & 0xFFFFFF;

int _over(Color color, int page, double opacity) => _rgb(
  Color.alphaBlend(color.withValues(alpha: opacity), Color(0xFF000000 | page)),
);

/// What a row draws: its mark, and its ground over the mark.
typedef _Seen = ({int mark, int ground});

Future<_Seen> _seen(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  late ByteData data;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    data = (await image.toByteData())!;
    image.dispose();
  });
  int at(Offset at) =>
      data.getUint32(
        (at.dy.floor() * _window.width.toInt() + at.dx.floor()) * 4,
      ) >>
      8;
  final center = tester.getCenter(find.byKey(ValueKey(name)));
  return (mark: at(center), ground: at(center - const Offset(0, 16)));
}

/// [actual] is [expected] to one level a channel: the layer of an opacity
/// rounds it to one of 255.
void _expectSeen(_Seen actual, _Seen expected, {String? reason}) {
  for (final (name, a, b) in [
    ('mark', actual.mark, expected.mark),
    ('ground', actual.ground, expected.ground),
  ]) {
    for (final shift in [0, 8, 16]) {
      expect(
        ((a >> shift) & 0xFF) - ((b >> shift) & 0xFF),
        inInclusiveRange(-1, 1),
        reason:
            '$name ${a.toRadixString(16)} for ${b.toRadixString(16)} '
            '${reason ?? ''}',
      );
    }
  }
}

void main() {
  Future<void> show(
    WidgetTester tester,
    Widget child, {
    Brightness brightness = Brightness.light,
    TextDirection direction = TextDirection.ltr,
  }) async {
    tester.view
      ..physicalSize = _window
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        child: GlassTestApp(
          traits: GlassTraitsOverrideData(brightness: brightness),
          textDirection: direction,
          home: GlassPageScaffold(
            backgroundColor: GlassColors.secondarySystemBackground,
            child: child,
          ),
        ),
      ),
    );
    await tester.settleMotion();
  }

  Future<TestGesture> hold(WidgetTester tester, String name) async {
    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(ValueKey(name))),
    );
    addTearDown(finger.removePointer);
    await tester.pump();
    await tester.pumpMotionFrames(12);
    return finger;
  }

  final whole = _rgb(_mark);

  for (final kind in _Kind.values) {
    group('a row of ${kind.name}', () {
      for (final (brightness, page) in [
        (Brightness.light, _light),
        (Brightness.dark, _dark),
      ]) {
        for (final direction in TextDirection.values) {
          testWidgets('dims what it holds under a finger and takes no gray, '
              '${brightness.name} ${direction.name}', (tester) async {
            await show(
              tester,
              kind.build(),
              brightness: brightness,
              direction: direction,
            );
            final finger = await hold(tester, 'Two');
            _expectSeen(
              await _seen(tester, 'Two'),
              (mark: _over(_mark, page, 0.4), ground: page),
            );
            _expectSeen(
              await _seen(tester, 'One'),
              (mark: whole, ground: page),
            );
            await finger.up();
            await tester.settleMotion();
            _expectSeen(
              await _seen(tester, 'Two'),
              (mark: whole, ground: page),
            );
          });
        }
      }

      testWidgets('has all it holds back in the frame its menu takes the '
          'finger', (tester) async {
        await show(tester, kind.build(menu: true));
        final finger = await hold(tester, 'Two');
        final frames = <_Seen>[];
        for (var i = 0; i < 24; i++) {
          frames.add(await _seen(tester, 'Two'));
          await tester.pumpMotionFrames(1);
        }
        final back = frames.indexWhere((seen) => seen.mark == whole);
        expect(back, greaterThan(0));
        for (final seen in frames.take(back)) {
          _expectSeen(
            seen,
            (mark: _over(_mark, seen.ground, 0.4), ground: seen.ground),
          );
        }
        expect(frames.skip(back).map((seen) => seen.mark), everyElement(whole));
        await finger.up();
        await tester.settleMotion();
      });

      testWidgets('keeps its look under a finger while it is selected, and '
          'one that is picked takes the look at once', (tester) async {
        int? selected = 0;
        late StateSetter set;
        await show(
          tester,
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return kind.build(
                selected: selected,
                onPressed: (i) => setState(() => selected = i),
              );
            },
          ),
        );
        final chosen = await _seen(tester, 'One');
        expect(chosen.mark, whole);
        expect(chosen.ground, isNot(_light));
        var finger = await hold(tester, 'One');
        _expectSeen(await _seen(tester, 'One'), chosen);
        await finger.up();
        await tester.settleMotion();

        finger = await hold(tester, 'Two');
        await finger.up();
        await tester.pump();
        _expectSeen(await _seen(tester, 'Two'), chosen);

        set(() => selected = null);
        await tester.pump();
        await tester.pumpMotionFrames(4);
        expect((await _seen(tester, 'Two')).mark, whole);
        await tester.settleMotion();
        _expectSeen(
          await _seen(tester, 'Two'),
          (mark: whole, ground: _light),
        );
      });

      testWidgets('shows a pointer as half of a selection, also as it is '
          'pressed', (tester) async {
        await show(tester, kind.build(selected: 0));
        final half = Color.lerp(
          const Color(0xFF000000 | _light),
          Color(0xFF000000 | (await _seen(tester, 'One')).ground),
          0.5,
        )!;
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(find.byKey(const ValueKey('Two'))));
        await tester.settleMotion();
        _expectSeen(
          await _seen(tester, 'Two'),
          (mark: whole, ground: _rgb(half)),
        );
        await mouse.down(tester.getCenter(find.byKey(const ValueKey('Two'))));
        await tester.pump();
        await tester.pumpMotionFrames(12);
        _expectSeen(
          await _seen(tester, 'Two'),
          (mark: _over(_mark, _rgb(half), 0.4), ground: _rgb(half)),
        );
        await mouse.up();
        await tester.settleMotion();
      });

      testWidgets('fills with the overlay color of an app and keeps what it '
          'holds', (tester) async {
        await show(tester, kind.build(washes: true));
        final finger = await hold(tester, 'Two');
        _expectSeen(
          await _seen(tester, 'Two'),
          (mark: whole, ground: _rgb(_wash)),
        );
        await finger.up();
        await tester.settleMotion();
      });
    });
  }

  testWidgets('a tap on a row of a list brings back what it holds over half a '
      'second, and no gray with it', (tester) async {
    await show(tester, _Kind.list.build());
    final finger = await hold(tester, 'Two');
    await finger.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    _expectSeen(
      await _seen(tester, 'Two'),
      (mark: _over(_mark, _light, 0.7), ground: _light),
    );
    await tester.pump(const Duration(milliseconds: 250));
    _expectSeen(
      await _seen(tester, 'Two'),
      (mark: whole, ground: _light),
    );
  });

  testWidgets('the header of a group and the row of an action dim as a row '
      'does', (tester) async {
    await show(tester, _Kind.tabs.build());
    for (final name in ['Header', 'Action']) {
      final finger = await hold(tester, name);
      _expectSeen(
        await _seen(tester, name),
        (mark: _over(_mark, _light, 0.4), ground: _light),
        reason: name,
      );
      await finger.cancel();
      await tester.settleMotion();
    }
  });

  testWidgets('a pressed row of any other list keeps its gray', (tester) async {
    for (final layout in GlassListLayout.values) {
      if (layout == GlassListLayout.sidebar) continue;
      await show(
        tester,
        ListView(
          padding: const EdgeInsets.only(top: 60),
          children: [
            GlassListSection(
              layout: layout,
              children: [
                GlassListRow(
                  leading: const _Mark('One'),
                  title: const SizedBox.shrink(),
                  onPressed: () {},
                ),
              ],
            ),
          ],
        ),
      );
      final finger = await hold(tester, 'One');
      _expectSeen(
        await _seen(tester, 'One'),
        (mark: whole, ground: _rgb(GlassColors.systemGray4.color)),
        reason: layout.name,
      );
      await finger.up();
      await tester.settleMotion();
    }
  });
}
