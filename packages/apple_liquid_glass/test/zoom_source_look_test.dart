import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// What a source shows can change while a presentation that grew out of it is
// open, as the song in a player does: it goes back as what the source shows by
// then, with nothing left of what it showed before.

typedef _Source = Widget Function(MotionSource source, String title);

Widget _card(MotionSource source, String title) => Align(
  alignment: const Alignment(0, 0.8),
  child: GlassZoomSource(
    source: source,
    child: SizedBox(width: 200, height: 48, child: Text(title)),
  ),
);

Widget _barButton(MotionSource source, String title) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    trailing: [
      GlassBarItem(
        semanticLabel: 'Song',
        icon: Text(title),
        zoomSource: source,
        onPressed: () {},
      ),
    ],
  ),
  child: const SizedBox.expand(),
);

Widget _page(BuildContext _) => const ColoredBox(
  color: Color(0xFFFFFFFF),
  child: SizedBox.expand(child: Text('Player')),
);

typedef _Open = void Function(BuildContext context, MotionSource source);

void _openPage(BuildContext context, MotionSource source) => Navigator.of(
  context,
).push(GlassPageRoute<void>(source: source, builder: _page));

void _openFullScreen(BuildContext context, MotionSource source) =>
    showGlassFullScreen<void>(context: context, source: source, builder: _page);

void _openSheet(BuildContext context, MotionSource source) =>
    showGlassSheet<void>(context: context, source: source, builder: _page);

typedef _Shown = ({MotionSource source, ValueNotifier<String> title});

Future<_Shown> _show(WidgetTester tester, _Source shown, _Open open) async {
  GlassTestWindows.iPhone.apply(tester);
  final source = MotionSource();
  final title = ValueNotifier('Song 0');
  addTearDown(title.dispose);
  late BuildContext page;
  await tester.pumpWidget(
    GlassTestApp(
      home: Builder(
        builder: (context) {
          page = context;
          return ValueListenableBuilder(
            valueListenable: title,
            builder: (_, title, _) => shown(source, title),
          );
        },
      ),
    ),
  );
  await tester.settleMotion();
  open(page, source);
  await tester.settleMotion();
  expect(find.text('Player'), findsOneWidget);
  return (source: source, title: title);
}

// How many places show [text]: the source, and the presentation that draws it.
int _places(String text) =>
    find.text(text, skipOffstage: false).evaluate().length;

void main() {
  for (final (what, shown, open) in <(String, _Source, _Open)>[
    ('a page out of a source', _card, _openPage),
    ('a full screen page out of a source', _card, _openFullScreen),
    ('a sheet out of a source', _card, _openSheet),
    ('a page out of a bar button', _barButton, _openPage),
  ]) {
    testWidgets('$what goes back as what the source shows by then', (
      tester,
    ) async {
      final (source: _, :title) = await _show(tester, shown, open);
      title.value = 'Song 1';
      await tester.settleMotion();

      Navigator.of(tester.element(find.text('Player'))).pop();
      await tester.pumpMotionFrames(4);
      expect(find.text('Player'), findsOneWidget);
      expect(_places('Song 0'), 0, reason: 'changed while it was open');
      expect(_places('Song 1'), 2);

      title.value = 'Song 2';
      await tester.pumpMotionFrames(2);
      expect(find.text('Player'), findsOneWidget);
      expect(_places('Song 1'), 0, reason: 'changed on its way back');
      expect(_places('Song 2'), 2);
      await tester.settleMotion();
      expect(find.text('Player'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a source that changes in the control that took it over unseen '
      'does so at once', (tester) async {
    const first = SizedBox(width: 200, height: 48, child: Text('Song 0'));
    var held = 0;
    Widget moved(MotionSource source, String title) => Align(
      child: GlassZoomSource(
        key: ValueKey(held),
        source: source,
        child: title == 'Song 0'
            ? first
            : SizedBox(width: 200, height: 48, child: Text(title)),
      ),
    );
    final (source: _, :title) = await _show(tester, moved, _openPage);
    held++;
    tester
        .element(
          find.byType(ValueListenableBuilder<String>, skipOffstage: false),
        )
        .markNeedsBuild();
    await tester.settleMotion();
    expect(_places('Song 0'), 2);
    title.value = 'Song 1';
    await tester.pumpMotionFrames(2);
    expect(_places('Song 0'), 0);
    expect(_places('Song 1'), 2);
  });

  testWidgets('a bar button is drawn with what stands beside it on its own '
      "page, and with nothing of the opened page's bar", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final source = MotionSource();
    late BuildContext page;
    Widget bar(List<GlassBarItem> items) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(trailing: items),
      child: const SizedBox.expand(),
    );
    GlassBarItem icon(String name, {MotionSource? zoomSource}) => GlassBarItem(
      semanticLabel: name,
      icon: Text(name),
      zoomSource: zoomSource,
      onPressed: () {},
    );
    await tester.pumpWidget(
      GlassTestApp(
        home: Builder(
          builder: (context) {
            page = context;
            return bar([icon('plus', zoomSource: source), icon('edit')]);
          },
        ),
      ),
    );
    await tester.settleMotion();
    final drawn = <String>{};
    Future<void> frames() async {
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(glassPumpStep);
        final texts = find.descendant(
          of: find.byWidgetPredicate(
            (widget) => '${widget.runtimeType}' == '_CapsuleLook',
          ),
          matching: find.byType(Text),
        );
        drawn.add(
          [for (final text in tester.widgetList<Text>(texts)) text.data]
              .join(', '),
        );
      }
    }

    final navigator = Navigator.of(page);
    navigator.push(
      GlassPageRoute<void>(
        source: source,
        builder: (_) => bar([icon('share'), icon('more')]),
      ),
    );
    await tester.pump();
    await frames();
    navigator.pop();
    await frames();
    expect(drawn.difference({''}), {'plus, edit'});
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
  });
}
