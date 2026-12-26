// Random pushes, pops, the system's back, back swipes and bar edits, each
// cutting into the one before it, and random lists of pages an app gives: at
// rest the navigator then stands as one that is built with the pages it ended
// with, its glass and what a screen reader finds alike.
import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conformance/harness.dart' show globalRect, semanticsNodes;
import 'support/bar_items.dart';

// To run more of them: --dart-define=WALKS=200, from another one with
// WALKS_FROM.
const _runs = int.fromEnvironment('WALKS', defaultValue: 14);
const _from = int.fromEnvironment('WALKS_FROM');
const _steps = 24;

// The lists that found something since fixed, past the first [_runs].
const _found = [15, 55];

// A route of the walk; a glass page's bars change under it.
final class _Page(final String name, final _Kind kind) {
  final change = ValueNotifier<int>(0);
  bool bar = true;
  bool large = false;
  List<GlassBarEntry> trailing = const [];
  List<GlassBarEntry>? toolbar;
  late Route<void> route = _make();
  late Page<void> page = _listed();

  Route<void> _make([Page<void>? page]) => switch (kind) {
    _Kind.glass => GlassPageRoute<void>(settings: page, builder: _build),
    _Kind.plain => PageRouteBuilder<void>(
      settings: page,
      pageBuilder: (_, _, _) => ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: Center(child: Text(name)),
      ),
    ),
    _Kind.dialog => RawDialogRoute<void>(
      settings: page,
      pageBuilder: (_, _, _) => Center(child: Text(name)),
    ),
  };

  // A route of the same page for the navigator the walk's is held against.
  Route<void> again() => route = _make();

  Page<void> _listed() => _ListedPage(this, key: ValueKey(name));

  void dress(math.Random random) {
    bar = random.nextInt(5) != 0;
    large = random.nextInt(3) == 0;
    trailing = _items(random, '$name t', 3);
    toolbar = random.nextBool() ? _items(random, '$name b', 6) : null;
    change.value++;
  }

  Widget _build(BuildContext context) => ListenableBuilder(
    listenable: change,
    builder: (context, _) => GlassPageScaffold(
      navigationBar: bar
          ? GlassNavigationBar(
              title: Text('Title $name'),
              largeTitle: large ? Text('Large $name') : null,
              trailing: trailing,
            )
          : null,
      toolbar: switch (toolbar) {
        final items? => GlassToolbar(items: items),
        null => null,
      },
      child: Center(child: Text('Body $name')),
    ),
  );
}

class const _ListedPage(final _Page page, {super.key}) extends Page<void> {
  @override
  Route<void> createRoute(BuildContext context) => page._make(this);
}

enum _Kind() {
  glass,
  plain,
  dialog,
}

// Items some of which other pages have too, so the bars match some by their
// keys, move them and bring the others in and out.
List<GlassBarEntry> _items(math.Random random, String name, int most) => [
  for (final (i, icon) in ([
    'share',
    'edit',
    'more',
    'add',
    'trash',
    'flag',
  ]..shuffle(random)).take(random.nextInt(most + 1)).indexed)
    switch (random.nextInt(5)) {
      0 => const GlassBarSpacer(),
      1 => GlassBarItem(label: Text('$name $i'), onPressed: () {}),
      2 => GlassBarItem.prominent(label: Text('Done $i'), onPressed: () {}),
      _ => barIcon(icon, key: ValueKey(icon), keyGlyph: false),
    },
];

Widget _app(GlobalKey<NavigatorState> navigator, List<Route<void>> routes) =>
    GlassTestApp(
      home: Navigator(
        key: navigator,
        onGenerateInitialRoutes: (_, _) => routes,
      ),
    );

Widget _listed(GlobalKey<NavigatorState> navigator, List<_Page> pages) =>
    GlassTestApp(
      home: Navigator(
        key: navigator,
        pages: [for (final page in pages) page.page],
        onDidRemovePage: (_) {},
      ),
    );

// What stands on the screen: the shown glass, and each labelled semantics
// node, at their places.
List<String> _screen(WidgetTester tester) {
  String at(Rect rect) => [
    rect.left,
    rect.top,
    rect.right,
    rect.bottom,
  ].map((side) => (side + 0.0).toStringAsFixed(1)).join(' ');
  return [
    for (final node in semanticsNodes(tester))
      if (node.getSemanticsData() case final data
          when data.label.isNotEmpty && !node.isInvisible)
        [
          data.label,
          if (data.hasAction(SemanticsAction.tap)) 'button',
          at(globalRect(tester, node)),
        ].join(', '),
    for (final container in tester.probeGlassContainers(
      find.byType(GlassContainer),
    ))
      for (final body in container.bodies)
        if (body.isShown && !body.rect.isEmpty)
          'glass ${body.opacity.toStringAsFixed(2)}, ${at(body.scaledRect)}',
  ]..sort();
}

void main() {
  for (var run = _from; run < _from + _runs; run++) {
    testWidgets('random walk $run of a navigator ends as one built where it '
        'ended', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final random = math.Random(run);
      final key = GlobalKey<NavigatorState>();
      var made = 0;
      final log = <String>[];
      _Page page(_Kind kind) => _Page('${made++}', kind)..dress(random);
      final pages = [page(_Kind.glass)];
      await tester.pumpWidget(_app(key, [pages.single.route]));

      TestGesture? finger;
      var x = 0.0;
      for (var step = 0; step < _steps; step++) {
        pages.removeWhere((page) => !page.route.isActive);
        final navigator = key.currentState!;
        final at = pages[random.nextInt(pages.length)];
        final only = pages.length == 1;
        switch (random.nextInt(20)) {
          case 18:
            final next = page(_Kind.glass);
            log.add('push ${next.name}, then the system goes back');
            pages.add(next);
            unawaited(navigator.push(next.route));
            await tester.binding.handlePopRoute();
          case 19 when !only:
            log.add('the system goes back');
            await tester.binding.handlePopRoute();
          case < 4:
            final next = page(
              random.nextInt(4) == 0
                  ? _Kind.values[random.nextInt(3)]
                  : _Kind.glass,
            );
            log.add('push ${next.name}, ${next.kind.name}');
            pages.add(next);
            unawaited(navigator.push(next.route));
          case < 7 when !only:
            log.add('pop');
            navigator.pop();
          case 7 when !only:
            log.add('pop to the first');
            navigator.popUntil((route) => route.isFirst);
          case 8:
            final next = page(_Kind.glass);
            log.add('put ${next.name} in place of the top');
            pages.add(next);
            unawaited(navigator.pushReplacement(next.route));
          case 9 when !only:
            log.add('remove ${at.name}');
            navigator.removeRoute(at.route);
          case 10:
            final next = page(_Kind.glass);
            log.add('put ${next.name} in place of ${at.name}');
            pages[pages.indexOf(at)] = next;
            navigator.replace(oldRoute: at.route, newRoute: next.route);
          case < 15:
            if (finger == null) {
              log.add('a finger at the edge');
              finger = await tester.startGesture(Offset(x = 1, 400));
            } else if (random.nextInt(4) != 0) {
              x += random.nextInt(140) - 30;
              log.add('the finger to $x');
              await finger.moveTo(Offset(x, 400));
            } else {
              log.add('the finger up');
              await finger.up();
              finger = null;
            }
          case _ when at.kind == _Kind.glass:
            log.add('other bars on ${at.name}');
            at.dress(random);
        }
        final frames = const [0, 1, 2, 5, 14, 40][random.nextInt(6)];
        for (var i = 0; i < frames; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        log.add('  $frames frames');
      }
      await finger?.up();
      await tester.settleMotion();
      pages.removeWhere((page) => !page.route.isActive);
      expect(tester.takeException(), isNull, reason: log.join('\n'));
      final walked = _screen(tester);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(GlobalKey(), [for (final page in pages) page.again()]),
      );
      await tester.settleMotion();
      expect(
        walked,
        _screen(tester),
        reason: '${log.join('\n')}\nleft ${[for (final p in pages) p.name]}',
      );
    });
  }

  for (final run in {for (var i = 0; i < _runs; i++) _from + i, ..._found}) {
    testWidgets('random lists of pages $run leave a navigator as one built '
        'with the last', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final random = math.Random(run);
      final key = GlobalKey<NavigatorState>();
      var made = 0;
      final log = <String>[];
      _Page page([_Kind? kind]) => _Page(
        '${made++}',
        kind ?? _Kind.values[math.max(0, random.nextInt(6) - 3)],
      )..dress(random);
      var pages = [page(_Kind.glass)];
      await tester.pumpWidget(_listed(key, pages));

      for (var step = 0; step < _steps; step++) {
        final next = List.of(pages);
        final at = random.nextInt(next.length);
        switch (random.nextInt(12)) {
          case < 2:
            next.add(page());
          case < 5:
            next.insertAll(at, [
              for (var i = random.nextInt(2); i >= 0; i--) page(),
            ]);
          case < 8 when next.length > 1:
            next.removeAt(at);
          case 8:
            next[at] = page();
          case 9 || 10:
            next.shuffle(random);
          default:
            next[at].dress(random);
        }
        // A dialog stands over a page.
        if (next.first.kind == _Kind.dialog) next.insert(0, page(_Kind.glass));
        pages = next;
        final frames = const [0, 1, 2, 5, 14, 40][random.nextInt(6)];
        log.add(
          '${[for (final p in pages) '${p.name} ${p.kind.name}']}, '
          '$frames frames',
        );
        await tester.pumpWidget(_listed(key, pages));
        for (var i = 0; i < frames; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      }
      await tester.settleMotion();
      expect(tester.takeException(), isNull, reason: log.join('\n'));
      final walked = _screen(tester);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _listed(GlobalKey(), [
          for (final p in pages) p..page = p._listed(),
        ]),
      );
      await tester.settleMotion();
      expect(walked, _screen(tester), reason: log.join('\n'));
    });
  }
}
