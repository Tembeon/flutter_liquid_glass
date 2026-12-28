import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';
import 'support/duo_column.dart';

const _both = {Axis.horizontal, Axis.vertical};

/// Two pages an arrangement stands beside each other or stacks: one with an
/// item, one with two and a toolbar.
class _Halves({
  final List<GlassBarEntry> Function(_Halves halves)? low,
  final double? primaryHeight,
  final int tabs = 0,
}) {
  final pressed = <String>[];
  final paddings = <String, EdgeInsets>{};
  final counter = GlobalKey<_CountState>();

  GlassBarItem item(String name) =>
      barIcon(name, onPressed: () => pressed.add(name));

  Widget _page(
    String title, {
    required List<GlassBarEntry> trailing,
    List<GlassBarEntry>? toolbar,
    Widget? child,
  }) => GlassPageScaffold(
    key: ValueKey(title),
    navigationBar: GlassNavigationBar(title: Text(title), trailing: trailing),
    toolbar: toolbar == null ? null : GlassToolbar(items: toolbar),
    child: Builder(
      builder: (context) {
        paddings[title] = MediaQuery.paddingOf(context);
        return child ?? const SizedBox.expand();
      },
    ),
  );

  Widget get _arrangement {
    final boxes = _page(
      'Boxes',
      trailing: [item('add')],
      toolbar: low?.call(this),
      child: _Count(key: counter),
    );
    return GlassArrangement(
      layout: GlassArrangementLayout.split(
        axes: _both,
        primary: GlassSplitProperties(
          height: GlassDimensionRange(
            preferred: primaryHeight == null
                ? GlassDimension.automatic
                : GlassDimension.intrinsic,
          ),
        ),
      ),
      primary: primaryHeight == null
          ? boxes
          : _Tall(height: primaryHeight!, child: boxes),
      secondary: _page(
        'Inbox',
        trailing: [item('edit'), item('share')],
        toolbar: [
          item('trash'),
          const GlassBarSpacer.flexible(),
          item('reply'),
        ],
      ),
    );
  }

  Widget get _home => tabs == 0
      ? _arrangement
      : GlassTabScaffold(
          tabs: [
            for (var i = 0; i < tabs; i++)
              GlassTab(
                id: 'tab $i',
                icon: const SizedBox.square(dimension: 24),
                label: Text('Tab $i'),
                builder: (_) => i == 0 ? _arrangement : const SizedBox(),
              ),
          ],
        );

  Future<void> pumpOn(
    WidgetTester tester,
    DuoPose pose, {
    TextDirection direction = TextDirection.ltr,
  }) async {
    pose.window.apply(tester);
    await tester.pumpWidget(duoApp(_home, pose, direction: direction));
    await tester.settleMotion();
  }

  Future<void> tap(WidgetTester tester, String name) async {
    pressed.clear();
    await tester.tapAt(tester.getCenter(find.byKey(Key(name))));
    await tester.settleMotion();
    expect(pressed, [name]);
  }

  Future<void> tapAll(WidgetTester tester) async {
    for (final name in ['add', 'edit', 'share', 'trash', 'reply']) {
      await tap(tester, name);
    }
  }
}

/// A box that says it is [height] tall of its own.
class const _Tall({required final double height, required super.child})
    extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTall(height);
}

class _RenderTall(final double height) extends RenderProxyBox {
  @override
  double computeMaxIntrinsicHeight(double width) => height;
}

class const _Count({super.key}) extends StatefulWidget {
  @override
  State<_Count> createState() => _CountState();
}

class _CountState() extends State<_Count> {
  int count = 0;

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

Matcher _isAt(Rect rect) => isA<Rect>()
    .having((r) => r.left, 'left', moreOrLessEquals(rect.left, epsilon: 0.5))
    .having((r) => r.top, 'top', moreOrLessEquals(rect.top, epsilon: 0.01))
    .having((r) => r.width, 'width', moreOrLessEquals(rect.width))
    .having((r) => r.height, 'height', moreOrLessEquals(rect.height));

void main() {
  const secondaryInColumn = [
    Rect.fromLTWH(879, 124, 48, 100),
    Rect.fromLTWH(879, 537, 48, 48),
    Rect.fromLTWH(879, 597, 48, 48),
  ];

  testWidgets('side by side the child at the column has its items there, and '
      'the other in a row of its own', (tester) async {
    final halves = _Halves();
    await halves.pumpOn(tester, duoInner);
    expect(drawnGlassOf(tester), [
      _isAt(const Rect.fromLTWH(407.67, 24, 48, 48)),
      ...secondaryInColumn,
    ]);
    expect(halves.paddings, {
      'Boxes': const EdgeInsets.fromLTRB(0, 82, 0, 34),
      'Inbox': const EdgeInsets.fromLTRB(0, 82, 84, 34),
    });
    expect(
      tester.getTopLeft(find.text('Inbox')).dx,
      moreOrLessEquals(495.67, epsilon: 0.5),
    );
    await halves.tapAll(tester);
  });

  testWidgets('a screen reader reads the children one after the other, each '
      'with its own bars', (tester) async {
    final semantics = tester.ensureSemantics();
    final halves = _Halves(low: (halves) => [halves.item('sort')]);
    for (final pose in [duoInner, duoCover]) {
      await halves.pumpOn(tester, pose);
      expect(
        [
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            if (node.label.isNotEmpty) node.label,
        ],
        ['Boxes', 'add', 'sort', 'Inbox', 'edit', 'share', 'trash', 'reply'],
        reason: '${pose.window}',
      );
    }
    semantics.dispose();
  });

  testWidgets('right to left the primary is the one at the column', (
    tester,
  ) async {
    final halves = _Halves();
    await halves.pumpOn(tester, duoInner, direction: TextDirection.rtl);
    expect(
      drawnGlassOf(tester),
      containsAll([
        const Rect.fromLTWH(879, 124, 48, 48),
        const Rect.fromLTWH(20, 24, 104, 48),
        _isAt(const Rect.fromLTWH(20, 597, 48, 48)),
        _isAt(const Rect.fromLTWH(407.67, 597, 48, 48)),
      ]),
    );
    expect(halves.paddings, {
      'Boxes': const EdgeInsets.fromLTRB(0, 82, 84, 34),
      'Inbox': const EdgeInsets.fromLTRB(0, 82, 0, 24 + 48),
    });
    await halves.tapAll(tester);
  });

  testWidgets('half open the children part at the crease', (tester) async {
    final halves = _Halves();
    await halves.pumpOn(tester, duoInnerHalfOpen);
    expect(drawnGlassOf(tester), [
      _isAt(const Rect.fromLTWH(387.67, 24, 48, 48)),
      ...secondaryInColumn,
    ]);
    expect(
      tester.getTopLeft(find.text('Inbox')).dx,
      moreOrLessEquals(515.67, epsilon: 0.5),
    );
  });

  testWidgets('stacked on the cover each child has the part of the column '
      'beside it', (tester) async {
    final halves = _Halves();
    await halves.pumpOn(tester, duoCover);
    expect(drawnGlassOf(tester), const [
      Rect.fromLTWH(394, 174, 48, 48),
      Rect.fromLTWH(394, 363, 48, 100),
      Rect.fromLTWH(394, 546, 48, 48),
      Rect.fromLTWH(394, 606, 48, 48),
    ]);
    expect(halves.paddings, {
      'Boxes': const EdgeInsets.fromLTRB(0, 82, 84, 0),
      'Inbox': const EdgeInsets.fromLTRB(0, 68, 84, 34),
    });
    await halves.tapAll(tester);
  });

  testWidgets('a toolbar of the upper child ends its part, over the lower '
      'one', (tester) async {
    final halves = _Halves(low: (halves) => [halves.item('sort')]);
    await halves.pumpOn(tester, duoCover);
    expect(
      drawnGlassOf(tester),
      containsAllInOrder(const [
        Rect.fromLTWH(394, 174, 48, 48),
        Rect.fromLTWH(394, 267, 48, 48),
        Rect.fromLTWH(394, 363, 48, 100),
      ]),
    );
    await halves.tap(tester, 'sort');
  });

  testWidgets('the tabs at the foot of the column move the lower child alone', (
    tester,
  ) async {
    final halves = _Halves(tabs: 3, low: (halves) => [halves.item('sort')]);
    await halves.pumpOn(tester, duoCover);
    expect(
      drawnGlassOf(tester),
      containsAll(const [
        Rect.fromLTWH(394, 174, 48, 48),
        Rect.fromLTWH(394, 267, 48, 48),
        Rect.fromLTWH(394, 492, 48, 162),
      ]),
    );
  });

  testWidgets('a child as tall as it says shares the column by its height', (
    tester,
  ) async {
    final halves = _Halves(primaryHeight: 260);
    await halves.pumpOn(tester, duoCover);
    expect(drawnGlassOf(tester), const [
      Rect.fromLTWH(394, 174, 48, 48),
      Rect.fromLTWH(394, 284, 48, 100),
      Rect.fromLTWH(394, 546, 48, 48),
      Rect.fromLTWH(394, 606, 48, 48),
    ]);
  });

  testWidgets('folded and unfolded the children keep their state and their '
      'bars', (tester) async {
    final halves = _Halves();
    await halves.pumpOn(tester, duoInner);
    halves.counter.currentState!.count = 7;
    await halves.pumpOn(tester, duoCover);
    expect(halves.counter.currentState!.count, 7);
    expect(drawnGlassOf(tester), hasLength(4));
    await halves.tapAll(tester);
    await halves.pumpOn(tester, duoInnerClassic);
    expect(halves.counter.currentState!.count, 7);
    await halves.tapAll(tester);
    await halves.pumpOn(tester, duoInner);
    expect(halves.counter.currentState!.count, 7);
    expect(drawnGlassOf(tester), containsAll(secondaryInColumn));
  });

  testWidgets('with no column the clock over the other child leaves a bar '
      'where it is', (tester) async {
    final halves = _Halves();
    await halves.pumpOn(tester, duoInnerClassic);
    expect(
      drawnGlassOf(tester),
      contains(_isAt(const Rect.fromLTWH(407.67, 24, 48, 48))),
    );
    await halves.tapAll(tester);
  });
}
