// A page that leaves, or comes in, while another presentation opens over it:
// what lies under the page goes on as if nothing had come between.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Shows = void Function(BuildContext context, WidgetBuilder page);

void _glassPage(BuildContext context, WidgetBuilder page) => Navigator.of(
  context,
).push(GlassPageRoute<void>(builder: page)).ignore();

void _cover(BuildContext context, WidgetBuilder page) =>
    showGlassFullScreen<void>(context: context, builder: page).ignore();

void _sheet(BuildContext context, WidgetBuilder page) =>
    showGlassSheet<void>(context: context, builder: page).ignore();

void _alert(BuildContext context, WidgetBuilder _) => showGlassAlert<int>(
  context: context,
  title: const Text('Alert'),
  actions: const [GlassAlertAction(value: 1, child: Text('OK'))],
).ignore();

Widget _plain(BuildContext context) =>
    const ColoredBox(color: Color(0xffaaaaaa));

const _mark = Key('mark');

/// Shows what [shows] puts below another page, with [_mark] on it, and returns
/// a context of the first page.
Future<BuildContext> _under(
  WidgetTester tester,
  _Shows shows, {
  TextDirection direction = TextDirection.ltr,
  bool crossFades = false,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  late BuildContext home;
  await tester.pumpWidget(
    GlassTestApp(
      key: UniqueKey(),
      builder: (context, child) => MotionTraitsOverride(
        reduceMotion: crossFades,
        prefersCrossFade: crossFades,
        child: Directionality(textDirection: direction, child: child!),
      ),
      home: Builder(
        builder: (context) {
          home = context;
          return const SizedBox.expand();
        },
      ),
    ),
  );
  shows(
    home,
    (_) => const Center(
      child: SizedBox.square(
        key: _mark,
        dimension: 20,
        child: ColoredBox(color: Color(0xff000000)),
      ),
    ),
  );
  await tester.settleMotion();
  return home;
}

double _markAt(WidgetTester tester) =>
    tester.getCenter(find.byKey(_mark, skipOffstage: false)).dx;

/// Where each frame draws what [shows] put below a page that is popped
/// [popsAt] frames after its push, in the frame in which [next] opens.
Future<List<double>> _way(
  WidgetTester tester,
  _Shows shows,
  _Shows next, {
  required TextDirection direction,
  required int popsAt,
}) async {
  final home = await _under(tester, shows, direction: direction);
  _glassPage(home, _plain);
  await tester.pumpMotionFrames(popsAt);
  Navigator.of(home).pop();
  next(home, _plain);
  final way = <double>[];
  for (var i = 0; i < 60; i++) {
    await tester.pumpMotionFrames(1);
    way.add(_markAt(tester));
  }
  return way;
}

void main() {
  for (final (name, next) in [('a cover', _cover), ('an alert', _alert)]) {
    for (final direction in TextDirection.values) {
      for (final popsAt in [6, 14]) {
        testWidgets('a full-screen cover does not jump as the page that comes '
            'in over it makes way after $popsAt frames for $name '
            '(${direction.name})', (tester) async {
          final [glass, way] = [
            for (final shows in [_glassPage, _cover])
              await _way(
                tester,
                shows,
                next,
                direction: direction,
                popsAt: popsAt,
              ),
          ];
          expect(glass.first, isNot(moreOrLessEquals(201, epsilon: 20)));
          for (final (i, x) in way.indexed) {
            expect(x, moreOrLessEquals(glass[i], epsilon: 0.5), reason: '$i');
          }
        });
      }
    }
  }

  for (final (name, shows, pops) in [
    ('a full-screen cover that leaves with it', _cover, 2),
    ('a sheet, which stands still,', _sheet, 1),
  ]) {
    testWidgets('an alert that comes as a page leaves changes nothing in how '
        '$name moves under it', (tester) async {
      final ways = <List<double>>[];
      for (final alert in [false, true]) {
        final home = await _under(tester, shows);
        _glassPage(home, _plain);
        await tester.pumpMotionFrames(9);
        for (var i = 0; i < pops; i++) {
          Navigator.of(home).pop();
        }
        await tester.pumpMotionFrames(1);
        if (alert) _alert(home, _plain);
        final way = <double>[];
        for (var i = 0; i < 12; i++) {
          await tester.pumpMotionFrames(1);
          way.add(_markAt(tester));
        }
        ways.add(way);
        await tester.settleMotion();
      }
      expect(ways.last, ways.first);
    });
  }

  for (final (name, shows, frames) in [
    ('full-screen cover', _cover, 22),
    ('glass page', _glassPage, 10),
  ]) {
    testWidgets('a page that cross-fades over a $name on its way in lets the '
        'sheet under both show less and less, until it is gone', (
      tester,
    ) async {
      final home = await _under(tester, _sheet, crossFades: true);
      shows(home, _plain);
      await tester.pumpMotionFrames(frames);
      _glassPage(home, _plain);
      final probe = GlassContinuityProbe(tester)..sample();
      await probe.pump(60);
      expect(probe.takeJumps(), isEmpty);
      expect(find.byKey(_mark), findsNothing);
    });
  }
}
