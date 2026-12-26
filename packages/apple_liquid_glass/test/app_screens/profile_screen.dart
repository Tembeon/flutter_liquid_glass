import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/rendering.dart'
    show OverScrollHeaderStretchConfiguration;
import 'package:flutter/widgets.dart';

class const ProfileScreen({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      trailing: [
        GlassBarButton(
          icon: const Icon(CupertinoIcons.ellipsis),
          semanticLabel: 'More',
          menuChildren: [
            GlassMenuItem(title: 'Share profile', onPressed: () {}),
            const GlassMenuDivider(),
            GlassMenuItem(title: 'Block', destructive: true, onPressed: () {}),
          ],
        ),
      ],
    ),
    child: CustomScrollView(
      slivers: [
        const SliverPersistentHeader(delegate: _Cover()),
        SliverToBoxAdapter(
          child: Row(
            children: [
              GlassButton.prominent(
                onPressed: () {},
                child: const Text('Follow'),
              ),
              GlassButton(onPressed: () {}, child: const Text('Message')),
            ],
          ),
        ),
        SliverToBoxAdapter(
          child: GlassListSection(
            children: [
              for (final post in const ['Dunes', 'Coast', 'City'])
                GlassListRow(title: Text(post), onPressed: () {}),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The cover, which grows as the page is pulled down.
class const _Cover() extends SliverPersistentHeaderDelegate {
  @override
  double get minExtent => 280;

  @override
  double get maxExtent => 280;

  @override
  OverScrollHeaderStretchConfiguration get stretchConfiguration =>
      OverScrollHeaderStretchConfiguration();

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      const SizedBox.expand(child: ColoredBox(color: Color(0xFFB5651D)));

  @override
  bool shouldRebuild(_Cover oldDelegate) => false;
}
