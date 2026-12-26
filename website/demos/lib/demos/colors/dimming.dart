import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const VioletHour({super.key}) extends StatelessWidget {
  // #docregion look
  static const _theme = GlassThemeData(
    colorScheme: GlassColorScheme(dimming: Color(0x8C2A1259)),
  );
  // #enddocregion look

  @override
  Widget build(BuildContext context) => const GlassTheme(
    data: _theme,
    child: Align(alignment: Alignment(0, 0.86), child: _Tides()),
  );
}

class const _Tides() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassButton(
    onPressed: () => showGlassSheet<void>(
      context: context,
      detents: const [GlassSheetDetent.medium],
      showDragHandle: true,
      semanticLabel: 'Tides',
      builder: (context) => const SafeArea(
        top: false,
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 40, 20, 20),
          child: Text('High water at 21:14, two hours after sunset.'),
        ),
      ),
    ),
    child: const Text('Tides tonight'),
  );
}
// #enddocregion

const demo = Demo(
  child: VioletHour(),
  frame: DemoFrame.phone,
  backdrop: Backdrop.coast,
);
