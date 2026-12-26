import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class const _Content() extends StatefulWidget {
  @override
  State<_Content> createState() => _ContentState();
}

class _ContentState() extends State<_Content> {
  @override
  Widget build(BuildContext context) => const SizedBox(height: 200);
}

State<_Content> _state(WidgetTester tester) =>
    tester.state(find.byType(_Content));

const _under = Key('under');

Future<GlassSheetController> _open(
  WidgetTester tester,
  Widget content, {
  List<GlassSheetDetent> detents = const [GlassSheetDetent.large],
}) async {
  final controller = GlassSheetController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    const GlassTestApp(home: SizedBox.expand(key: _under)),
  );
  unawaited(
    showGlassSheet<void>(
      context: tester.element(find.byKey(_under)),
      controller: controller,
      detents: detents,
      builder: (context) => content,
    ),
  );
  await tester.settleMotion();
  return controller;
}

void main() {
  testWidgets('a sheet whose detents come to fit its content, or no longer '
      'do, keeps the state of the content', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final sheet = await _open(tester, const _Content());
    final state = _state(tester);
    sheet.setDetents(const [GlassSheetDetent.fitted]);
    await tester.settleMotion();
    expect(_state(tester), same(state));
    sheet.setDetents(const [GlassSheetDetent.medium]);
    await tester.settleMotion();
    expect(_state(tester), same(state));
  });

  testWidgets('a sheet keeps the state of its content as a fold half opens '
      'under it', (tester) async {
    GlassTestWindows.duoInner.apply(tester);
    await _open(tester, const _Content());
    final state = _state(tester);
    GlassTestWindows.duoInnerHalfOpen.apply(tester);
    await tester.pump();
    await tester.settleMotion();
    expect(_state(tester), same(state));
  });

  testWidgets('a page in a sheet keeps the state of its content as its '
      'toolbar comes and goes', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final selecting = ValueNotifier(false);
    addTearDown(selecting.dispose);
    await _open(
      tester,
      ValueListenableBuilder(
        valueListenable: selecting,
        builder: (context, on, _) => GlassPageScaffold(
          toolbar: on
              ? const GlassToolbar(
                  items: [GlassBarButton(label: Text('Delete'))],
                )
              : null,
          child: const _Content(),
        ),
      ),
    );
    final state = _state(tester);
    for (final on in [true, false]) {
      selecting.value = on;
      await tester.pump();
      await tester.settleMotion();
      expect(_state(tester), same(state));
    }
  });

  testWidgets('a sheet at the last of its detents takes fewer of them, and '
      'its handle reads the one it goes to', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final sheet = await _open(
      tester,
      const SizedBox.expand(),
      detents: const [GlassSheetDetent.large, GlassSheetDetent.medium],
    );
    sheet.setDetents(
      const [GlassSheetDetent.medium, GlassSheetDetent.large],
      selected: GlassSheetDetent.large,
    );
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    sheet
      ..animateTo(GlassSheetDetent.medium)
      ..setDetents(const [GlassSheetDetent.large]);
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    expect(sheet.detent, GlassSheetDetent.large);
  });
}
