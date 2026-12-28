import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';
import 'support/duo_column.dart';

const _poses = [duoCover, duoInner, duoCoverCameraLeft];

Offset _at(WidgetTester tester, String icon) =>
    tester.getCenter(find.byKey(Key(icon)));

Future<void> _pump(
  WidgetTester tester,
  DuoPose pose,
  Widget home, {
  TextDirection direction = TextDirection.ltr,
}) async {
  pose.window.apply(tester);
  await tester.pumpWidget(duoApp(home, pose, direction: direction));
  await tester.settleMotion();
}

Widget _page({
  Widget? title = const Text('Page'),
  Widget? largeTitle,
  List<GlassBarEntry> leading = const [],
  List<GlassBarEntry> trailing = const [],
  List<GlassBarEntry>? toolbar,
  Widget body = const SizedBox.expand(),
}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: title,
    largeTitle: largeTitle,
    leading: leading,
    trailing: trailing,
  ),
  toolbar: toolbar == null ? null : GlassToolbar(items: toolbar),
  child: body,
);

Widget _text(String data) => Builder(builder: (_) => Text(data));

class const _Glyph(final String name) extends StatefulWidget {
  @override
  State<_Glyph> createState() => _GlyphState();
}

class _GlyphState() extends State<_Glyph> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

void main() {
  for (final pose in _poses) {
    final DuoPose(:window, :left, tops: [first, second]) = pose;
    final foot = window.size.height - 24;

    testWidgets("$window: a page's icons stand down the column, the navigation "
        "bar's from the status cluster and the toolbar's from its foot", (
      tester,
    ) async {
      await _pump(
        tester,
        pose,
        _page(
          leading: [barIcon('back')],
          trailing: [barIcon('add'), barIcon('share')],
          toolbar: [
            barIcon('trash'),
            const GlassBarSpacer.flexible(),
            barIcon('compose'),
          ],
        ),
      );
      expect(drawnGlassOf(tester), [
        Rect.fromLTWH(left, first, 48, 48),
        Rect.fromLTWH(left, second, 48, 100),
        Rect.fromLTWH(left, foot - 108, 48, 48),
        Rect.fromLTWH(left, foot - 48, 48, 48),
      ]);
      final middle = left + 24;
      expect(_at(tester, 'back'), Offset(middle, first + 24));
      expect(_at(tester, 'add'), Offset(middle, second + 24));
      expect(_at(tester, 'share'), Offset(middle, second + 76));
      expect(_at(tester, 'trash'), Offset(middle, foot - 84));
      expect(_at(tester, 'compose'), Offset(middle, foot - 24));
    });
  }

  testWidgets("a toolbar's icons with no space between them share one capsule "
      'at the foot of the column', (tester) async {
    for (final (pose, foot) in [(duoCover, 654.0), (duoInner, 645.0)]) {
      for (final space in const [GlassBarSpacer.flexible(), GlassBarSpacer()]) {
        await _pump(
          tester,
          pose,
          _page(
            toolbar: [
              barIcon('trash'),
              space,
              barIcon('reply'),
              barIcon('compose'),
            ],
          ),
        );
        expect(drawnGlassOf(tester), [
          Rect.fromLTWH(pose.left, foot - 100 - 60, 48, 48),
          Rect.fromLTWH(pose.left, foot - 100, 48, 100),
        ]);
        expect(_at(tester, 'reply').dy, foot - 24 - 52);
        expect(_at(tester, 'compose').dy, foot - 24);
      }
    }
  });

  // The text item's width in the bars passport differs with the test's font:
  // only where its capsule ends is measured.
  for (final pose in [duoCover, duoInner]) {
    final DuoPose(:window, :left, tops: [first, second]) = pose;
    final GlassTestWindow(:size) = window;
    // Where the column starts.
    final end = size.width - 84;

    testWidgets('$window: the row is left with the title at its leading end, '
        'and the content starts 82 below the window and ends 34 above its '
        'bottom', (tester) async {
      late EdgeInsets padding;
      Widget page({Widget? title, Widget? largeTitle}) => _page(
        title: title,
        largeTitle: largeTitle,
        trailing: [barIcon('add')],
        toolbar: [barIcon('trash')],
        body: Builder(
          builder: (context) {
            padding = MediaQuery.paddingOf(context);
            return const SizedBox.expand();
          },
        ),
      );
      await _pump(tester, pose, page(title: const Text('Page')));
      expect(tester.getRect(find.text('Page')).left, 20);
      expect(tester.getCenter(find.text('Page')).dy, 24 + 24);
      expect(padding, const EdgeInsets.fromLTRB(0, 82, 84, 34));

      await _pump(tester, pose, page(largeTitle: const Text('Large')));
      expect(find.text('Large'), findsOneWidget);
      expect(tester.getRect(find.text('Large')).left, 20);
      expect(tester.getCenter(find.text('Large')).dy, 24 + 24);
      expect(
        tester.renderObject<RenderParagraph>(find.text('Large')).text.style,
        isA<TextStyle>()
            .having((style) => style.fontSize, 'size', 28)
            .having((style) => style.fontWeight, 'weight', FontWeight.w700),
      );
      expect(padding, const EdgeInsets.fromLTRB(0, 82, 84, 34));

      await _pump(
        tester,
        pose,
        page(title: const Text('Page')),
        direction: TextDirection.rtl,
      );
      expect(tester.getRect(find.text('Page')).right, end);
      expect(_at(tester, 'add').dx, left + 24);
    });

    testWidgets("$window: a view of the app's own as the title stands in the "
        'middle of the row, whatever is beside it, and its subtitle under it', (
      tester,
    ) async {
      Widget page(
        Widget title, {
        List<GlassBarEntry> trailing = const [],
      }) => GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: title,
          subtitle: const Text('Sub'),
          trailing: trailing,
        ),
        child: const SizedBox.expand(),
      );
      const key = Key('own');
      for (final own in const [
        SizedBox(key: key, width: 90, height: 30),
        Icon(key: key, IconData(0xe000)),
        Icon(key: key, IconData(0xf0000)),
        Row(
          key: key,
          mainAxisSize: MainAxisSize.min,
          children: [Icon(IconData(0xe000)), Text('Own')],
        ),
      ]) {
        for (final trailing in [
          const <GlassBarEntry>[],
          [const GlassBarItem(label: Text('Edit'), onPressed: _nothing)],
        ]) {
          await _pump(tester, pose, page(own, trailing: trailing));
          final middle = moreOrLessEquals((20 + end) / 2);
          expect(_at(tester, 'own').dx, middle, reason: '$own');
          expect(tester.getCenter(find.text('Sub')).dx, middle);
        }
      }

      await _pump(
        tester,
        pose,
        page(ColoredBox(color: const Color(0xFFFFFFFF), child: _text('Own'))),
      );
      expect(tester.getRect(find.text('Own')).left, 20);
      expect(tester.getRect(find.text('Sub')).left, 20);
    });

    testWidgets('$window: titles and views of an app stay in the rows, the '
        "navigation bar's together before the column", (tester) async {
      late EdgeInsets padding;
      await _pump(
        tester,
        pose,
        _page(
          leading: [
            const GlassBarItem(label: Text('Cancel'), onPressed: _nothing),
          ],
          trailing: [
            const GlassBarItem.custom(
              child: SizedBox(key: Key('switch'), width: 63, height: 28),
            ),
            const GlassBarSpacer(),
            const GlassBarItem(label: Text('Edit'), onPressed: _nothing),
            barIcon('add'),
          ],
          toolbar: [
            const GlassBarItem(label: Text('Select'), onPressed: _nothing),
            const GlassBarSpacer.flexible(),
            barIcon('trash'),
          ],
          body: Builder(
            builder: (context) {
              padding = MediaQuery.paddingOf(context);
              return const SizedBox.expand();
            },
          ),
        ),
      );
      final foot = size.height - 24;
      final [cancel, custom, edit, add, select, trash] = drawnGlassOf(tester);
      for (final row in [cancel, custom, edit]) {
        expect((row.top, row.height), (24, 48));
      }
      expect(edit.right, end);
      expect(edit.left - custom.right, 12);
      expect(custom.left - cancel.right, 12);
      expect(cancel.contains(tester.getCenter(find.text('Cancel'))), isTrue);
      expect(add, Rect.fromLTWH(left, first, 48, 48));
      expect(trash, Rect.fromLTWH(left, foot - 48, 48, 48));
      expect((select.left, select.top, select.height), (20, foot - 48, 48));
      expect(padding.bottom, 58);
    });

    testWidgets('$window: a pushed page has its chevron at the top of the '
        'column, over its own items, and its title at the leading end', (
      tester,
    ) async {
      await _pump(tester, pose, _page(trailing: [barIcon('add')]));
      expect(_at(tester, 'add').dy, first + 24);
      Navigator.of(tester.element(find.text('Page')))
          .push(
            GlassPageRoute<void>(
              builder: (_) => _page(
                title: const Text('Detail'),
                trailing: [barIcon('share')],
              ),
            ),
          )
          .ignore();
      await tester.settleMotion();
      expect(drawnGlassOf(tester), [
        Rect.fromLTWH(left, first, 48, 48),
        Rect.fromLTWH(left, second, 48, 48),
      ]);
      expect(
        tester.getCenter(find.backButton()),
        Offset(left + 24, first + 24),
      );
      expect(_at(tester, 'share').dy, second + 24);
      expect(tester.getRect(find.text('Detail')).left, 20);
      expect(find.bySemanticsLabel('Page'), findsOneWidget);

      await tester.tapAt(Offset(left + 24, first + 24));
      await tester.settleMotion();
      expect(find.text('Detail'), findsNothing);
      expect(drawnGlassOf(tester), [Rect.fromLTWH(left, first, 48, 48)]);
      expect(_at(tester, 'add').dy, first + 24);
    });

    testWidgets('$window: a scroll takes the title row away, point by point, '
        'and leaves the column', (tester) async {
      await _pump(
        tester,
        pose,
        _page(
          largeTitle: const Text('Large'),
          title: null,
          trailing: [
            const GlassBarItem(label: Text('Edit'), onPressed: _nothing),
            barIcon('add'),
          ],
          toolbar: [barIcon('trash')],
          body: ListView(
            children: [for (var i = 0; i < 40; i++) const SizedBox(height: 60)],
          ),
        ),
      );
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      final add = _at(tester, 'add');
      final trash = _at(tester, 'trash');
      for (final (offset, away) in const [
        (0.0, 0.0),
        (30.0, 30.0),
        (58.0, 58.0),
        (400.0, 58.0),
        (0.0, 0.0),
      ]) {
        position.jumpTo(offset);
        await tester.pump();
        expect(tester.getCenter(find.text('Large')).dy, 48 - away);
        expect(tester.getCenter(find.text('Edit')).dy, 48 - away);
        expect(_at(tester, 'add'), add);
        expect(_at(tester, 'trash'), trash);
      }
    });
  }

  // The row stops where iOS has it, 24 points of it still in the window.
  for (final (name, bar) in [
    (
      'a title of two lines and a button with text',
      const GlassNavigationBar(
        title: Text('Title'),
        subtitle: Text('Subtitle'),
        trailing: [GlassBarItem(label: Text('Edit'), onPressed: _nothing)],
      ),
    ),
    (
      'a large title of two lines on a color',
      const GlassNavigationBar(
        largeTitle: Text('Large'),
        largeSubtitle: Text('Subtitle'),
        style: GlassNavigationBarStyle(backgroundColor: Color(0xFFFF0000)),
      ),
    ),
  ]) {
    testWidgets('a scroll leaves nothing in the window of $name', (
      tester,
    ) async {
      final app = GlobalKey();
      duoCover.window.apply(tester);
      await tester.pumpWidget(
        RepaintBoundary(
          key: app,
          child: duoApp(
            GlassPageScaffold(
              navigationBar: bar,
              child: ListView(
                children: [
                  for (var i = 0; i < 40; i++) const SizedBox(height: 60),
                ],
              ),
            ),
            duoCover,
          ),
        ),
      );
      await tester.settleMotion();
      Future<Set<int>> colors() async {
        final pixels = await tester.runAsync(() async {
          final image =
              await (app.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData();
          image.dispose();
          return bytes!.buffer.asUint32List();
        });
        final width = duoCover.window.size.width.toInt();
        return {
          for (var y = 0; y < 82; y++)
            ...Uint32List.sublistView(pixels!, y * width, y * width + 382),
        };
      }

      expect(await colors(), hasLength(greaterThan(1)));
      await tester.scrollGlassContent(find.byType(ListView), 300);
      await tester.settleMotion();
      expect(await colors(), hasLength(1));
      await tester.scrollGlassContent(find.byType(ListView), -300);
      await tester.settleMotion();
      expect(await colors(), hasLength(greaterThan(1)));
    });
  }

  testWidgets('a search field under the title ends where the row does, folds '
      'first and then takes the row with it', (tester) async {
    for (final direction in TextDirection.values) {
      final search = GlassSearchController();
      addTearDown(search.dispose);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await _pump(
        tester,
        duoCover,
        KeyedSubtree(
          key: ValueKey(direction),
          child: GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              largeTitle: const Text('Page'),
              searchField: GlassSearchField(controller: search),
              trailing: [barIcon('add')],
            ),
            child: ListView(
              controller: scroll,
              children: const [SizedBox(height: 2000)],
            ),
          ),
        ),
        direction: direction,
      );
      Rect field() => tester.getRect(find.byType(GlassSearchField));
      final title = tester.getRect(find.text('Page'));
      expect((field().left, field().right), (20, 382));
      expect(field().top, 24 + 58);
      expect(_at(tester, 'add'), const Offset(394 + 24, 174 + 24));
      scroll.jumpTo(54);
      await tester.settleMotion();
      expect(tester.getRect(find.text('Page')).top, title.top);
      scroll.jumpTo(54 + 58);
      await tester.settleMotion();
      expect(tester.getRect(find.text('Page')).top, title.top - 58);
      expect(_at(tester, 'add'), const Offset(394 + 24, 174 + 24));
    }
  });

  testWidgets('a search field that comes to a scrolled page folds in place of '
      'the row, and gives it back as it goes', (tester) async {
    final search = GlassSearchController();
    addTearDown(search.dispose);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Widget page({required bool searched}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        largeTitle: const Text('Page'),
        searchField: searched ? GlassSearchField(controller: search) : null,
      ),
      child: ListView(
        controller: scroll,
        children: const [SizedBox(height: 2000)],
      ),
    );
    await _pump(tester, duoCover, page(searched: false));
    double title() => tester.getTopLeft(find.text('Page')).dy;
    final rest = title();
    scroll.jumpTo(30);
    await tester.pump();
    expect(title(), rest - 30);
    for (final searched in [true, false]) {
      await tester.pumpWidget(duoApp(page(searched: searched), duoCover));
      for (final frame in ['first', 'settled']) {
        expect(title(), searched ? rest : rest - 30, reason: '$frame frame');
        await tester.settleMotion();
      }
    }
  });

  testWidgets('a button in the column takes its touches, and its menu grows '
      'out of its group', (tester) async {
    final heard = <String>[];
    await _pump(
      tester,
      duoCover,
      _page(
        trailing: [
          barIcon('add', onPressed: () => heard.add('add')),
          const GlassBarItem(
            icon: SizedBox.square(key: Key('more'), dimension: 22),
            semanticLabel: 'more',
            menuChildren: [
              GlassMenuItem(title: 'Copy', onPressed: _nothing),
            ],
          ),
        ],
        toolbar: [barIcon('trash', onPressed: () => heard.add('trash'))],
      ),
    );
    await tester.tapAt(_at(tester, 'add'));
    await tester.tapAt(_at(tester, 'trash'));
    await tester.settleMotion();
    expect(heard, ['add', 'trash']);
    await tester.tapAt(_at(tester, 'more'));
    await tester.settleMotion();
    expect(find.text('Copy'), findsOneWidget);
    expect(heard, ['add', 'trash']);
  });

  for (final reduced in [false, true]) {
    testWidgets('the menu of a button whose group takes or loses another as it '
        'opens closes into the group as it is'
        '${reduced ? ', under Reduce Motion' : ''}', (tester) async {
      GlassBarItem item(String name, int color, {bool menu = false}) =>
          GlassBarItem(
            key: ValueKey(name),
            icon: SizedBox.square(
              key: Key(name),
              dimension: 22,
              child: ColoredBox(color: Color(color)),
            ),
            semanticLabel: name,
            onPressed: menu ? null : _nothing,
            menuChildren: menu
                ? const [GlassMenuItem(title: 'Copy', onPressed: _nothing)]
                : null,
          );
      Widget app({required bool extra}) => duoApp(
        MotionTraitsOverride(
          reduceMotion: reduced,
          child: _page(
            trailing: [
              if (extra) item('extra', 0xFFFF0000),
              item('add', 0xFF00FF00),
              item('more', 0xFF0000FF, menu: true),
            ],
          ),
        ),
        duoCover,
      );
      duoCover.window.apply(tester);
      for (final extra in [true, false]) {
        for (final (before, open) in [(3, 18), (3, 60), (12, 10)]) {
          await tester.pumpWidget(app(extra: extra));
          await tester.settleMotion();
          final probe = GlassContinuityProbe(tester)..sample();
          await tester.pumpWidget(app(extra: !extra));
          await probe.pump(before);
          await tester.tapAt(_at(tester, 'more'));
          await probe.pump(open);
          expect(find.text('Copy'), findsOneWidget);
          await tester.tapAt(const Offset(150, 500));
          await probe.pump(90);
          expect(
            probe.takeJumps(),
            isEmpty,
            reason: '${extra ? 'goes' : 'comes'}, $before, $open',
          );
          expect(find.text('Copy'), findsNothing);
        }
      }
    });
  }

  testWidgets('a button of the navigation bar that comes or goes leaves the '
      "toolbar's as they are, whatever the app draws them with", (
    tester,
  ) async {
    Widget page(List<String> trailing) => _page(
      trailing: [for (final name in trailing) barIcon(name)],
      toolbar: [
        for (final name in ['reply', 'trash'])
          GlassBarItem(
            icon: SizedBox(
              width: 22,
              height: 22,
              child: _Glyph(name),
            ),
            semanticLabel: name,
            onPressed: () {},
          ),
      ],
    );
    await _pump(tester, duoCover, page(['add', 'share']));
    List<State> glyphs() =>
        tester.stateList(find.byType(_Glyph, skipOffstage: false)).toList();
    final states = glyphs();
    expect(states, hasLength(2));
    for (final trailing in [
      ['add'],
      <String>[],
      ['add', 'share'],
    ]) {
      await tester.pumpWidget(duoApp(page(trailing), duoCover));
      await tester.pumpMotionFrames(4);
      expect(glyphs(), states);
      await tester.settleMotion();
      expect(glyphs(), states);
      expect(
        [
          for (final state in glyphs()) (state.widget as _Glyph).name,
        ],
        ['reply', 'trash'],
      );
    }
  });

  testWidgets("a toolbar's box ends where the row it keeps does", (
    tester,
  ) async {
    for (final (items, height) in [
      ([barIcon('trash')], 0.0),
      (
        [
          barIcon('trash'),
          GlassBarItem(label: const Text('Select'), onPressed: () {}),
        ],
        58.0,
      ),
    ]) {
      await _pump(tester, duoCover, _page(toolbar: items));
      expect(tester.getSize(find.byType(GlassToolbar)).height, height);
    }
  });

  testWidgets("a toolbar's button in the column takes a new theme", (
    tester,
  ) async {
    final colors = ValueNotifier(const Color(0xFF112233));
    addTearDown(colors.dispose);
    final page = GlassPageScaffold(
      toolbar: GlassToolbar(
        items: [
          GlassBarItem.prominent(
            icon: const SizedBox.square(dimension: 22),
            semanticLabel: 'done',
            onPressed: () {},
          ),
        ],
      ),
      child: const SizedBox.expand(),
    );
    duoCover.window.apply(tester);
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: colors,
        builder: (_, color, child) => GlassTheme(
          data: GlassThemeData(primaryColor: color),
          child: child!,
        ),
        child: duoApp(page, duoCover),
      ),
    );
    await tester.settleMotion();
    Set<Color> tints() => {
      for (final surface in tester.widgetList<GlassSurface>(
        find.byType(GlassSurface),
      ))
        ?surface.frame?.value.tint,
    };
    expect(tints(), {const Color(0xFF112233)});
    colors.value = const Color(0xFF445566);
    await tester.settleMotion();
    expect(tints(), {const Color(0xFF445566)});
  });

  testWidgets('a toolbar that goes leaves the groups over it where they '
      'stood', (tester) async {
    Widget page({required bool toolbar}) => _page(
      leading: [barIcon('back')],
      trailing: [barIcon('add')],
      toolbar: toolbar ? [barIcon('trash')] : null,
    );
    await _pump(tester, duoCover, page(toolbar: true));
    expect(drawnGlassOf(tester), hasLength(3));
    await _pump(tester, duoCover, page(toolbar: false));
    expect(drawnGlassOf(tester), [
      const Rect.fromLTWH(394, 174, 48, 48),
      const Rect.fromLTWH(394, 234, 48, 48),
    ]);
  });

  testWidgets('a window that comes to have the column, or another one, has '
      'its bars there at once', (tester) async {
    final page = _page(
      leading: [barIcon('back')],
      trailing: [barIcon('add')],
      toolbar: [barIcon('trash')],
    );
    await _pump(tester, duoCoverWithoutRoom, page);
    expect(_at(tester, 'back'), const Offset(44, 48));
    for (final pose in [duoCover, duoInner, duoCover]) {
      pose.window.apply(tester);
      await tester.pumpWidget(duoApp(page, pose));
      final [first, second] = pose.tops;
      final foot = pose.window.size.height - 24;
      for (final frame in ['first', 'settled']) {
        expect(drawnGlassOf(tester), [
          for (final top in [first, second, foot - 48])
            Rect.fromLTWH(pose.left, top, 48, 48),
        ], reason: '$frame frame');
        expect(_at(tester, 'back'), Offset(pose.left + 24, first + 24));
        expect(_at(tester, 'add'), Offset(pose.left + 24, second + 24));
        expect(_at(tester, 'trash'), Offset(pose.left + 24, foot - 24));
        await tester.settleMotion();
      }
    }
    duoCoverWithoutRoom.window.apply(tester);
    await tester.pumpWidget(duoApp(page, duoCoverWithoutRoom));
    expect(_at(tester, 'back'), const Offset(44, 48));
    expect(_at(tester, 'add'), const Offset(262 - 24, 48));
  });

  testWidgets('a page goes back while the menu of its button closes into the '
      'group the chevron joins', (tester) async {
    Widget page() => _page(
      trailing: [
        const GlassBarItem(
          key: ValueKey('more'),
          icon: SizedBox.square(dimension: 22),
          semanticLabel: 'more',
          menuChildren: [GlassMenuItem(title: 'Copy')],
        ),
      ],
    );
    await _pump(tester, duoInner, page());
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    for (final frames in [2, 8, 16]) {
      navigator.push(GlassPageRoute<void>(builder: (_) => page())).ignore();
      await tester.settleMotion();
      await tester.tap(find.bySemanticsLabel('more').last);
      await tester.settleMotion();
      expect(find.text('Copy'), findsOneWidget);
      await tester.tapAt(const Offset(400, 500));
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(microseconds: 16667));
      }
      navigator.pop();
      await tester.settleMotion();
      expect(tester.takeException(), isNull, reason: '$frames frames in');
      expect(find.text('Copy'), findsNothing);
    }
  });

  testWidgets('under Reduce Motion the items of a page dissolve on as the page '
      'below changes its own', (tester) async {
    final extra = ValueNotifier(true);
    addTearDown(extra.dispose);
    Widget page(Color color) => ValueListenableBuilder(
      valueListenable: extra,
      builder: (_, on, _) => _page(
        trailing: [
          for (final name in [if (on) 'extra', 'add', 'share'])
            GlassBarItem(
              key: ValueKey(name),
              icon: SizedBox.square(
                dimension: 22,
                child: ColoredBox(color: color),
              ),
              semanticLabel: name,
              onPressed: _nothing,
            ),
        ],
      ),
    );
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    const below = Color(0xFF305070);
    const over = Color(0xFF705030);
    await _pump(tester, duoCover, page(below));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    // The items fade out where they were for the first half of the pop.
    for (final frames in [4, 8, 13]) {
      extra.value = true;
      navigator.push(GlassPageRoute<void>(builder: (_) => page(over))).ignore();
      await tester.settleMotion();
      final probe = GlassContinuityProbe(tester)..sample();
      navigator.pop();
      await probe.pump(frames);
      extra.value = false;
      await probe.pump(60);
      expect(probe.takeJumps(), isEmpty, reason: '$frames frames in');
      await tester.settleMotion();
    }
  });

  testWidgets('a page that comes to have no column shows its large title '
      'alone from the first frame on', (tester) async {
    double titleShown() {
      final look = tester.widget<MotionTransition>(
        find
            .ancestor(
              of: find.text('Page'),
              matching: find.byWidgetPredicate(
                (widget) => widget is MotionTransition && widget.pose != null,
              ),
            )
            .first,
      );
      return look.pose!.value.opacity;
    }

    final page = _page(
      largeTitle: const Text('Large'),
      body: ListView(
        padding: EdgeInsets.zero,
        children: const [SizedBox(height: 2000)],
      ),
    );
    for (final pose in [duoInner, duoCover]) {
      await _pump(tester, pose, page);
      final classic = (
        window: pose == duoInner
            ? GlassTestWindows.duoInnerClassic
            : GlassTestWindows.duoCoverClassic,
        column: const GlassBarColumn(
          side: GlassBarColumnSide.right,
          reservedWidth: 0,
        ),
        cluster: null,
      );
      classic.window.apply(tester);
      await tester.pumpWidget(duoApp(page, classic));
      final large = tester.getTopLeft(find.text('Large'));
      expect(titleShown(), 0);
      await tester.settleMotion();
      expect(titleShown(), 0);
      expect(tester.getTopLeft(find.text('Large')), large);
      await tester.pumpWidget(const SizedBox());
    }
  });
}

void _nothing() {}
