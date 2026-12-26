// A search that the app closes while a page covers it stays closed as the page
// goes, whichever bar holds it, and takes the focus again when it is touched.

import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/surfaces/island.dart'
    show debugCheckIslandRecords;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

enum _Closed() {
  underThePage,
  beforeThePop,
  afterThePop,
}

void main() {
  for (final (name, screen)
      in <(String, Widget Function(GlassSearchController))>[
        (
          'a navigation bar',
          (search) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Mail'),
              searchField: GlassSearchField(controller: search),
            ),
            child: const SizedBox(),
          ),
        ),
        (
          'a toolbar',
          (search) => GlassPageScaffold(
            toolbar: GlassToolbar(
              items: [
                GlassBarItem.search(
                  controller: search,
                  field: GlassSearchField(controller: search),
                ),
              ],
            ),
            child: const SizedBox(),
          ),
        ),
        (
          'a tab bar',
          (search) => GlassTabScaffold(
            search: GlassTabBarSearch(controller: search),
            searchBuilder: (_) => const SizedBox(),
            tabs: [
              for (final name in ['One', 'Two'])
                GlassTab(
                  id: name,
                  icon: const SizedBox.square(dimension: 24),
                  label: Text(name),
                  builder: (_) => const SizedBox(),
                ),
            ],
          ),
        ),
      ]) {
    for (final closed in _Closed.values) {
      testWidgets('the search of $name closed ${closed.name} stays closed', (
        tester,
      ) async {
        GlassTestWindows.iPhone.apply(tester);
        final navigator = GlobalKey<NavigatorState>();
        final search = GlassSearchController();
        addTearDown(search.dispose);
        await tester.pumpWidget(
          GlassTestApp(navigatorKey: navigator, home: screen(search)),
        );
        await tester.settleMotion();
        final inTabBar = name == 'a tab bar';
        Future<void> open() async {
          if (inTabBar) {
            await tester.openGlassSearch();
          } else {
            await tester.tap(find.byType(EditableText));
          }
          await tester.settleMotion();
          expect(search.isOpen, isTrue);
          expect(tester.testTextInput.isVisible, isTrue);
        }

        await open();
        unawaited(
          navigator.currentState!.push(
            GlassPageRoute<void>(builder: (_) => const SizedBox()),
          ),
        );
        await tester.settleMotion();
        switch (closed) {
          case _Closed.underThePage:
            search.closeView();
            await tester.settleMotion();
            navigator.currentState!.pop();
          case _Closed.beforeThePop:
            search.closeView();
            navigator.currentState!.pop();
          case _Closed.afterThePop:
            navigator.currentState!.pop();
            search.closeView();
        }
        await tester.settleMotion();
        expect(search.isOpen, isFalse);
        expect(tester.testTextInput.isVisible, isFalse);
        if (inTabBar) {
          expect(find.text('One').hitTestable(), findsOneWidget);
        }

        await open();
      });
    }
  }

  testWidgets("a tab bar's search that opens and closes under a page clears "
      'its text there, and keeps that of a search opened again', (
    tester,
  ) async {
    // A container out of sight resolves nothing: a search that opens there lays
    // its islands out in a frame that marks no change.
    debugCheckIslandRecords = false;
    addTearDown(() => debugCheckIslandRecords = true);
    GlassTestWindows.iPhone.apply(tester);
    for (final keyboardGoes in [false, true]) {
      final navigator = GlobalKey<NavigatorState>();
      final search = GlassSearchController();
      addTearDown(search.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          home: GlassTabScaffold(
            search: GlassTabBarSearch(controller: search),
            searchBuilder: (_) => const SizedBox(),
            tabs: [
              GlassTab(
                id: 'One',
                icon: const SizedBox.square(dimension: 24),
                label: const Text('One'),
                builder: (_) => const SizedBox(),
              ),
            ],
          ),
        ),
      );
      await tester.settleMotion();
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(builder: (_) => const SizedBox()),
        ),
      );
      tester.setGlassKeyboardInset(336);
      await tester.settleMotion();
      search
        ..openView()
        ..text = 'glass';
      await tester.pumpMotionFrames(9);
      search.closeView();
      await tester.pumpMotionFrames(9);
      expect(tester.takeException(), isNull);
      expect(search.text, isEmpty);
      search
        ..openView()
        ..text = 'again';
      await tester.pumpMotionFrames(9);
      expect(tester.takeException(), isNull);
      expect(search.text, 'again');
      search.closeView();
      await tester.pumpMotionFrames(9);
      if (keyboardGoes) {
        tester.setGlassKeyboardInset(0);
        await tester.pumpMotionFrames(2);
        expect(tester.takeException(), isNull);
      }
      navigator.currentState!.pop();
      await tester.pumpMotionFrames(2);
      expect(tester.takeException(), isNull);
      tester.setGlassKeyboardInset(0);
      await tester.settleMotion();
      expect(search.text, isEmpty);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a page that Escape goes back to opens no search of its own', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    final search = GlassSearchController();
    addTearDown(search.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Mail'),
            searchField: GlassSearchField(controller: search),
          ),
          child: const SizedBox(),
        ),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => const GlassPageScaffold(child: Text('Letter')),
        ),
      ),
    );
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(find.text('Letter'), findsNothing);
    expect(search.isOpen, isFalse);
    // Tab still goes to it.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.settleMotion();
    expect(search.isOpen, isTrue);
  });
}
