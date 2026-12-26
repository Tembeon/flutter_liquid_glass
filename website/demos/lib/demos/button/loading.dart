import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const SyncButton({super.key}) extends StatelessWidget {
  // #docregion look
  Future<void> _sync() => Future<void>.delayed(const Duration(seconds: 2));

  @override
  Widget build(BuildContext context) => GlassButton.prominent(
    onPressed: _sync,
    awaitsOnPressed: true,
    child: const Text('Sync now'),
  );
  // #enddocregion look
}
// #enddocregion

const demo = Demo(
  child: SyncButton(),
  backdrop: Backdrop.alpine,
  height: 240,
  zoom: 2.4,
);
