import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _backGesture(WidgetTester tester, String method, [Object? of]) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/backgesture',
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, of)),
      (_) {},
    );

void main() {
  final shows = <String, void Function(BuildContext context)>{
    'page': (context) => Navigator.of(context).push(
      GlassPageRoute<void>(builder: (context) => const Text('New')),
    ),
    'zoomed page': (context) => Navigator.of(context).push(
      GlassPageRoute<void>(
        source: MotionSource(),
        builder: (context) => const Text('New'),
      ),
    ),
    'sheet': (context) => showGlassSheet<void>(
      context: context,
      builder: (context) => const Text('New'),
    ),
    'full screen': (context) => showGlassFullScreen<void>(
      context: context,
      builder: (context) => const Text('New'),
    ),
    'alert': (context) => showGlassAlert(
      context: context,
      title: const Text('New'),
      actions: const [GlassAlertAction(value: 'OK', child: Text('OK'))],
    ),
  };
  final backs = <String, Future<void> Function(WidgetTester tester)>{
    "the system's back": (tester) => tester.binding.handlePopRoute(),
    'a back gesture let go at once': (tester) async {
      await _backGesture(tester, 'startBackGesture', {
        'touchOffset': [5.0, 300.0],
        'progress': 0.0,
        'swipeEdge': 0,
      });
      await _backGesture(tester, 'commitBackGesture');
    },
  };
  for (final MapEntry(key: name, value: show) in shows.entries) {
    for (final MapEntry(key: how, value: back) in backs.entries) {
      testWidgets('$how in the frame that pushes the $name is answered as one '
          'a frame later', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        late BuildContext home;
        await tester.pumpWidget(
          GlassTestApp(
            home: Builder(
              builder: (context) {
                home = context;
                return const Text('Home');
              },
            ),
          ),
        );
        show(home);
        await back(tester);
        expect(tester.takeException(), isNull);
        await tester.pump(glassPumpStep);
        await tester.settleMotion();
        // An alert takes no back.
        final stays = name == 'alert';
        expect(find.text('New'), stays ? findsOneWidget : findsNothing);
        expect(Navigator.of(home).canPop(), stays);
      }, variant: TargetPlatformVariant.only(TargetPlatform.android));
    }
  }
}
