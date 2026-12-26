import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const PlayerScreen({super.key}) extends StatefulWidget {
  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState() extends State<PlayerScreen> {
  bool playing = false;
  double position = 42;

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const GlassSurface(
          shape: .roundedSuperellipse(radius: 24),
          child: SizedBox.square(dimension: 280),
        ),
        const Text('Dunes', style: TextStyle(fontSize: 22)),
        GlassSlider(
          value: position,
          max: 215,
          onChanged: (v) => setState(() => position = v),
          minimumValueLabel: Text('${position.round()} s'),
          maximumValueLabel: const Text('215 s'),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 16,
          children: [
            GlassButton(
              semanticLabel: 'Back',
              onPressed: () => setState(() => position = 0),
              child: const Icon(CupertinoIcons.backward_fill),
            ),
            GlassButton.prominent(
              style: const GlassButtonStyle(controlSize: .large),
              semanticLabel: playing ? 'Pause' : 'Play',
              onPressed: () => setState(() => playing = !playing),
              child: Icon(
                playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
              ),
            ),
            GlassButton(
              semanticLabel: 'Next',
              onPressed: () {},
              child: const Icon(CupertinoIcons.forward_fill),
            ),
          ],
        ),
      ],
    ),
  );
}
