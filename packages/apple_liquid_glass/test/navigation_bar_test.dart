import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart' show globalRect;

Widget _app(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    MediaQuery(
      data: MediaQueryData(
        size: GlassTestWindows.iPhone.size,
        devicePixelRatio: GlassTestWindows.iPhone.devicePixelRatio,
        padding: GlassTestWindows.iPhone.padding,
      ),
      child: Directionality(
        textDirection: direction,
        child: GlassTestScope(child: child),
      ),
    );

Widget _page({
  Widget? title,
  Widget? largeTitle,
  Widget? leading,
  Widget? trailing,
  ScrollController? controller,
}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: title,
    largeTitle: largeTitle,
    leading: [if (leading != null) GlassBarItem.custom(child: leading)],
    trailing: [if (trailing != null) GlassBarItem.custom(child: trailing)],
  ),
  child: GlassContentScroll(
    child: ListView(
      controller: controller,
      children: [
        for (var i = 0; i < 40; i++)
          SizedBox(height: 50, child: Text('Row $i')),
      ],
    ),
  ),
);

MotionPose _titleLook(WidgetTester tester) => tester
    .widgetList<MotionTransition>(find.byType(MotionTransition))
    .firstWhere((transition) => transition.pose != null)
    .pose!
    .value;

double _titleOpacity(WidgetTester tester) => _titleLook(tester).opacity;

bool _saysItPaints(RenderObject object) => switch (object.parent) {
  final parent? => parent.paintsChild(object) && _saysItPaints(parent),
  null => true,
};

void main() {
  testWidgets(
    'the search field of a page that was first read during a pull '
    'reads where it stands once the page is back',
    (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassPageScaffold(
            navigationBar: const GlassNavigationBar(
              largeTitle: Text('Trips'),
              searchField: GlassSearchField(placeholder: 'Search'),
            ),
            child: ListView(
              controller: scroll,
              children: [for (var i = 0; i < 40; i++) Text('Trip $i')],
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final field = find.byType(GlassSearchField);
      final finger = await tester.startGesture(const Offset(200, 500));
      for (var i = 0; i < 20; i++) {
        await finger.moveBy(const Offset(0, 12));
        await tester.pump(glassPumpStep);
      }
      expect(scroll.offset, lessThan(-40));
      // A screen reader starts.
      final semantics = tester.ensureSemantics();
      await tester.pump(glassPumpStep);
      await finger.up();
      await tester.settleMotion();
      expect(scroll.offset, 0);
      final [node] = find.semantics.byLabel('Search').evaluate().toList();
      expect(globalRect(tester, node), tester.getRect(field));
      semantics.dispose();
    },
    semanticsEnabled: false,
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets("a bar's background fills the page from its top, under the "
      'status bar, down to the end of the bar (bars-api passport)', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    const orange = Color(0xFFFF8D28);
    const style = GlassNavigationBarStyle(backgroundColor: orange);
    Finder fill() => find
        .ancestor(
          of: find.text('A'),
          matching: find.byWidgetPredicate(
            (widget) => widget is CustomPaint && widget.painter != null,
          ),
        )
        .first;
    await tester.pumpWidget(
      _app(
        const GlassPageScaffold(
          navigationBar: GlassNavigationBar(title: Text('A'), style: style),
          child: SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();
    expect(
      fill(),
      paints..rect(
        rect: const Rect.fromLTRB(0, -62, 402, 54),
        color: orange,
      ),
    );

    await tester.pumpWidget(
      _app(
        const Align(
          alignment: Alignment.topCenter,
          child: GlassNavigationBar(title: Text('A'), style: style),
        ),
      ),
    );
    await tester.pump();
    expect(
      fill(),
      paints..rect(rect: const Rect.fromLTRB(0, 0, 402, 54), color: orange),
    );
  });

  testWidgets('a bar without a page shows its title in the frame that takes '
      'its large title away, and hides it in the one that gives it', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    Future<double> shownWith({required bool large}) async {
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topCenter,
            child: GlassNavigationBar(
              title: const Text('A'),
              largeTitle: large ? const Text('Large') : null,
            ),
          ),
        ),
      );
      return _titleOpacity(tester);
    }

    expect(await shownWith(large: true), 0);
    expect(await shownWith(large: false), 1);
    expect(await shownWith(large: true), 0);
  });

  testWidgets('a title of text lets a hit through to what lies under the '
      'bar, and a title that takes input keeps it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app(_page(title: const Text('Notes'))));
    await tester.pump();
    final paragraph = tester.renderObject(find.text('Notes'));
    final hit = tester.hitTestOnBinding(tester.getCenter(find.text('Notes')));
    final targets = hit.path.map((entry) => entry.target);
    expect(targets, isNot(contains(paragraph)));
    expect(
      targets,
      contains(tester.renderObject(find.byType(Scrollable))),
      reason: 'the hit reaches the content under the bar',
    );

    var taps = 0;
    await tester.pumpWidget(
      _app(
        _page(
          title: GestureDetector(
            onTap: () => taps++,
            child: const Text('Notes'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Notes'));
    expect(taps, 1);

    await tester.pumpWidget(
      _app(
        _page(
          title: GlassButton(
            onPressed: () => taps++,
            child: const Text('Notes'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Notes'));
    await tester.pump(const Duration(seconds: 1));
    expect(taps, 2, reason: 'a glass button for a title is pressed');
  });

  testWidgets('the title is a heading node of its own, read after the '
      'leading side and before the page', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        _page(
          title: const Text('Settings'),
          leading: const Text('Back'),
        ),
      ),
    );
    await tester.pump();
    final title = tester.getSemantics(find.text('Settings'));
    expect(title.label, 'Settings');
    expect(title.flagsCollection.isHeader, isTrue);
    expect(title.childrenCount, 0);

    final order = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        node.label,
    ];
    expect(order.indexOf('Back'), lessThan(order.indexOf('Settings')));
    expect(order.indexOf('Settings'), lessThan(order.indexOf('Row 0')));
    semantics.dispose();
  });

  testWidgets('a pushed page reads its back button and title before its '
      'rows', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: _page(title: const Text('Library')),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (context) => _page(title: const Text('Settings')),
        ),
      ),
    );
    await tester.settleMotion();
    final order = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        node.label,
    ];
    final back = order.indexWhere((label) => label.contains('Library'));
    expect(back, isNonNegative, reason: '$order');
    expect(back, lessThan(order.indexOf('Settings')));
    expect(order.indexOf('Settings'), lessThan(order.indexOf('Row 0')));
    final node = tester.semantics.simulatedAccessibilityTraversal().firstWhere(
      (node) => node.label.contains('Library'),
    );
    expect(
      (Offset.zero & const Size(402, 874)).contains(
        globalRect(tester, node).center,
      ),
      isTrue,
      reason: 'the page slid in, and so did its nodes',
    );
    semantics.dispose();
  });

  testWidgets("the item padding is where the bar's outer items stand, "
      'after the window buttons on the same gap', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    late EdgeInsets padding;
    const lead = Key('lead');
    const trail = Key('trail');
    await tester.pumpWidget(
      _app(
        GlassEnvironmentOverride(
          windowControls: const GlassWindowControls(
            left: 80,
            lineCenter: 62 + 54 / 2,
          ),
          child: Builder(
            builder: (context) {
              padding = GlassNavigationBar.itemPaddingOf(context);
              return _page(
                title: const Text('Notes'),
                leading: const SizedBox(key: lead, width: 36, height: 36),
                trailing: const SizedBox(key: trail, width: 36, height: 36),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    expect(padding, const EdgeInsets.only(left: 80 + 16, right: 16));
    final leading = tester.getRect(find.byKey(lead));
    final trailing = tester.getRect(find.byKey(trail));
    // A custom item stands 4 inside its capsule.
    expect(leading.left, padding.left + 4);
    expect(402 - trailing.right, padding.right + 4);
  });

  testWidgets('a pushed page reads its toolbar after its rows', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: _page(title: const Text('Library')),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (context) => GlassPageScaffold(
            navigationBar: const GlassNavigationBar(title: Text('Notes')),
            toolbar: GlassToolbar(
              items: [
                GlassBarItem(
                  label: const Text('Share'),
                  semanticLabel: 'Share',
                  onPressed: () {},
                ),
              ],
            ),
            child: ListView(
              children: [
                for (var i = 0; i < 4; i++)
                  SizedBox(height: 50, child: Text('Row $i')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final order = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        node.label,
    ];
    final back = order.indexWhere((label) => label.contains('Library'));
    expect(back, lessThan(order.indexOf('Row 0')), reason: '$order');
    expect(order.indexOf('Row 3'), lessThan(order.indexOf('Share')));
    semantics.dispose();
  });

  testWidgets('a subtitle turns the title 15 semibold over 12 regular, the '
      'lines touching, centered where the title alone stands', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(
        const GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: Text('Inbox'),
            subtitle: Text('Updated just now'),
          ),
          child: SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();
    final title = tester.getRect(find.text('Inbox'));
    final subtitle = tester.getRect(find.text('Updated just now'));
    expect(title.top, moreOrLessEquals(62 + 5.67, epsilon: 0.5));
    expect(subtitle.top, moreOrLessEquals(62 + 23.67, epsilon: 0.5));
    expect(subtitle.top, moreOrLessEquals(title.bottom, epsilon: 0.5));
    expect(title.center.dx, moreOrLessEquals(201, epsilon: 0.5));
    expect(subtitle.center.dx, moreOrLessEquals(201, epsilon: 0.5));
    TextStyle styleOf(String text) => tester
        .widget<RichText>(
          find.descendant(of: find.text(text), matching: find.byType(RichText)),
        )
        .text
        .style!;
    expect(styleOf('Inbox').fontSize, 15);
    expect(styleOf('Inbox').fontWeight, FontWeight.w600);
    expect(styleOf('Updated just now').fontSize, 12);
  });

  testWidgets('a field in a box of its own size as the title takes and loses a '
      'subtitle', (tester) async {
    Widget app({required bool subtitled}) => GlassTestApp(
      home: GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const SizedBox(
            width: 160,
            height: 36,
            child: GlassTextField(placeholder: 'Name'),
          ),
          subtitle: subtitled ? const Text('Other') : null,
        ),
        child: const SizedBox.expand(),
      ),
    );
    for (final subtitled in [false, true, false]) {
      await tester.pumpWidget(app(subtitled: subtitled));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'subtitle: $subtitled');
    }
  });

  testWidgets('the title and its subtitle take none of the ambient text '
      'style', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Future<void> pumpUnder(GlassNavigationBar bar) => tester.pumpWidget(
      _app(
        DefaultTextStyle(
          style: const TextStyle(
            height: 3,
            decoration: TextDecoration.underline,
          ),
          textAlign: TextAlign.right,
          child: GlassPageScaffold(
            navigationBar: bar,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    void expectOwn(String text) {
      final paragraph = tester.widget<RichText>(
        find.descendant(of: find.text(text), matching: find.byType(RichText)),
      );
      expect(paragraph.text.style!.height, isNot(3), reason: text);
      expect(paragraph.text.style!.decoration, isNull, reason: text);
      expect(paragraph.textAlign, TextAlign.start, reason: text);
    }

    await pumpUnder(const GlassNavigationBar(title: Text('Inbox')));
    await tester.pump();
    expectOwn('Inbox');
    await pumpUnder(
      const GlassNavigationBar(
        title: Text('Inbox'),
        subtitle: Text('Updated just now'),
      ),
    );
    await tester.pump();
    expectOwn('Inbox');
    expectOwn('Updated just now');
  });

  testWidgets('on a 440 point phone the large title and the outer items '
      'stand 20 points in', (tester) async {
    tester.view.physicalSize = const Size(440 * 3, 956 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(440, 956),
          devicePixelRatio: 3,
          padding: EdgeInsets.only(top: 62, bottom: 34),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GlassEnvironmentOverride(
            formFactor: GlassFormFactor.phone,
            child: GlassTestScope(
              child: GlassPageScaffold(
                navigationBar: GlassNavigationBar(
                  largeTitle: const Text('Library'),
                  trailing: [
                    GlassBarItem(
                      icon: const SizedBox.square(
                        key: Key('add'),
                        dimension: 22,
                      ),
                      semanticLabel: 'Add',
                      onPressed: () {},
                    ),
                  ],
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    Rect rectOf(Element element) {
      final box = element.renderObject! as RenderBox;
      return box.localToGlobal(Offset.zero) & box.size;
    }

    final large = [
      for (final element in find.text('Library').evaluate()) rectOf(element),
    ].reduce((a, b) => a.height > b.height ? a : b);
    expect(large.left, moreOrLessEquals(20, epsilon: 0.01));
    expect(
      tester.getCenter(find.byKey(const Key('add'))).dx,
      moreOrLessEquals(440 - 20 - 22, epsilon: 0.01),
    );
  });

  testWidgets('a large title in the bar stands in the row at 34 points bold '
      'from the leading side, 11.67 down, with no area under the row', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            largeTitle: const Text('Library'),
            largeTitleInBar: true,
            trailing: [
              GlassBarItem(
                icon: const SizedBox.square(dimension: 22),
                semanticLabel: 'Add',
                onPressed: () {},
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();
    final bar = tester.widget<GlassNavigationBar>(
      find.byType(GlassNavigationBar),
    );
    expect(bar.preferredSize.height, 54);
    expect(find.text('Library'), findsOneWidget);
    final title = tester.getRect(find.text('Library'));
    expect(title.left, moreOrLessEquals(16, epsilon: 0.01));
    expect(title.top, moreOrLessEquals(62 + 11.67, epsilon: 0.01));
    final style = tester
        .widget<RichText>(
          find.descendant(
            of: find.text('Library'),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!;
    expect(style.fontSize, 34);
    expect(style.fontWeight, FontWeight.w700);
  });

  testWidgets('a large subtitle stands 38.33 under the large title in 11 '
      'point medium, and the bar grows to 125.33', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(
        const GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            largeTitle: Text('Inbox'),
            largeSubtitle: Text('3 unread'),
          ),
          child: SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();
    final bar = tester.widget<GlassNavigationBar>(
      find.byType(GlassNavigationBar),
    );
    expect(bar.preferredSize.height, moreOrLessEquals(125.33, epsilon: 0.01));
    final title = tester.getRect(find.text('Inbox').last);
    final subtitle = tester.getRect(find.text('3 unread'));
    expect(subtitle.top - title.top, moreOrLessEquals(38.33, epsilon: 0.01));
    final style = tester
        .widget<RichText>(
          find.descendant(
            of: find.text('3 unread'),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!;
    expect(style.fontSize, 11);
    expect(style.fontWeight, FontWeight.w500);
  });

  testWidgets('the inline title sits on the center when it fits, else from '
      'the leading side, level with the capsules', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    const side = SizedBox(width: 36, height: 36);
    await tester.pumpWidget(
      _app(_page(title: const Text('Title'), leading: side, trailing: side)),
    );
    await tester.pump();
    expect(tester.getCenter(find.text('Title')).dx, 201);
    expect(tester.getCenter(find.text('Title')).dy, 62 + 22);
    await tester.pumpWidget(
      _app(
        _page(
          title: const Text('A title much too long to stand centered'),
          leading: const SizedBox(width: 120, height: 36),
          trailing: side,
        ),
      ),
    );
    await tester.pump();
    final title = tester.getRect(
      find.text('A title much too long to stand centered'),
    );
    expect(title.left, 16 + 128 + 12);
    expect(title.right, lessThanOrEqualTo(402 - 16 - 44 - 12));
  });

  testWidgets('an inline title wider than 75 points goes once its room is '
      'narrower, and a narrower one truncates down to nothing', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    Future<bool> shown(String text, {required double room}) async {
      await tester.pumpWidget(
        _app(
          _page(
            title: Text(text),
            trailing: SizedBox(width: 350 - room, height: 36),
          ),
        ),
      );
      await tester.settleMotion();
      final read = find.semantics.byLabel(text).evaluate().isNotEmpty;
      final layout = find.ancestor(
        of: find.text(text),
        matching: find.byType(CustomSingleChildLayout),
      );
      final painted = paints..paragraph();
      expect(layout, read ? painted : isNot(painted));
      expect(_saysItPaints(tester.renderObject(find.text(text))), read);
      return read;
    }

    // The test font draws 17 points a letter.
    expect(await shown('Hi', room: 50), isTrue);
    expect(await shown('Abcd', room: 20), isTrue);
    expect(await shown('Abcd', room: 0), isFalse);
    expect(await shown('A long title', room: 50), isFalse);
    expect(await shown('A long title', room: 70), isFalse);
    expect(await shown('A long title', room: 75), isTrue);
    expect(await shown('A long title', room: 80), isTrue);
    semantics.dispose();
  });

  testWidgets('a finger on a bar button lifts its capsule at once, and the '
      'tap presses the button', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    var pressed = 0;
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Title'),
            trailing: [
              GlassBarItem(
                icon: const SizedBox.square(dimension: 22),
                semanticLabel: 'Edit',
                onPressed: () => pressed++,
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();
    double widest() => tester
        .widgetList<GlassSurface>(find.byType(GlassSurface))
        .map((surface) => surface.frame?.value.scaleX ?? 1)
        .fold(1, (a, b) => a > b ? a : b);
    expect(widest(), 1);
    final gesture = await tester.startGesture(
      globalRect(
        tester,
        tester.getSemantics(find.bySemanticsLabel('Edit')),
      ).center,
    );
    await tester.pumpMotionFrames(5);
    expect(widest(), greaterThan(1.05));
    await gesture.up();
    await tester.settleMotion();
    expect(pressed, 1);
    expect(widest(), 1);
  });

  testWidgets('right to left, the leading capsule stands at the right', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(
        _page(
          title: const Text('Title'),
          leading: const SizedBox(key: Key('leading'), width: 36, height: 36),
        ),
        direction: TextDirection.rtl,
      ),
    );
    await tester.pump();
    expect(
      tester.getTopRight(find.byKey(const Key('leading'))).dx,
      402 - 16 - 4,
    );
  });

  testWidgets('a large title scrolls away with the content, then the '
      'inline title rises in', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(_page(largeTitle: const Text('Notes'), controller: controller)),
    );
    await tester.pump();
    expect(tester.getTopLeft(find.text('Row 0')).dy, 62 + 54 + 52);
    final large = find.text('Notes').last;
    final rest = tester.getTopLeft(large).dy;
    expect(_titleOpacity(tester), 0);
    controller.jumpTo(20);
    await tester.pump();
    expect(tester.getTopLeft(large).dy, rest - 20);
    await tester.settleMotion();
    expect(controller.offset, 20);
    expect(_titleOpacity(tester), 0);
    controller.jumpTo(60);
    await tester.pump(glassPumpStep);
    expect(_titleOpacity(tester), 1);
    controller.jumpTo(0);
    await tester.pump(glassPumpStep);
    await tester.timedDrag(
      find.byType(ListView),
      const Offset(0, -120),
      const Duration(milliseconds: 600),
    );
    await tester.pump(glassPumpStep);
    expect(_titleOpacity(tester), inExclusiveRange(0, 1));
    await tester.settleMotion();
    expect(_titleOpacity(tester), 1);
  });

  testWidgets('a phone turned sideways has the inline title in place of the '
      'large one, and turned back the large one again', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    Future<void> turn(GlassTestWindow window) async {
      window.apply(tester);
      await tester.pump();
    }

    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: _page(largeTitle: const Text('Notes'), controller: controller),
      ),
    );
    await tester.settleMotion();
    expect(find.text('Notes'), findsNWidgets(2));
    expect(_titleOpacity(tester), 0);
    final upright = tester.getTopLeft(find.text('Row 0')).dy;
    expect(upright, 62 + 54 + 52);

    await turn(GlassTestWindows.iPhoneLandscape);
    expect(find.text('Notes'), findsOneWidget);
    await tester.settleMotion();
    expect(_titleOpacity(tester), 1);
    expect(tester.getTopLeft(find.text('Row 0')).dy, 24 + 54);

    await turn(GlassTestWindows.iPhone);
    expect(find.text('Notes'), findsNWidgets(2));
    await tester.settleMotion();
    expect(_titleOpacity(tester), 0);
    expect(tester.getTopLeft(find.text('Row 0')).dy, upright);
  });

  testWidgets('a phone held sideways keeps a large title that stands in the '
      'row, and an iPad window every one', (tester) async {
    GlassTestWindows.iPhoneLandscape.apply(tester);
    await tester.pumpWidget(
      const GlassTestApp(
        home: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            largeTitle: Text('Notes'),
            largeTitleInBar: true,
          ),
          child: SizedBox.expand(),
        ),
      ),
    );
    await tester.settleMotion();
    expect(tester.getTopLeft(find.text('Notes')).dx, lessThan(100));

    GlassTestWindows.iPadFull.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        key: UniqueKey(),
        home: _page(largeTitle: const Text('Notes')),
      ),
    );
    await tester.settleMotion();
    expect(find.text('Notes'), findsNWidgets(2));
  });

  testWidgets('under Reduce Motion from the tree the inline title switches '
      'in the frame the content passes it, without a rise', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      MotionTraitsOverride(
        reduceMotion: true,
        child: _app(_page(largeTitle: const Text('Notes'))),
      ),
    );
    await tester.pump();
    expect(_titleOpacity(tester), 0);
    await tester.timedDrag(
      find.byType(ListView),
      const Offset(0, -120),
      const Duration(milliseconds: 600),
    );
    await tester.pump(glassPumpStep);
    expect(_titleLook(tester), MotionPose.identity);
  });

  group('at the third accessibility text size', () {
    // Body text draws at 40 points there.
    const scaler = TextScaler.linear(40 / 17);

    Widget sized(TextScaler scaler, Widget page) => _app(
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: page,
        ),
      ),
    );

    double drawnSize(WidgetTester tester, Finder text) {
      final line = tester.widget<RichText>(
        find.descendant(of: text, matching: find.byType(RichText)),
      );
      return line.textScaler.scale(line.text.style!.fontSize!);
    }

    testWidgets('a large title is 52 points in an area of 65.67, which the '
        'content starts under, scrolls under and snaps to', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        sized(
          scaler,
          _page(largeTitle: const Text('Notes'), controller: controller),
        ),
      );
      await tester.pump();
      final large = find.text('Notes').last;
      expect(drawnSize(tester, large), moreOrLessEquals(52));
      expect(
        tester.getTopLeft(find.text('Row 0')).dy,
        moreOrLessEquals(62 + 119.67, epsilon: 0.01),
      );
      controller.jumpTo(60);
      await tester.pump(glassPumpStep);
      expect(_titleOpacity(tester), 0);
      controller.jumpTo(66);
      await tester.pump(glassPumpStep);
      expect(_titleOpacity(tester), 1);
      controller.jumpTo(0);
      await tester.pump(glassPumpStep);
      await tester.timedDrag(
        find.byType(ListView),
        const Offset(0, -50),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(controller.offset, closeTo(65.67, 0.5));
    });

    testWidgets('a large title that snaps under the bar fades the title in the '
        'bar in where its last step takes it there', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        sized(
          const TextScaler.linear(1.35),
          _page(largeTitle: const Text('Notes'), controller: controller),
        ),
      );
      await tester.pump();
      await tester.timedDrag(
        find.byType(ListView),
        const Offset(0, -36),
        const Duration(milliseconds: 600),
      );
      final shown = <double>[];
      for (var i = 0; i < 80; i++) {
        await tester.pump(glassPumpStep);
        shown.add(_titleOpacity(tester));
      }
      expect(controller.offset, moreOrLessEquals(54, epsilon: 0.01));
      expect(shown.first, 0);
      expect(shown.last, 1);
      for (var i = 1; i < shown.length; i++) {
        expect(shown[i] - shown[i - 1], lessThan(0.3), reason: '$i');
      }
    });

    testWidgets('the page starts under a large title as high as iOS makes its '
        'area at each text size', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      // The size of body text at each setting, from extra small to the largest
      // accessibility one, and the area's height there on the iOS 27.3
      // simulator.
      const measured = {
        14: 52,
        15: 52,
        16: 52,
        17: 52,
        19: 52,
        21: 52.33,
        23: 54,
        28: 58,
        33: 61.67,
        40: 65.67,
        47: 69.33,
        53: 73,
      };
      for (final MapEntry(key: body, value: height) in measured.entries) {
        await tester.pumpWidget(
          sized(
            TextScaler.linear(body / 17),
            _page(largeTitle: const Text('Trips')),
          ),
        );
        await tester.pump();
        expect(
          tester.getTopLeft(find.text('Row 0')).dy - 62 - 54,
          moreOrLessEquals(height.toDouble(), epsilon: 0.01),
          reason: 'body text of $body points',
        );
      }
    });

    testWidgets('the page starts 52 points under the row at the default text '
        'size where a point is no whole number of pixels', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      tester.view
        ..devicePixelRatio = 2.625
        ..physicalSize = GlassTestWindows.iPhone.size * 2.625;
      await tester.pumpWidget(
        sized(TextScaler.noScaling, _page(largeTitle: const Text('Trips'))),
      );
      await tester.pump();
      expect(
        tester.getTopLeft(find.text('Row 0')).dy - 62 - 54,
        moreOrLessEquals(52, epsilon: 0.01),
      );
    });

    testWidgets('a text size set under a shown page moves the content and '
        'the inline title with the area', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final page = _page(
        largeTitle: const Text('Notes'),
        controller: controller,
      );
      await tester.pumpWidget(sized(TextScaler.noScaling, page));
      controller.jumpTo(55);
      await tester.settleMotion();
      expect(_titleOpacity(tester), 1);
      await tester.pumpWidget(sized(scaler, page));
      await tester.settleMotion();
      expect(
        tester.getTopLeft(find.text('Row 0', skipOffstage: false)).dy,
        moreOrLessEquals(62 + 119.67 - controller.offset, epsilon: 0.01),
      );
      expect(_titleOpacity(tester), controller.offset >= 65 ? 1 : 0);
    });

    testWidgets('a large subtitle and a search field stand under the grown '
        'title', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        sized(
          scaler,
          const GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              largeTitle: Text('Inbox'),
              largeSubtitle: Text('3 unread'),
              searchField: GlassSearchField(),
            ),
            child: SizedBox.expand(),
          ),
        ),
      );
      await tester.pump();
      const title = GlassTextRole.largeTitle;
      final large = tester.getRect(find.text('Inbox').last);
      final subtitle = tester.getRect(find.text('3 unread'));
      expect(
        subtitle.top - large.top,
        moreOrLessEquals(
          38.33 + title.lineHeightFor(scaler) - title.lineHeight,
          epsilon: 0.01,
        ),
      );
      expect(
        tester.getRect(find.byType(GlassSearchField)).top,
        greaterThan(subtitle.bottom),
      );
    });
  });

  testWidgets('a scroll left with the large title partly away springs to '
      'the nearer end', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(_page(largeTitle: const Text('Notes'), controller: controller)),
    );
    await tester.pump();
    await tester.timedDrag(
      find.byType(ListView),
      const Offset(0, -20),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
    await tester.timedDrag(
      find.byType(ListView),
      const Offset(0, -36),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();
    expect(controller.offset, closeTo(52, 0.5));
  });

  testWidgets('the edge under a large title bar is hard and covers only the '
      'row, once the title has gone', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(_page(largeTitle: const Text('Notes'), controller: controller)),
    );
    await tester.pump();
    final top = tester
        .widgetList<GlassScrollEdgeBand>(find.byType(GlassScrollEdgeBand))
        .map((edge) => edge.details)
        .firstWhere((details) => details.edge == AxisDirection.up);
    expect(top.hard, isTrue);
    expect(top.extent, 62 + 54);
    expect(top.systemExtent, 62, reason: 'the status bar, not the bar');
    controller.jumpTo(40);
    await tester.settleMotion();
    expect(top.presence.value, 0);
    controller.jumpTo(100);
    await tester.settleMotion();
    expect(top.presence.value, 1);
  });

  testWidgets('the theme colors the titles', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _app(
        GlassTheme(
          data: const GlassThemeData(
            styles: [
              GlassNavigationBarStyle(
                foregroundColor: Color(0xFF123456),
              ),
            ],
          ),
          child: _page(title: const Text('Title')),
        ),
      ),
    );
    final style = DefaultTextStyle.of(tester.element(find.text('Title'))).style;
    expect(style.color, isSameColorAs(const Color(0xFF123456)));
    expect(style.fontSize, 17);
  });

  testWidgets('a tab scaffold that rebuilds leaves the page its scroll view: '
      'the large title stays away', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    late StateSetter rebuild;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return GlassTabScaffold(
              tabs: [
                for (final name in ['One', 'Two'])
                  GlassTab(
                    id: name,
                    icon: const SizedBox(),
                    label: Text(name),
                    builder: (context) => _page(largeTitle: const Text('Big')),
                  ),
              ],
            );
          },
        ),
      ),
    );
    await tester.settleMotion();
    final context = tester.element(find.byType(GlassContentScroll));
    final chrome = context.getInheritedWidgetOfExactType<GlassChrome>()!;
    final scroll = chrome.active.value;
    expect(scroll, isNotNull);
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.settleMotion();
    final followed = <MotionScroll?>[];
    chrome.active.addListener(() => followed.add(chrome.active.value));

    rebuild(() {});
    await tester.pump(glassPumpStep);
    await tester.pump(glassPumpStep);

    expect(followed, isEmpty);
    expect(chrome.active.value, same(scroll));
  });

  testWidgets('the title takes the bar style, then the theme style, then '
      'label', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Color? title() =>
        DefaultTextStyle.of(tester.element(find.text('Title'))).style.color;
    Widget page({GlassNavigationBarStyle? style}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: const Text('Title'),
        style: style,
      ),
      child: const SizedBox.expand(),
    );
    const themed = GlassThemeData(
      styles: [GlassNavigationBarStyle(foregroundColor: Color(0xFF123456))],
    );
    await tester.pumpWidget(_app(page()));
    expect(
      title(),
      isSameColorAs(GlassColors.label.resolvedWith(const GlassTraits())),
    );

    await tester.pumpWidget(_app(GlassTheme(data: themed, child: page())));
    expect(title(), isSameColorAs(const Color(0xFF123456)));

    await tester.pumpWidget(
      _app(
        GlassTheme(
          data: themed,
          child: page(
            style: const GlassNavigationBarStyle(
              foregroundColor: Color(0xFF654321),
            ),
          ),
        ),
      ),
    );
    expect(title(), isSameColorAs(const Color(0xFF654321)));
  });

  testWidgets('a title is read where it stands as its page moves by its key', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final page = GlobalKey();
    Future<void> show({required bool subtitled, required bool aside}) async {
      final scaffold = GlassPageScaffold(
        key: page,
        navigationBar: GlassNavigationBar(
          title: const Text('Inbox'),
          subtitle: subtitled ? const Text('A subtitle, and wide') : null,
        ),
        child: const SizedBox.expand(),
      );
      await tester.pumpWidget(
        GlassTestApp(
          home: aside
              ? Padding(
                  padding: const EdgeInsets.only(left: 100),
                  child: scaffold,
                )
              : Center(child: scaffold),
        ),
      );
      await tester.settleMotion();
      final node = tester.getSemantics(find.text('Inbox'));
      // One node with its subtitle.
      expect(
        globalRect(tester, node).topCenter,
        offsetMoreOrLessEquals(
          tester.getRect(find.text('Inbox')).topCenter,
          epsilon: 0.5,
        ),
        reason: 'subtitled $subtitled, aside $aside',
      );
    }

    await show(subtitled: false, aside: false);
    await show(subtitled: false, aside: true);
    await show(subtitled: false, aside: false);
    await show(subtitled: true, aside: true);
    await show(subtitled: false, aside: false);
    semantics.dispose();
  });
}
