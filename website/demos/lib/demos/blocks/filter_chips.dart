import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart' show MotionNumericText;
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
enum Wish(final String label, final IconData icon) {
  pets('Pets', CupertinoIcons.paw),
  lake('By the lake', CupertinoIcons.drop),
  sauna('Sauna', CupertinoIcons.flame),
  wifi('Wi-Fi', CupertinoIcons.wifi),
}

class const Cabin(
  final String name,
  final Photo photo,
  final int price,
  final Set<Wish> has,
) {}

const cabins = [
  Cabin('Pine hut', Photo.alpine, 90, {Wish.pets, Wish.lake}),
  Cabin('Boat house', Photo.coast, 160, {Wish.lake, Wish.wifi, Wish.sauna}),
  Cabin('Dune lodge', Photo.dunes, 120, {Wish.wifi, Wish.pets}),
  Cabin('North cabin', Photo.aurora, 145, {Wish.sauna, Wish.lake, Wish.pets}),
  Cabin('Garden room', Photo.bloom, 75, {Wish.wifi}),
];

class const CabinsPage({super.key}) extends StatefulWidget {
  @override
  State<CabinsPage> createState() => _CabinsPageState();
}

class _CabinsPageState() extends State<CabinsPage> {
  var _wishes = <Wish>{};
  int? _most;

  List<Cabin> get _found => [
    for (final cabin in cabins)
      if (cabin.has.containsAll(_wishes) && cabin.price <= (_most ?? 1000))
        cabin,
  ];

  // #docregion change
  /// The chips and the rows both move on the spring of this one change.
  void _filter(Set<Wish> wishes, int? most) => withSpring(
    Spring.snappy,
    () => setState(() {
      _wishes = wishes;
      _most = most;
    }),
  );
  // #enddocregion change

  @override
  Widget build(BuildContext context) {
    final found = _found;
    return GlassPageScaffold(
      backgroundColor: GlassColors.systemGroupedBackground,
      navigationBar: GlassNavigationBar(
        title: const Text('Cabins'),
        subtitle: Semantics(
          container: true,
          liveRegion: true,
          child: Text('${found.length} free this weekend'),
        ),
      ),
      child: GlassSafeAreaBar(
        edge: AxisDirection.up,
        bar: _chips(),
        child: GlassContentScroll(
          child: CustomScrollView(
            slivers: [
              SliverSafeArea(
                sliver: GlassSliverListSection(
                  ids: [for (final cabin in found) cabin.name],
                  itemCount: found.length,
                  itemBuilder: (context, i) => CabinRow(found[i]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // #docregion chips
  Widget _chips() {
    final count = _wishes.length + (_most == null ? 0 : 1);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      // The row scrolls under a sidebar or a notch, and starts clear of it.
      padding:
          MediaQuery.paddingOf(context).copyWith(top: 4, bottom: 8) +
          const EdgeInsets.symmetric(horizontal: 16),
      child: MotionLayout(
        layoutBuilder: (context, chips) => Row(spacing: 8, children: chips),
        children: [
          if (count > 0)
            GlassButton(
              key: const ValueKey('clear'),
              style: _chip,
              semanticLabel: 'Clear $count filters',
              onPressed: () => _filter(const {}, null),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  const Icon(CupertinoIcons.xmark),
                  MotionNumericText('$count'),
                ],
              ),
            ),
          GlassPopUpButton<int?>(
            key: const ValueKey('price'),
            value: _most,
            onChanged: (most) => _filter(_wishes, most),
            menuChildren: const [
              GlassPopUpItem(value: null, title: 'Any price'),
              GlassPopUpItem(value: 100, title: 'Up to 100'),
              GlassPopUpItem(value: 150, title: 'Up to 150'),
            ],
            builder: (context, details) => GlassButton(
              style: _chip,
              isSelected: _most != null,
              onPressed: details.onPressed,
              statesController: details.statesController,
              focusNode: details.focusNode,
              child: details.label,
            ),
          ),
          for (final wish in Wish.values)
            GlassButton(
              key: ValueKey(wish),
              style: _chip,
              isSelected: _wishes.contains(wish),
              onPressed: () => _filter(
                _wishes.contains(wish)
                    ? _wishes.difference({wish})
                    : _wishes.union({wish}),
                _most,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [Icon(wish.icon), Text(wish.label)],
              ),
            ),
        ],
      ),
    );
  }

  static final _chip = GlassButton.styleFrom(
    controlSize: GlassControlSize.small,
    iconSize: 15,
  );
  // #enddocregion chips
}

class const CabinRow(final Cabin cabin, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassListRow(
    leading: ClipRSuperellipse(
      borderRadius: BorderRadius.circular(12),
      child: Image(
        image: cabin.photo.image,
        width: 64,
        height: 64,
        fit: BoxFit.cover,
      ),
    ),
    title: Text(cabin.name),
    subtitle: Text([for (final wish in cabin.has) wish.label].join(', ')),
    detail: Text('${cabin.price}'),
  );
}
// #enddocregion

const demo = Demo(child: CabinsPage(), frame: DemoFrame.phone);
