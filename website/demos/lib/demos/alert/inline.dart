import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const UpdateCard({super.key}) extends StatelessWidget {
  @override
  // #docregion look
  Widget build(BuildContext context) => GlassAlert(
    title: const Text('Trains are late'),
    message: const Text('Line 4 runs every 20 minutes until noon.'),
    actions: const [
      GlassAlertCancel(child: Text('Hide')),
      GlassAlertAction(
        value: 'Line 7',
        isDefaultAction: true,
        child: Text('Reroute'),
      ),
    ],
    onChosen: (action) => debugPrint(action.value ?? 'Hidden'),
  );
  // #enddocregion look
}
// #enddocregion

const demo = Demo(
  child: UpdateCard(),
  backdrop: Backdrop.alpine,
  height: 340,
  zoom: 1.5,
);
