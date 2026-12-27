// A page pushed over a page that is not a GlassPageRoute: a full-screen cover,
// or one of the app's own routes. It moves as a glass page below does, on the
// way in as on the way out.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Shows = void Function(BuildContext context, WidgetBuilder page);

final _below = <String, _Shows>{
  'full-screen cover': (context, page) =>
      showGlassFullScreen<void>(context: context, builder: page).ignore(),
  'route of the app': (context, page) => _push(
    context,
    PageRouteBuilder<void>(pageBuilder: (context, _, _) => page(context)),
  ),
};

void _glassPage(BuildContext context, WidgetBuilder page) =>
    _push(context, GlassPageRoute<void>(builder: page));

// A page with a transition of its own.
void _posedPage(BuildContext context, WidgetBuilder page) => _push(
  context,
  GlassPageRoute<void>(
    style: const GlassPageStyle(
      motion: GlassPresentationMotionStyle(
        transition: ContentTransition.pose(
          insert: MotionPose(opacity: 0),
          remove: MotionPose(offsetFraction: Offset(-0.1, 0)),
        ),
      ),
    ),
    builder: page,
  ),
);

void _alert(BuildContext context, WidgetBuilder _) => showGlassAlert<int>(
  context: context,
  title: const Text('Alert'),
  actions: const [GlassAlertAction(value: 1, child: Text('OK'))],
).ignore();

void _push(BuildContext context, Route<void> route) =>
    Navigator.of(context).push(route).ignore();

Widget _plain(BuildContext context) =>
    const ColoredBox(color: Color(0xffaaaaaa));

const _mark = Key('mark');

/// Where each frame draws the page that [shows] puts below another one while
/// that one comes in, for [popsAt] frames where it turns back, and goes: in the
/// frame where [next] opens, if any.
Future<List<double>> _way(
  WidgetTester tester,
  _Shows shows, {
  TextDirection direction = TextDirection.ltr,
  int? popsAt,
  _Shows? next,
}) async {
  GlassTestWindows.iPhone.apply(tester);
  late BuildContext home;
  await tester.pumpWidget(
    GlassTestApp(
      key: UniqueKey(),
      builder: (context, child) =>
          Directionality(textDirection: direction, child: child!),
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
    (_) => const Center(child: SizedBox.square(key: _mark, dimension: 20)),
  );
  await tester.settleMotion();
  _glassPage(home, _plain);
  final way = <double>[];
  Future<void> run(int frames) async {
    for (var i = 0; i < frames; i++) {
      await tester.pumpMotionFrames(1);
      way.add(tester.getCenter(find.byKey(_mark, skipOffstage: false)).dx);
    }
  }

  await run(popsAt ?? 60);
  Navigator.of(home).pop();
  next?.call(home, _plain);
  await run(60);
  return way;
}

void main() {
  for (final MapEntry(key: name, value: shows) in _below.entries) {
    for (final direction in TextDirection.values) {
      for (final popsAt in [null, 6]) {
        testWidgets('a $name moves as a glass page under a page that comes '
            '${popsAt == null ? 'and goes' : 'in and turns back'} '
            '(${direction.name})', (tester) async {
          final glass = await _way(
            tester,
            _glassPage,
            direction: direction,
            popsAt: popsAt,
          );
          final way = await _way(
            tester,
            shows,
            direction: direction,
            popsAt: popsAt,
          );
          expect(glass[5], isNot(moreOrLessEquals(201, epsilon: 20)));
          for (final (i, x) in way.indexed) {
            expect(
              x,
              moreOrLessEquals(glass[i], epsilon: 0.5),
              reason: '$i',
            );
          }
        });
      }
    }
  }

  for (final MapEntry(key: under, value: shows) in _below.entries) {
    for (final MapEntry(key: name, value: next) in {
      'a page': _glassPage,
      'a page with a transition of its own': _posedPage,
      if (under == 'full-screen cover') ...{
        'a cover': _below['full-screen cover']!,
        'an alert': _alert,
      },
    }.entries) {
      for (final popsAt in [6, 14]) {
        testWidgets(
          'a $under does not jump as the page that comes in over it '
          'makes way after $popsAt frames for $name',
          (tester) async {
            final glass = await _way(
              tester,
              _glassPage,
              popsAt: popsAt,
              next: next,
            );
            final way = await _way(tester, shows, popsAt: popsAt, next: next);
            for (final (i, x) in way.indexed) {
              expect(x, moreOrLessEquals(glass[i], epsilon: 0.5), reason: '$i');
            }
          },
        );
      }
    }
  }
}
