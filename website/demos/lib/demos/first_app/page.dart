import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
void main() => runApp(const GreenhouseApp());

class const GreenhouseApp({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const GlassApp(
    title: 'Greenhouse',
    debugShowCheckedModeBanner: false,
    home: DevicesPage(),
  );
}

class const DevicesPage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(largeTitle: Text('Devices')),
    child: Center(
      child: GlassButton.prominent(
        onPressed: () => debugPrint('Looking around'),
        child: const Text('Find devices'),
      ),
    ),
  );
}
// #enddocregion

const demo = Demo(child: GreenhouseApp(), frame: DemoFrame.phone);
