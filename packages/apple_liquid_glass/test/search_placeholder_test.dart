import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _hint = 'Artists, songs and lyrics';

/// The hint as a frame draws it: how many of its letters stand before the
/// ellipsis, whether one ends it, and how far what shows of its line stands
/// from the field's ends, in the reading direction.
typedef _Drawn = ({int letters, bool cut, double start, double end});

int _lettersIn(RenderParagraph hint) => [
  for (var i = 0; i < _hint.length; i++)
    if (hint
        .getBoxesForSelection(
          TextSelection(baseOffset: i, extentOffset: i + 1),
        )
        .isNotEmpty)
      i,
].length;

_Drawn? _drawnIn(WidgetTester tester, Finder field) {
  final hint = find.descendant(of: field, matching: find.text(_hint));
  if (hint.evaluate().isEmpty) return null;
  final text = tester.renderObject<RenderParagraph>(hint);
  final host = tester.renderObject<RenderBox>(field);
  final box = Offset.zero & host.size;
  var line = MatrixUtils.transformRect(
    text.getTransformTo(host),
    Offset.zero & text.size,
  );
  for (RenderObject child = text; child != host; child = child.parent!) {
    final over = child.parent!;
    if (over.describeApproximatePaintClip(child) case final clip?) {
      line = line.intersect(
        MatrixUtils.transformRect(over.getTransformTo(host), clip),
      );
    }
  }
  final rtl = text.textDirection == TextDirection.rtl;
  return (
    letters: _lettersIn(text),
    cut: text.didExceedMaxLines,
    start: rtl ? box.right - line.right : line.left - box.left,
    end: rtl ? line.left - box.left : box.right - line.right,
  );
}

/// What the hint goes through while its field moves to rest.
Future<List<_Drawn>> _drawnToRest(WidgetTester tester, Finder field) async {
  final drawn = <_Drawn>[];
  for (var i = 0; i < 180; i++) {
    await tester.pump(const Duration(microseconds: 8333));
    if (field.evaluate().isEmpty) continue;
    if (_drawnIn(tester, field) case final frame?) drawn.add(frame);
  }
  return drawn;
}

void _expectCutOnce(List<_Drawn> frames, {required _Drawn from}) {
  final to = frames.last;
  expect(
    {for (final frame in frames) frame.letters},
    everyElement(anyOf(from.letters, to.letters)),
    reason: 'no letter falls off or comes on its own',
  );
  var turns = 0;
  var letters = from.letters;
  for (final frame in frames) {
    if (frame.letters != letters) turns++;
    letters = frame.letters;
  }
  expect(turns, lessThanOrEqualTo(1));
  expect(
    [for (final frame in frames) frame.start],
    everyElement(moreOrLessEquals(from.start, epsilon: 0.01)),
    reason: 'the first letter keeps its place in the field',
  );
  expect(
    [for (final frame in frames) frame.end],
    everyElement(greaterThanOrEqualTo(13)),
    reason: 'the field says what it hides of the hint',
  );
  _expectEllipsis(to);
}

void _expectEllipsis(_Drawn? hint) {
  expect(hint, isNotNull);
  expect(hint!.cut, isTrue, reason: 'an ellipsis ends the hint');
  expect(hint.letters, inInclusiveRange(4, _hint.length - 1));
  expect(hint.end, greaterThanOrEqualTo(13));
}

void main() {
  for (final direction in TextDirection.values) {
    Future<void> show(WidgetTester tester, Widget home) =>
        tester.pumpWidget(GlassTestApp(textDirection: direction, home: home));

    group('$direction', () {
      testWidgets('a hint with no room for it ends in an ellipsis, and one '
          'that has it stands whole', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        Future<_Drawn?> at(double width) async {
          await show(
            tester,
            Center(
              child: SizedBox(
                width: width,
                child: const GlassSearchField(placeholder: _hint),
              ),
            ),
          );
          return _drawnIn(tester, find.byType(GlassSearchField));
        }

        _expectEllipsis(await at(300));
        await tester.pumpWidget(const SizedBox());
        GlassTestWindows.iPhoneLandscape.apply(tester);
        final whole = (await at(600))!;
        expect(whole.cut, isFalse);
        expect(whole.letters, _hint.length);
      });

      testWidgets('under a large title the hint is cut once as the field '
          'makes room for its close button, and once as it takes it back', (
        tester,
      ) async {
        GlassTestWindows.iPhone.apply(tester);
        final search = GlassSearchController();
        addTearDown(search.dispose);
        await show(
          tester,
          GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              largeTitle: const Text('Music'),
              searchField: GlassSearchField(
                controller: search,
                placeholder: _hint,
              ),
            ),
            child: ListView(children: const [SizedBox(height: 2000)]),
          ),
        );
        final field = find.byType(GlassSearchField);
        final rest = _drawnIn(tester, field)!;
        _expectEllipsis(rest);
        search.openView();
        final opening = await _drawnToRest(tester, field);
        _expectCutOnce(opening, from: rest);
        expect(opening.last.letters, lessThan(rest.letters));
        search.closeView();
        final closing = await _drawnToRest(tester, field);
        _expectCutOnce(closing, from: opening.last);
        expect(closing.last, rest);
      });

      testWidgets('in a toolbar the hint is cut once as an item takes room '
          'from the field, as the search opens and as the field leaves', (
        tester,
      ) async {
        GlassTestWindows.iPhone.apply(tester);
        final search = GlassSearchController();
        addTearDown(search.dispose);
        final navigator = GlobalKey<NavigatorState>();
        Widget page({required bool more}) => GlassPageScaffold(
          toolbar: GlassToolbar(
            items: [
              GlassBarSearchItem(
                controller: search,
                field: GlassSearchField(
                  controller: search,
                  placeholder: _hint,
                ),
              ),
              if (more)
                GlassBarItem(label: const Text('Edit'), onPressed: () {}),
            ],
          ),
          child: const SizedBox.expand(),
        );
        final more = ValueNotifier(false);
        addTearDown(more.dispose);
        await tester.pumpWidget(
          GlassTestApp(
            textDirection: direction,
            home: Navigator(
              key: navigator,
              onGenerateRoute: (_) => GlassPageRoute<void>(
                builder: (_) => ValueListenableBuilder(
                  valueListenable: more,
                  builder: (_, more, _) => page(more: more),
                ),
              ),
            ),
          ),
        );
        await tester.settleMotion();
        final field = find.byType(GlassSearchField);
        var last = _drawnIn(tester, field)!;
        _expectEllipsis(last);
        for (final change in <VoidCallback>[
          () => more.value = true,
          () => more.value = false,
          search.openView,
          search.closeView,
        ]) {
          change();
          final frames = await _drawnToRest(tester, field);
          _expectCutOnce(frames, from: last);
          last = frames.last;
        }
        final page2 = GlassPageRoute<void>(
          builder: (_) => GlassPageScaffold(
            toolbar: GlassToolbar(
              items: [
                const GlassBarSpacer(),
                GlassBarItem(label: const Text('Edit'), onPressed: () {}),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        );
        navigator.currentState!.push(page2);
        final leaving = await _drawnToRest(tester, field);
        expect(leaving, isNotEmpty);
        expect({for (final frame in leaving) frame.letters}, {last.letters});
      });

      for (final scale in [1.0, 1.6]) {
        testWidgets(
          'in a tab bar the circle turns into the field with the hint '
          'as the field cuts it, its text $scale times as large',
          (tester) async {
            GlassTestWindows.iPhone.apply(tester);
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            final search = GlassSearchController();
            addTearDown(search.dispose);
            await show(
              tester,
              GlassTabScaffold(
                search: GlassTabBarSearch(
                  controller: search,
                  field: GlassSearchField(
                    controller: search,
                    placeholder: _hint,
                  ),
                ),
                tabs: [
                  for (final name in ['Home', 'Library'])
                    GlassTab(
                      id: name,
                      icon: const SizedBox.square(dimension: 24),
                      label: Text(name),
                      builder: (context) => const SizedBox.expand(),
                    ),
                ],
                searchBuilder: (context) => const SizedBox.expand(),
              ),
            );
            await tester.settleMotion();
            final hints = find.text(_hint);
            for (final change in [search.openView, search.closeView]) {
              change();
              final letters = <int>[];
              for (var i = 0; i < 180; i++) {
                await tester.pump(const Duration(microseconds: 8333));
                // The circle's hint and the field's, which show in turn.
                final drawn = {
                  for (final hint in tester.renderObjectList<RenderParagraph>(
                    hints,
                  ))
                    _lettersIn(hint),
                };
                expect(drawn.length, lessThanOrEqualTo(1), reason: 'frame $i');
                if (drawn.firstOrNull case final count?
                    when count != letters.lastOrNull) {
                  letters.add(count);
                }
              }
              expect(letters.length, lessThanOrEqualTo(2));
              expect(letters, everyElement(inExclusiveRange(4, _hint.length)));
              if (search.isOpen) {
                _expectEllipsis(
                  _drawnIn(tester, find.byType(GlassSearchField)),
                );
              }
            }
          },
        );
      }
    });
  }
}
