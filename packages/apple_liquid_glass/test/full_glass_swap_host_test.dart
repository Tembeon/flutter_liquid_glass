// Run with `flutter test --enable-impeller --enable-flutter-gpu`; without
// them glass stays fake and the test skips.
//
// An app that starts under load shows fake glass until full glass has loaded.
// The change is one frame: it moves nothing, keeps every state, and the glass
// is as bright as it was.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart'
    show LiquidGlassLayer, debugOverrideLiquidGlassSupport, liquidGlassSupport;

Widget _app() => GlassTestApp(
  home: GlassRendererScope(
    renderer: const AdaptiveGlassRenderer(),
    child: GlassTabScaffold(
      tabs: [
        for (final id in const ['one', 'two'])
          GlassTab(
            id: id,
            icon: const SizedBox.square(dimension: 24),
            label: Text(id),
            builder: (context) => GlassPageScaffold(
              backgroundColor: const Color(0xFF3A6EA5),
              navigationBar: GlassNavigationBar(
                title: const Text('Title'),
                trailing: [
                  GlassBarItem(
                    icon: const SizedBox.square(dimension: 20),
                    semanticLabel: 'Item',
                    onPressed: () {},
                  ),
                ],
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GlassButton(onPressed: () {}, child: const Text('Button')),
                    GlassSwitch(value: true, onChanged: (_) {}),
                    GlassSlider(value: 0.4, onChanged: (_) {}),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  ),
);

final Finder _fakeLayers = find.byWidgetPredicate(
  (widget) => '${widget.runtimeType}' == 'ConsolidatedFakeGlassLayer',
  description: 'layers of fake glass',
);

Map<RenderParagraph, Rect> _places(WidgetTester tester) => {
  for (final text in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  ))
    text: MatrixUtils.transformRect(
      text.getTransformTo(null),
      Offset.zero & text.size,
    ),
};

Set<State> _states(WidgetTester tester) => {
  for (final element in tester.allElements)
    if (element case StatefulElement(:final state)) state,
};

// How far the mean of a glass's pixels may step as full glass takes over, in
// levels of 255. Measured: up to 0.1 here.
const double _step = 1;

/// The mean level of the pixels in each of [areas], from one image of the
/// whole app: glass reads what lies under it wherever that is.
Future<List<double>> _brightness(WidgetTester tester, List<Rect> areas) async {
  final view = tester.view;
  // An image of the whole app is one of the view's own layer.
  // ignore: invalid_use_of_protected_member
  final layer = tester.binding.renderViews.first.layer! as OffsetLayer;
  final data = await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & view.physicalSize);
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  final bytes = Uint8List.sublistView(data!);
  final width = view.physicalSize.width.round();
  return [
    for (final area in areas) _mean(bytes, width, area, view.devicePixelRatio),
  ];
}

double _mean(Uint8List bytes, int width, Rect area, double ratio) {
  var sum = 0;
  var count = 0;
  for (var y = (area.top * ratio).ceil(); y < area.bottom * ratio; y++) {
    for (var x = (area.left * ratio).ceil(); x < area.right * ratio; x++) {
      final at = (y * width + x) * 4;
      sum += bytes[at] + bytes[at + 1] + bytes[at + 2];
      count += 3;
    }
  }
  return sum / count;
}

void main() {
  tearDown(() => debugOverrideLiquidGlassSupport(null));

  testWidgets('full glass takes over from fake glass in one frame that moves '
      'nothing', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    debugOverrideLiquidGlassSupport(const LiquidGlassSupport.pending());
    await tester.pumpWidget(_app());
    // The first frame alone waits here, where the programs are loaded: the
    // layers start the load after it.
    expect(_fakeLayers, findsWidgets);
    final places = _places(tester);
    final states = _states(tester);
    final glass = [
      for (final layer in find.byType(LiquidGlassLayer).evaluate())
        tester.getRect(find.byWidget(layer.widget)),
    ];
    final before = await _brightness(tester, glass);

    await tester.runAsync(precacheGlass);
    expect(liquidGlassSupport.value, isA<LiquidGlassAvailableSupport>());
    await tester.pump();
    expect(_fakeLayers, findsNothing);
    expect(_places(tester), places);
    expect(states.where((state) => !state.mounted), isEmpty);
    final after = await _brightness(tester, glass);
    for (final (i, area) in glass.indexed) {
      expect(after[i], closeTo(before[i], _step), reason: '$area');
    }

    // What follows draws what the first frame of full glass drew.
    await tester.pump();
    expect(await _brightness(tester, glass), after);
  }, skip: !ui.ImageFilter.isShaderFilterSupported);
}
