import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/tab_bar.dart';

const _iPadPro11Landscape = Size(1210, 834);
const _iPadPro13Portrait = Size(1032, 1376);
const _phone = Size(402, 874);

class const _Page(final String name) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(title: Text('$name bar')),
    child: ListView(
      children: [
        GestureDetector(
          onTap: () =>
              GlassTabStack.of(context)
                  .push(GlassPage(child: _Page('$name.next'))),
          child: Text('$name page'),
        ),
      ],
    ),
  );
}

Future<void> _pump(
  WidgetTester tester,
  GlassTabController controller,
  Size size, {
  bool list = false,
  bool disabledThird = false,
  bool withThird = true,
  Map<ShortcutActivator, Intent>? shortcuts,
  VoidCallback? onReselected,
  GlassSearchController? search,
  Map<Type, Action<Intent>> above = const {},
  GlassTabLayoutPolicy layout = const GlassTabLayoutPolicy.automatic(),
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: GlassTestScope(
        child: InputCommands(
          actions: above,
          child: GlassTabScaffold(
            controller: controller,
            layout: layout,
            shortcuts: shortcuts,
            search: search == null
                ? null
                : GlassTabBarSearch(controller: search),
            searchBuilder: search == null
                ? null
                : (context) => const _Page('Search'),
            tabs: [
              GlassTab(
                id: 'one',
                icon: const SizedBox.square(dimension: 24),
                label: const Text('One'),
                builder: (context) => const _Page('One'),
                onReselected: onReselected,
                detailPlaceholderBuilder: list
                    ? (context) => const Text('Nothing open')
                    : null,
              ),
              GlassTab(
                id: 'two',
                icon: const SizedBox.square(dimension: 24),
                label: const Text('Two'),
                builder: (context) => const _Page('Two'),
              ),
              if (withThird)
                GlassTab(
                  id: 'three',
                  icon: const SizedBox.square(dimension: 24),
                  label: const Text('Three'),
                  builder: (context) => const _Page('Three'),
                  enabled: !disabledThird,
                ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.settleMotion();
}

Future<void> _press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool control = false,
}) => _chord(tester, key, meta: true, control: control);

Future<void> _chord(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool meta = false,
  bool control = false,
}) async {
  if (control) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  if (meta) await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
  await tester.sendKeyEvent(key);
  if (meta) await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
  if (control) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.settleMotion();
}

Future<void> _toggle(WidgetTester tester) =>
    _press(tester, LogicalKeyboardKey.keyS, control: true);

// Whether the primary focus encloses what [finder] finds.
bool _focusEncloses(Finder finder) {
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) return false;
  var encloses = false;
  finder.evaluate().single.visitAncestorElements((element) {
    encloses = identical(element, focused);
    return !encloses;
  });
  return encloses;
}

// The keys the scaffold and the split view bind by default are the Mac's
// and the iPhone's: the tests that press them run as macOS.
final _macOS = TargetPlatformVariant.only(TargetPlatform.macOS);

void main() {
  // A deep link, or an app restored: the list, built after the letters beside
  // it, took the focus from them, and again with each window it was built for.
  for (final resized in [false, true]) {
    testWidgets(
      'Escape goes back in the pages a tab came up with beside its list'
      '${resized ? ' in a window that changed' : ''}',
      (tester) async {
        final controller = GlassTabController(initialTab: 'one')
          ..push('one', const GlassPage(child: _Page('Letter')))
          ..push('one', const GlassPage(child: _Page('Next')));
        addTearDown(controller.dispose);
        await _pump(tester, controller, _iPadPro11Landscape, list: true);
        await tester.settleMotion();
        if (resized) {
          tester.view.physicalSize = const Size(1200, 800) * 2;
          await tester.settleMotion();
        }
        expect(find.text('One page').hitTestable(), findsOneWidget);
        expect(find.text('Next page').hitTestable(), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.settleMotion();
        expect(controller.pagesOf('one'), hasLength(1));

        // With no page left the keys are the list's.
        controller.pop('one');
        await tester.settleMotion();
        expect(
          FocusManager.instance.primaryFocus!.rect.right,
          lessThan(tester.getRect(find.text('Nothing open')).left),
        );
      },
      variant: _macOS,
    );
  }

  // A tap on a row, and on another tab before the next frame. The other tab is
  // built for the first time and gave the focus back to the list the page was
  // going over.
  testWidgets(
    'a page put into a tab as another is selected takes the keys as its tab '
    'comes back',
    (tester) async {
      final controller = GlassTabController(initialTab: 'one');
      addTearDown(controller.dispose);
      await _pump(tester, controller, _phone);
      controller
        ..push('one', const GlassPage(child: _Page('Letter')))
        ..selectedTab = 'two';
      await tester.settleMotion();
      controller.selectedTab = 'one';
      await tester.settleMotion();
      expect(find.text('Letter page').hitTestable(), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.settleMotion();
      expect(controller.pagesOf('one'), isEmpty);
    },
  );

  testWidgets('control-command-S hides and shows the tab sidebar, with '
      'nothing focused by the test', (tester) async {
    final controller = GlassTabController(initialTab: 'two');
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11Landscape);
    expect(find.byType(GlassTabSidebar), findsOneWidget);
    await _toggle(tester);
    expect(controller.showsSidebar, isFalse);
    expect(find.byType(GlassTabSidebar), findsNothing);
    await _toggle(tester);
    expect(controller.showsSidebar, isTrue);
    expect(find.byType(GlassTabSidebar), findsOneWidget);
  }, variant: _macOS);

  testWidgets('the key shows the sidebar over the content too, and hides '
      'it', (tester) async {
    final controller = GlassTabController(initialTab: 'two');
    addTearDown(controller.dispose);
    await _pump(
      tester,
      controller,
      _iPadPro13Portrait,
      layout: GlassTabLayoutPolicy.custom(
        (environment, size) => const GlassTabLayout.sidebar(),
      ),
    );
    expect(find.byType(GlassTabSidebar), findsNothing);
    await _toggle(tester);
    expect(controller.showsSidebar, isTrue);
    await _toggle(tester);
    expect(controller.showsSidebar, isFalse);
  }, variant: _macOS);

  testWidgets('on a list tab the key hides and shows its list column, and '
      'leaves the tab sidebar alone', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11Landscape, list: true);
    final split = controller.splitOf('one');
    expect(split.isShowing(GlassSplitViewColumn.primary), isTrue);
    await _toggle(tester);
    expect(split.isShowing(GlassSplitViewColumn.primary), isFalse);
    expect(controller.showsSidebar, isNull);
    await _toggle(tester);
    expect(split.isShowing(GlassSplitViewColumn.primary), isTrue);
    expect(controller.showsSidebar, isNull);
  }, variant: _macOS);

  testWidgets('an alert over the scaffold keeps the key from it', (
    tester,
  ) async {
    final controller = GlassTabController(initialTab: 'two');
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11Landscape);
    unawaited(
      showGlassAlert(
        context: tester.element(find.text('Two page')),
        title: const Text('Alert'),
        actions: const [GlassAlertCancel(child: Text('Cancel'))],
      ),
    );
    await tester.settleMotion();
    expect(find.text('Alert'), findsOneWidget);
    await _toggle(tester);
    expect(controller.showsSidebar, isNull);
    expect(find.byType(GlassTabSidebar), findsOneWidget);
  }, variant: _macOS);

  testWidgets('where nothing can be toggled the key goes on to the '
      'commands above', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    var heard = 0;
    await _pump(
      tester,
      controller,
      _phone,
      above: {
        GlassToggleSidebarIntent: CallbackAction<GlassToggleSidebarIntent>(
          onInvoke: (_) => heard++,
        ),
      },
    );
    await _toggle(tester);
    expect(heard, 1);
  }, variant: _macOS);

  testWidgets('a scaffold given no shortcuts binds no keys', (tester) async {
    final controller = GlassTabController(initialTab: 'two');
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11Landscape, shortcuts: const {});
    await _toggle(tester);
    expect(controller.showsSidebar, isNull);
    expect(find.byType(GlassTabSidebar), findsOneWidget);
  });

  testWidgets(
    'with no shortcuts given the scaffold binds the keys of the platform: '
    'control-command-S toggles the sidebar on macOS and iOS, nothing on '
    'Windows, Linux and Android',
    (tester) async {
      final controller = GlassTabController(initialTab: 'two');
      addTearDown(controller.dispose);
      await _pump(tester, controller, _iPadPro11Landscape);
      await _toggle(tester);
      final binds = switch (defaultTargetPlatform) {
        TargetPlatform.macOS || TargetPlatform.iOS => true,
        _ => false,
      };
      expect(controller.showsSidebar, binds ? isFalse : isNull);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.iOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.android,
    }),
  );

  testWidgets('the number shortcuts select a tab, but not a disabled one', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(
      tester,
      controller,
      _iPadPro11Landscape,
      disabledThird: true,
      shortcuts: {
        ...GlassToggleSidebarIntent.defaultShortcutsFor(TargetPlatform.macOS),
        ...GlassSelectTabIntent.numberShortcutsFor(TargetPlatform.macOS),
      },
    );
    await _press(tester, LogicalKeyboardKey.digit2);
    expect(controller.selectedTab, 'two');
    await _press(tester, LogicalKeyboardKey.digit3);
    expect(controller.selectedTab, 'two');
    await _press(tester, LogicalKeyboardKey.digit9);
    expect(controller.selectedTab, 'two');
    await _press(tester, LogicalKeyboardKey.digit1);
    expect(controller.selectedTab, 'one');
  });

  testWidgets('the number keys follow the platform: control-digit on Windows '
      'and Linux, as browsers bind their tabs, command-digit on macOS and '
      'iOS', (tester) async {
    for (final (platform, command) in [
      (TargetPlatform.windows, false),
      (TargetPlatform.linux, false),
      (TargetPlatform.macOS, true),
      (TargetPlatform.iOS, true),
    ]) {
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      await _pump(
        tester,
        controller,
        _iPadPro11Landscape,
        shortcuts: GlassSelectTabIntent.numberShortcutsFor(platform),
      );
      await _chord(
        tester,
        LogicalKeyboardKey.digit2,
        meta: !command,
        control: command,
      );
      expect(controller.selectedTab, isNot('two'), reason: '$platform');
      await _chord(
        tester,
        LogicalKeyboardKey.digit2,
        meta: command,
        control: !command,
      );
      expect(controller.selectedTab, 'two', reason: '$platform');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a shortcut selects a tab by its id wherever the tab stands, '
      'and a tab the scaffold lacks selects nothing', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(
      tester,
      controller,
      _iPadPro11Landscape,
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.keyT, meta: true):
            GlassSelectTabIntent('three'),
        SingleActivator(LogicalKeyboardKey.keyX, meta: true):
            GlassSelectTabIntent('x'),
        SingleActivator(LogicalKeyboardKey.keyS, meta: true):
            GlassSelectTabIntent.at(1),
      },
    );
    await _press(tester, LogicalKeyboardKey.keyT);
    expect(controller.selectedTab, 'three');
    await _press(tester, LogicalKeyboardKey.keyX);
    expect(controller.selectedTab, 'three');
    await _press(tester, LogicalKeyboardKey.keyS);
    expect(controller.selectedTab, 'two');
  });

  testWidgets('the focus left in a tab goes to the tab shown', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    controller.selectedTab = 'two';
    await tester.settleMotion();
    await tester.tap(find.text('Two page'));
    await tester.settleMotion();
    expect(_focusEncloses(find.text('Two.next page')), isTrue);
    controller.selectedTab = 'one';
    await tester.settleMotion();
    expect(_focusEncloses(find.text('One page')), isTrue);
    controller.selectedTab = 'two';
    await tester.settleMotion();
    expect(
      _focusEncloses(find.text('Two.next page')),
      isTrue,
      reason: 'a tab shown again gets back the focus it had',
    );
  });

  testWidgets('a hidden tab whose pages move beside their list as the window '
      'grows leaves the focus to the tab shown', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone, list: true);
    await tester.tap(find.text('One page'));
    await tester.settleMotion();
    controller.selectedTab = 'two';
    await tester.settleMotion();
    expect(_focusEncloses(find.text('Two page')), isTrue);
    tester.view.physicalSize = _iPadPro13Portrait * 2;
    await tester.settleMotion();
    expect(_focusEncloses(find.text('Two page')), isTrue);
    controller.selectedTab = 'one';
    await tester.settleMotion();
    expect(
      _focusEncloses(find.text('One page')) ||
          _focusEncloses(find.text('One.next page')),
      isTrue,
      reason: 'the tab shown again takes it, its list or its page',
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Hide Sidebar').last),
      isSemantics(label: 'Hide Sidebar', isFocusable: true),
      reason: 'a control built while its tab was hidden takes the focus',
    );
  });

  testWidgets('what asks for the focus in a hidden tab does not get it', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    final hidden = Focus.of(tester.element(find.text('One page')));
    controller.selectedTab = 'two';
    await tester.settleMotion();
    // As a menu that closes gives the focus back to where it opened from.
    hidden.requestFocus();
    await tester.settleMotion();
    expect(_focusEncloses(find.text('Two page')), isTrue);
    // A route's scope hands the focus on to the route's own node.
    hidden.enclosingScope!.requestScopeFocus();
    await tester.settleMotion();
    expect(_focusEncloses(find.text('Two page')), isTrue);
  });

  for (final (what, pops, letsGo) in const [
    ('as the search closes', false, false),
    ('as a search closes over a page that went meanwhile', true, false),
    ('also where the field let go of it before', true, true),
  ]) {
    testWidgets('the focus is back on the page of the tab $what', (
      tester,
    ) async {
      final controller = GlassTabController();
      final search = GlassSearchController();
      addTearDown(controller.dispose);
      addTearDown(search.dispose);
      await _pump(tester, controller, _phone, search: search);
      if (pops) await tester.tap(find.text('One page'));
      await tester.settleMotion();
      search.openView();
      await tester.settleMotion();
      if (pops) controller.pop('one');
      if (letsGo) FocusManager.instance.primaryFocus!.unfocus();
      await tester.settleMotion();
      search.closeView();
      await tester.settleMotion();

      final page = FocusScope.of(tester.element(find.text('One page')));
      expect(page.hasFocus, isTrue);
    });
  }

  for (final opens in const [false, true]) {
    for (final pops in const [false, true]) {
      testWidgets('the focus is back on the page of the tab as the app takes '
          'away a search that ${opens ? 'opens' : 'is open'}'
          '${pops ? ', and then the page over it' : ''}', (tester) async {
        final controller = GlassTabController();
        final search = GlassSearchController();
        addTearDown(controller.dispose);
        addTearDown(search.dispose);
        await _pump(tester, controller, _phone, search: search);
        if (pops) await tester.tap(find.text('One page'));
        await tester.settleMotion();
        search.openView();
        await tester.pump(glassPumpStep);
        if (!opens) await tester.settleMotion();
        await _pump(tester, controller, _phone);
        if (pops) controller.pop('one');
        await tester.settleMotion();

        final page = FocusScope.of(tester.element(find.text('One page')));
        expect(page.hasFocus, isTrue);
      });
    }
  }

  testWidgets('the focus goes to the tab shown as the app takes the selected '
      'one away', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    controller.selectedTab = 'three';
    await tester.settleMotion();
    final gone = FocusScope.of(tester.element(find.text('Three page')));
    expect(gone.hasFocus, isTrue);
    await _pump(tester, controller, _phone, withThird: false);

    final page = FocusScope.of(tester.element(find.text('One page')));
    expect(page.hasFocus, isTrue);
  });

  testWidgets('the focus stays in a tab whose list hides with it, however '
      'often it is let go of', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro13Portrait, list: true);
    final split = controller.splitOf('one')..show(GlassSplitViewColumn.primary);
    await tester.settleMotion();
    final list = FocusScope.of(tester.element(find.text('One page')));
    expect(list.hasFocus, isTrue);
    split.hide(GlassSplitViewColumn.primary);
    await tester.settleMotion();
    expect(list.hasFocus, isFalse);

    final beside = FocusScope.of(tester.element(find.text('Nothing open')));
    for (var i = 0; i < 3; i++) {
      expect(beside.hasFocus, isTrue, reason: '$i');
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.settleMotion();
    }
  });

  testWidgets('Tab from the search field goes to the search page, not to the '
      'tab hidden under it', (tester) async {
    final controller = GlassTabController();
    final search = GlassSearchController();
    addTearDown(controller.dispose);
    addTearDown(search.dispose);
    await _pump(tester, controller, _phone, search: search);
    await tester.openGlassSearch();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.settleMotion();
    expect(_focusEncloses(find.text('Search page')), isTrue);
  });

  testWidgets('Tab enters the sidebar at the selected row, and an arrow '
      'selects the next tab and keeps the focus in the sidebar', (
    tester,
  ) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _iPadPro11Landscape, disabledThird: true);
    bool inSidebar() {
      final focused = FocusManager.instance.primaryFocus?.context;
      return focused != null &&
          focused.findAncestorWidgetOfExactType<GlassTabSidebar>() != null;
    }

    bool onButton() =>
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<GlassButton>() ==
        tester.widget(scaffoldSidebarButton);

    for (var i = 0; i < 10 && !onButton(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.settleMotion();
    }
    expect(onButton(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.settleMotion();
    expect(inSidebar(), isTrue);
    expect(
      tester
          .getRect(find.byType(GlassTabSidebarRow).first)
          .contains(FocusManager.instance.primaryFocus!.rect.center),
      isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.settleMotion();
    expect(controller.selectedTab, 'two');
    expect(inSidebar(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.settleMotion();
    expect(
      controller.selectedTab,
      'two',
      reason: 'the disabled tab is skipped',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.settleMotion();
    expect(controller.selectedTab, 'one');
    expect(inSidebar(), isTrue);
  });

  for (final (name, atStart, order) in [
    ('after the tabs', false, ['Header', 'one', 'New', 'last', 'Footer']),
    ('at their start', true, ['Header', 'New', 'one', 'last', 'Footer']),
  ]) {
    testWidgets('Tab goes through the sidebar as a screen reader does, its '
        'toggle first and its action $name', (tester) async {
      const GlassTestWindow(
        'an iPad in landscape',
        size: Size(1210, 834),
        devicePixelRatio: 2,
      ).apply(tester);
      final semantics = tester.ensureSemantics();
      final controller = GlassTabController(initialTab: 'one');
      addTearDown(controller.dispose);
      Widget button(String name) =>
          GlassButton(onPressed: () {}, child: Text(name));
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassTabScaffold(
            controller: controller,
            sidebarHeader: button('Header'),
            sidebarFooter: button('Footer'),
            action: GlassTabBarAction(
              icon: const SizedBox.square(dimension: 24),
              semanticLabel: 'New',
              onPressed: () {},
              atSidebarStart: atStart,
            ),
            tabs: [
              for (final id in ['one', 'last'])
                GlassTab(
                  id: id,
                  icon: const SizedBox.square(dimension: 24),
                  label: Text(id),
                  atSidebarEnd: id == 'last',
                  builder: (context) => const SizedBox.expand(),
                ),
            ],
          ),
        ),
      );
      await tester.settleMotion();
      final read = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.getSemanticsData().label,
      ];
      expect(read.take(6), ['Hide Sidebar', ...order]);

      String focused() {
        final at = FocusManager.instance.primaryFocus!.rect.center;
        return read.firstWhere(
          (label) => tester.getRect(find.bySemanticsLabel(label)).contains(at),
          orElse: () => '?',
        );
      }

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      for (var i = 0; focused() != 'Hide Sidebar' && i < 9; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      }
      // The tabs are one stop, at the one selected.
      final stops = ['Hide Sidebar', ...order.where((name) => name != 'last')];
      for (final stop in stops) {
        expect(focused(), stop);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      }
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      for (final stop in stops.reversed) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        expect(focused(), stop);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

      // With the tab at the bottom selected the action still comes before. A
      // tab built for the first time takes the focus' place in the scope, so
      // the walk starts once Tab is back at the toggle.
      controller.selectedTab = 'last';
      await tester.settleMotion();
      do {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      } while (focused() != 'Hide Sidebar');
      final walked = <String>[];
      while (walked.isEmpty || walked.last != 'Footer') {
        walked.add(focused());
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      }
      expect(walked, [
        'Hide Sidebar',
        ...order.where((name) => name != 'one'),
      ]);
      semantics.dispose();
    });
  }

  testWidgets('an arrow on the tab bar selects a tab not built yet and keeps '
      'the focus on the bar', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller, _phone);
    bool onBar() {
      final focused = FocusManager.instance.primaryFocus?.context;
      return focused != null &&
          focused.findAncestorWidgetOfExactType<GlassTabBar>() != null;
    }

    for (var i = 0; i < 10 && !onBar(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.settleMotion();
    }
    expect(onBar(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.settleMotion();
    expect(controller.selectedTab, 'two');
    expect(onBar(), isTrue);
  });

  for (final direction in TextDirection.values) {
    testWidgets('Tab goes from the sidebar to its edge and to the content as a '
        'screen reader does, whichever of them came last, ${direction.name}', (
      tester,
    ) async {
      GlassTestWindows.iPadFull.apply(tester);
      final semantics = tester.ensureSemantics();
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          textDirection: direction,
          home: GlassTabScaffold(
            controller: controller,
            tabs: [
              for (final id in ['one', 'two'])
                GlassTab(
                  id: id,
                  icon: const SizedBox.square(dimension: 24),
                  label: Text(id),
                  builder: (context) => Center(
                    child: GlassButton(
                      onPressed: () {},
                      child: Text('button of $id'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
      await tester.settleMotion();

      String focused() {
        final focused = FocusManager.instance.primaryFocus!.context!;
        bool within<T extends Widget>() =>
            focused.findAncestorWidgetOfExactType<T>() != null;
        return within<GlassColumnDivider>()
            ? 'edge'
            : within<GlassTabSidebar>()
            ? 'tabs'
            : focused.findAncestorWidgetOfExactType<GlassButton>() ==
                  tester.widget(scaffoldSidebarButton)
            ? 'toggle'
            : 'content';
      }

      Future<void> walks(String when) async {
        for (var i = 0; i < 9; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          if (focused() == 'toggle') break;
        }
        final order = ['toggle', 'tabs', 'edge', 'content'];
        for (final part in [...order, ...order]) {
          expect(focused(), part, reason: when);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        }
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        for (final part in order.reversed) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          expect(focused(), part, reason: '$when, backward');
        }
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      }

      await walks('as built');
      controller.selectedTab = 'two';
      await tester.settleMotion();
      await walks('in a tab built after the sidebar');
      controller.showsSidebar = false;
      await tester.settleMotion();
      controller.showsSidebar = true;
      await tester.settleMotion();
      await walks('with the sidebar built after the tab');
      expect(
        [
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            node.getSemanticsData().label,
        ],
        ['Hide Sidebar', 'one', 'two', 'Column divider', 'button of two'],
      );
      semantics.dispose();
    });
  }

  testWidgets("Tab goes through a tab's page by the policy around the "
      'scaffold', (tester) async {
    GlassTestWindows.iPadFull.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: GlassTabScaffold(
            tabs: [
              for (final id in ['one', 'two'])
                GlassTab(
                  id: id,
                  icon: const SizedBox.square(dimension: 24),
                  label: Text(id),
                  builder: (context) => Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      GlassButton(
                        onPressed: () {},
                        child: const Text('button without a place'),
                      ),
                      for (final order in [2, 1, 5])
                        FocusTraversalOrder(
                          order: NumericFocusOrder(order.toDouble()),
                          child: GlassButton(
                            onPressed: () {},
                            child: Text('button $order'),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final walked = <String>[];
    for (var i = 0; i < 7; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      walked.addAll([
        for (final place in ['1', '2', '5', 'without a place'])
          if (_focusEncloses(find.text('button $place'))) place,
      ]);
    }
    expect(walked, ['1', '2', '5', 'without a place']);
  });

  for (final (where, window) in [
    ('bar', _phone),
    ('sidebar', _iPadPro11Landscape),
  ]) {
    testWidgets('Tab goes on from the $where to the same control whether the '
        'tab an arrow selected was built or not', (tester) async {
      Future<Rect> next({required bool built}) async {
        final controller = GlassTabController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(const SizedBox());
        await _pump(tester, controller, window);
        if (built) {
          controller.selectedTab = 'two';
          await tester.settleMotion();
          controller.selectedTab = 'one';
          await tester.settleMotion();
        }
        final page = find.byType(_Page, skipOffstage: false);
        Future<void> press(LogicalKeyboardKey key) async {
          await tester.sendKeyEvent(key);
          await tester.settleMotion();
        }

        final arrow = window == _phone
            ? LogicalKeyboardKey.arrowRight
            : LogicalKeyboardKey.arrowDown;
        // The bar, or the row of the first tab.
        bool onTabs() {
          final focused = FocusManager.instance.primaryFocus!.rect;
          return focused.height < 100 &&
              focused.overlaps(tester.getRect(find.glassTab('one')));
        }

        for (var i = 0; i < 10 && !onTabs(); i++) {
          await press(LogicalKeyboardKey.tab);
        }
        await press(arrow);
        expect(controller.selectedTab, 'two');
        expect(page, findsNWidgets(2));
        await press(LogicalKeyboardKey.tab);
        return FocusManager.instance.primaryFocus!.rect;
      }

      final after = await next(built: true);
      expect(await next(built: false), after);
    });
  }

  testWidgets('a tap on the selected tab calls its onReselected instead of '
      'popping its pages', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    var reselected = 0;
    await _pump(tester, controller, _phone, onReselected: () => reselected++);
    await tester.tap(find.text('One page'));
    await tester.settleMotion();
    expect(controller.pagesOf('one'), hasLength(1));
    await tester.tap(find.text('One').last);
    await tester.settleMotion();
    expect(reselected, 1);
    expect(controller.pagesOf('one'), hasLength(1));
  });

  testWidgets('a row of the sidebar calls onReselected too, but a row that '
      'closes the search over its tab does not', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    final search = GlassSearchController();
    addTearDown(search.dispose);
    var reselected = 0;
    await _pump(
      tester,
      controller,
      _iPadPro11Landscape,
      search: search,
      onReselected: () => reselected++,
    );
    Finder row(String title) => find.descendant(
      of: find.byType(GlassTabSidebar),
      matching: find.text(title),
    );
    await tester.tap(row('One'));
    await tester.settleMotion();
    expect(reselected, 1);
    search.openView();
    await tester.settleMotion();
    await tester.tap(row('One'));
    await tester.settleMotion();
    expect(search.isOpen, isFalse);
    expect(controller.selectedTab, 'one');
    expect(reselected, 1);
  });

  testWidgets('a split view toggles its primary column with the key, and '
      'collapsed leaves the key to the commands above', (tester) async {
    final controller = GlassSplitViewController();
    addTearDown(controller.dispose);
    var heard = 0;
    Future<void> pump(Size size) async {
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFFFFFFFF),
          builder: (context, _) => GlassTestScope(
            child: InputCommands(
              actions: {
                GlassToggleSidebarIntent:
                    CallbackAction<GlassToggleSidebarIntent>(
                      onInvoke: (_) => heard++,
                    ),
              },
              child: GlassSplitView(
                controller: controller,
                primary: const Focus(autofocus: true, child: Text('primary')),
                secondary: const Text('secondary'),
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
    }

    await pump(_iPadPro11Landscape);
    await _toggle(tester);
    expect(controller.isShowing(GlassSplitViewColumn.primary), isFalse);
    expect(heard, 0);
    await _toggle(tester);
    expect(controller.isShowing(GlassSplitViewColumn.primary), isTrue);
    await pump(_phone);
    expect(controller.mode, GlassSplitViewMode.stacked);
    await _toggle(tester);
    expect(heard, 1);
  }, variant: _macOS);
}
