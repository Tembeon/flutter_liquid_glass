import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

class const EmptyScreen({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: const GlassNavigationBar(largeTitle: Text('Trips')),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          const Icon(CupertinoIcons.airplane, size: 48),
          const GlassDefaultTextStyle(
            role: .title2,
            child: Text('No trips yet'),
          ),
          const GlassDefaultTextStyle(
            role: .body,
            style: TextStyle(color: GlassColors.secondaryLabel),
            child: Text('Trips you plan show up here.'),
          ),
          GlassButton.prominent(
            onPressed: () {},
            child: const Text('Plan a trip'),
          ),
        ],
      ),
    ),
  );
}
