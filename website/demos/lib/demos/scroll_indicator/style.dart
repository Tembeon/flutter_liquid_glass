import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const TrailLog({super.key}) extends StatelessWidget {
  static const _legs = [
    'Car park to the ford',
    'Up through the birches',
    'The long traverse',
    'Snow line',
    'Ridge, with a view west',
    'Down the old mule track',
  ];

  // #docregion look
  static const _theme = GlassThemeData(
    styles: [
      GlassScrollIndicatorStyle(
        color: Color(0xE6FF6A3D),
        thickness: 6,
        heldThickness: 12,
      ),
    ],
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) => GlassTheme(
    data: _theme,
    child: GlassPageScaffold(
      navigationBar: const GlassNavigationBar(title: Text('Trail log')),
      child: SafeArea(
        top: false,
        bottom: false,
        child: ListView.builder(
          itemCount: 40,
          itemBuilder: (context, i) => GlassListRow(
            title: Text(_legs[i % _legs.length]),
            subtitle: Text('Kilometre ${i + 1}'),
          ),
        ),
      ),
    ),
  );
}
// #enddocregion

const demo = Demo(
  child: TrailLog(),
  frame: DemoFrame.phone,
  height: 600,
  zoom: 1.5,
);
