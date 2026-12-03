import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Counter extends StatefulWidget {
  const _Counter({required this.name, super.key});

  final String name;

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => taps++),
    child: Text('${widget.name} $taps'),
  );
}

Widget _app(GlassSizeClass width, GlassArrangementLayout layout) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(1000, 400)),
        child: GlassEnvironmentOverride(
          horizontalSizeClass: width,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 1000,
              height: 300,
              child: GlassArrangement(
                layout: layout,
                primary: const _Counter(name: 'list', key: Key('list')),
                secondary: const _Counter(name: 'detail', key: Key('detail')),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('a regular window splits the two; a compact one shows the '
      'primary alone, the secondary keeping its state, untouchable and '
      'unread', (tester) async {
    tester.view.physicalSize = const Size(1000, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const split = GlassArrangementLayout.split();
    await tester.pumpWidget(_app(GlassSizeClass.regular, split));
    expect(
      tester.getRect(find.byKey(const Key('list'))),
      const Rect.fromLTWH(0, 0, 500, 300),
    );
    expect(
      tester.getRect(find.byKey(const Key('detail'))),
      const Rect.fromLTWH(500, 0, 500, 300),
    );
    await tester.tap(find.byKey(const Key('detail')));
    await tester.pump();
    expect(find.text('detail 1'), findsOneWidget);

    await tester.pumpWidget(_app(GlassSizeClass.compact, split));
    expect(
      tester.getRect(find.byKey(const Key('list'))),
      const Rect.fromLTWH(0, 0, 1000, 300),
    );
    await tester.tapAt(const Offset(750, 150));
    await tester.pump();
    expect(find.text('list 1'), findsOneWidget);
    expect(find.text('detail 1'), findsOneWidget);
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(find.semantics.byLabel('list 1'), findsOne);
    expect(find.semantics.byLabel('detail 1'), findsNothing);
    semantics.dispose();

    await tester.pumpWidget(_app(GlassSizeClass.regular, split));
    expect(find.text('detail 1'), findsOneWidget, reason: 'kept its state');
  });

  testWidgets('an overlay puts the primary over the secondary', (tester) async {
    tester.view.physicalSize = const Size(1000, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(GlassSizeClass.regular, const GlassArrangementLayout.overlay()),
    );
    await tester.tapAt(const Offset(500, 150));
    await tester.pump();
    expect(find.text('list 1'), findsOneWidget);
    expect(find.text('detail 0'), findsOneWidget);
  });

  testWidgets('a switch between split and overlay lands in the frame that '
      "takes it, as UIKit 27.2's does with no animation (arrangement "
      'passport, split and overlay animation)', (tester) async {
    tester.view.physicalSize = const Size(1000, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Rect at(String key) => tester.getRect(find.byKey(Key(key)));
    await tester.pumpWidget(
      _app(GlassSizeClass.regular, const GlassArrangementLayout.split()),
    );
    expect(at('detail'), const Rect.fromLTWH(500, 0, 500, 300));
    await tester.pumpWidget(
      _app(GlassSizeClass.regular, const GlassArrangementLayout.overlay()),
    );
    expect(at('list'), const Rect.fromLTWH(0, 0, 1000, 300));
    expect(at('detail'), const Rect.fromLTWH(0, 0, 1000, 300));
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(
      _app(GlassSizeClass.regular, const GlassArrangementLayout.split()),
    );
    expect(at('list'), const Rect.fromLTWH(0, 0, 500, 300));
    expect(at('detail'), const Rect.fromLTWH(500, 0, 500, 300));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
