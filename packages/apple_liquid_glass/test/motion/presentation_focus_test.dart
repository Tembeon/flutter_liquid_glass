import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Hint({super.clock}) extends PresentedProgress {
  this : super(openAnimation: Spring.smooth);
}

/// What a presentation shows whose source goes.
enum _Shown(final String name) {
  /// Holds the focus on a node of the source, as a menu does of its button:
  /// the node goes with the source while the content stays to fade out.
  sourceNode("what holds the focus on the source's node"),

  /// Holds the focus on a node of its own.
  ownNode('what holds the focus itself'),

  /// Goes at once, as what builds in its layout does.
  goesAtOnce('what goes at once'),
}

/// When a field asks for the focus of what goes with its source.
enum _Asks(final String name) {
  inBuild('as the page builds without the source'),
  inPlace('as it comes in the place of the source'),
  afterFrame('after that frame'),
}

class const _Source({
  required final PresentationPortalController controller,
  required final _Shown shown,
}) extends StatefulWidget {
  @override
  State<_Source> createState() => _SourceState();
}

class _SourceState() extends State<_Source> {
  final _own = FocusNode(debugLabel: 'of the source');

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PresentationPortal(
    controller: widget.controller,
    presentation: Presentation<void, _Hint>(
      motion: (environment) => _Hint(clock: environment.clock),
      focusNode: widget.shown == _Shown.sourceNode ? _own : null,
      builder: (context, motion) => switch (widget.shown) {
        _Shown.sourceNode => Focus(focusNode: _own, child: const Text('Hint')),
        _Shown.ownNode => const Text('Hint'),
        _Shown.goesAtOnce => LayoutBuilder(
          builder: (_, _) => const Text('Hint'),
        ),
      },
    ),
    child: const SizedBox(width: 50, height: 50),
  );
}

/// A field in a focus scope of its own.
Widget _field(FocusNode node) => FocusScope(
  child: Focus(
    focusNode: node,
    child: const SizedBox(width: 50, height: 50),
  ),
);

class const _Page({required final Widget child, super.key}) extends Page<void> {
  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
    settings: this,
    pageBuilder: (_, _, _) => child,
  );
}

/// An app with pages, or one with no [Navigator], which shows its page itself.
Widget _app({required bool pages, required Widget home}) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
    settings: settings,
    pageBuilder: (context, _, _) => builder(context),
  ),
  home: pages ? home : null,
  builder: pages ? null : (context, _) => Overlay.wrap(child: home),
);

void main() {
  for (final pages in [true, false]) {
    for (final shown in _Shown.values) {
      final name =
          'in an app ${pages ? 'with' : 'without'} pages, ${shown.name}, '
          'whose source goes,';

      testWidgets('$name gives the focus back', (tester) async {
        final portal = PresentationPortalController();
        final typing = FocusNode(debugLabel: 'typing');
        final goes = ValueNotifier(false);
        addTearDown(typing.dispose);
        addTearDown(goes.dispose);
        await tester.pumpWidget(
          _app(
            pages: pages,
            home: Column(
              children: [
                _field(typing),
                FocusScope(
                  child: ValueListenableBuilder(
                    valueListenable: goes,
                    builder: (context, isGone, _) => isGone
                        ? const SizedBox()
                        : _Source(controller: portal, shown: shown),
                  ),
                ),
              ],
            ),
          ),
        );
        typing.requestFocus();
        await tester.pump();
        portal.present();
        await tester.pumpAndSettle();
        expect(find.text('Hint'), findsOneWidget);
        expect(typing.hasFocus, isFalse);

        goes.value = true;
        await tester.pump();
        await tester.pump();
        expect(typing.hasPrimaryFocus, isTrue);
        expect(
          find.text('Hint'),
          shown == _Shown.goesAtOnce ? findsNothing : findsOneWidget,
        );
        await tester.pumpAndSettle();
        expect(find.text('Hint'), findsNothing);
        expect(typing.hasPrimaryFocus, isTrue);
      });

      for (final appGoes in [false, true]) {
        testWidgets('$name leaves the ${appGoes ? 'next app' : 'page'} to what '
            'asks for the focus next', (tester) async {
          final portal = PresentationPortalController();
          final step = ValueNotifier(0);
          addTearDown(step.dispose);
          final keys = <LogicalKeyboardKey>[];
          final app = _app(
            pages: pages,
            home: ValueListenableBuilder(
              valueListenable: step,
              builder: (context, step, _) => switch (step) {
                0 => _Source(controller: portal, shown: shown),
                1 => const SizedBox(),
                _ => Focus(
                  autofocus: true,
                  onKeyEvent: (_, event) {
                    if (event is KeyDownEvent) keys.add(event.logicalKey);
                    return KeyEventResult.handled;
                  },
                  child: const SizedBox(width: 50, height: 50),
                ),
              },
            ),
          );
          await tester.pumpWidget(app);
          portal.present();
          await tester.pumpAndSettle();
          expect(find.text('Hint'), findsOneWidget);

          if (appGoes) {
            await tester.pumpWidget(const SizedBox());
            step.value = 2;
            await tester.pumpWidget(app);
          } else {
            step.value = 1;
            await tester.pumpAndSettle();
            step.value = 2;
            await tester.pump();
          }
          expect(find.text('Hint'), findsNothing);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
          expect(keys, [LogicalKeyboardKey.keyA]);
        });
      }

      for (final asks in _Asks.values) {
        testWidgets('$name leaves the focus to a field that asks for it '
            '${asks.name}', (tester) async {
          final portal = PresentationPortalController();
          final typing = FocusNode(debugLabel: 'typing');
          final asking = FocusNode(debugLabel: 'asking');
          final goes = ValueNotifier(false);
          addTearDown(typing.dispose);
          addTearDown(asking.dispose);
          addTearDown(goes.dispose);
          await tester.pumpWidget(
            _app(
              pages: pages,
              home: ValueListenableBuilder(
                valueListenable: goes,
                builder: (context, isGone, _) {
                  if (isGone && asks == _Asks.afterFrame) {
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => asking.requestFocus(),
                    );
                  } else if (isGone) {
                    asking.requestFocus();
                  }
                  final isInPlace = asks == _Asks.inPlace;
                  return Column(
                    children: [
                      _field(typing),
                      FocusScope(
                        child: !isGone
                            ? _Source(controller: portal, shown: shown)
                            : isInPlace
                            ? _field(asking)
                            : const SizedBox(),
                      ),
                      if (!isInPlace) _field(asking),
                    ],
                  );
                },
              ),
            ),
          );
          typing.requestFocus();
          await tester.pump();
          portal.present();
          await tester.pumpAndSettle();
          expect(typing.hasFocus, isFalse);

          goes.value = true;
          await tester.pumpAndSettle();
          expect(asking.hasPrimaryFocus, isTrue);
        });
      }
    }
  }

  for (final sourceGoes in [true, false]) {
    for (final shown in _Shown.values) {
      testWidgets('${shown.name}, as another page comes over its page '
          '${sourceGoes ? 'and its source goes' : 'and its source stays'}, '
          'leaves the focus to that page', (tester) async {
        final portal = PresentationPortalController();
        final below = FocusNode(debugLabel: 'below');
        final above = FocusNode(debugLabel: 'above');
        final covered = ValueNotifier(false);
        addTearDown(below.dispose);
        addTearDown(above.dispose);
        addTearDown(covered.dispose);
        await tester.pumpWidget(
          _app(
            pages: false,
            home: ValueListenableBuilder(
              valueListenable: covered,
              builder: (context, isCovered, _) => Navigator(
                onDidRemovePage: (_) {},
                pages: [
                  _Page(
                    key: const ValueKey('below'),
                    child: Column(
                      children: [
                        _field(below),
                        ValueListenableBuilder(
                          valueListenable: covered,
                          builder: (context, isCovered, _) =>
                              isCovered && sourceGoes
                              ? const SizedBox()
                              : _Source(controller: portal, shown: shown),
                        ),
                      ],
                    ),
                  ),
                  if (isCovered)
                    _Page(key: const ValueKey('above'), child: _field(above)),
                ],
              ),
            ),
          ),
        );
        below.requestFocus();
        await tester.pump();
        portal.present();
        await tester.pumpAndSettle();
        expect(below.hasFocus, isFalse);

        covered.value = true;
        await tester.pumpAndSettle();
        expect(find.text('Hint'), findsNothing);
        expect(below.hasFocus, isFalse);
        final page = FocusScope.of(above.enclosingScope!.context!);
        expect(page.hasFocus, isTrue);
      });
    }
  }

  for (final inPortal in [false, true]) {
    testWidgets(
      'what does not take the focus leaves it as it comes and goes, '
      '${inPortal ? 'in a portal' : 'as a route'}',
      (tester) async {
        final typing = FocusNode(debugLabel: 'typing');
        addTearDown(typing.dispose);
        final portal = PresentationPortalController();
        final page = GlobalKey();
        final moves = <FocusNode?>[];
        void note() => moves.add(FocusManager.instance.primaryFocus);
        FocusManager.instance.addListener(note);
        addTearDown(() => FocusManager.instance.removeListener(note));
        final hint = Presentation<void, _Hint>(
          motion: (environment) => _Hint(clock: environment.clock),
          builder: (context, motion) =>
              const Focus(child: Text('Hint', key: ValueKey('hint'))),
          modal: (_) => false,
          takesFocus: false,
        );
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
              settings: settings,
              pageBuilder: (context, _, _) => builder(context),
            ),
            home: PresentationPortal(
              key: page,
              controller: portal,
              presentation: hint,
              child: Focus(
                focusNode: typing,
                autofocus: true,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(typing.hasPrimaryFocus, isTrue);
        moves.clear();

        final route = PresentationRoute<void>(presentation: hint);
        if (inPortal) {
          portal.present();
        } else {
          showPresentation(page.currentContext!, route).ignore();
        }
        await tester.pumpAndSettle();
        expect(find.text('Hint'), findsOneWidget);
        expect(typing.hasPrimaryFocus, isTrue);

        if (inPortal) {
          portal.dismiss(DismissTrigger.programmatic);
        } else {
          route.dismiss(DismissTrigger.programmatic);
        }
        await tester.pumpAndSettle();
        expect(find.text('Hint'), findsNothing);
        expect(typing.hasPrimaryFocus, isTrue);
        expect(moves, isEmpty, reason: 'not for one frame');
      },
    );
  }
}
