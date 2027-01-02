import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/tab_scaffold/_photos.dart';
import 'package:glass_docs_demos/demos/tab_scaffold/_window.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
const _covers = {
  'Library': Photo.aurora,
  'Places': Photo.city,
  'Shared': Photo.bloom,
  'Dunes': Photo.dunes,
  'Lakes': Photo.alpine,
  'Coast': Photo.coast,
};

class const Gallery({super.key}) extends StatelessWidget {
  static const _tabs = [
    ('Library', CupertinoIcons.photo_fill),
    ('Places', CupertinoIcons.map_fill),
    ('Shared', CupertinoIcons.person_2_fill),
    ('Dunes', CupertinoIcons.rectangle_stack_fill),
    ('Lakes', CupertinoIcons.rectangle_stack_fill),
    ('Coast', CupertinoIcons.rectangle_stack_fill),
  ];

  // #docregion look
  @override
  Widget build(BuildContext context) => GlassTabScaffold(
    layout: GlassTabLayoutPolicy.custom(
      (environment, size) => size.width < 668
          ? const GlassTabLayout.bottom()
          : const GlassTabLayout.none(),
    ),
    chromeBuilder: (context, child) => Row(
      children: [
        const SizedBox(
          width: 260,
          child: GlassPane(right: false, child: CoverPanel()),
        ),
        Expanded(child: GlassPane(left: false, child: child)),
      ],
    ),
    tabs: [
      for (final (index, (name, glyph)) in _tabs.indexed)
        GlassTab(
          id: name,
          icon: Icon(glyph),
          label: Text(name),
          sidebarOnly: index > 2,
          builder: (context) => PhotoGrid(name, from: index),
        ),
    ],
  );
}

class const CoverPanel({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tabs = GlassTabs.of(context);
    return GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      padding: const EdgeInsets.all(14) + MediaQuery.paddingOf(context),
      children: [
        for (final tab in tabs.all)
          RawGlassButton(
            isSelected: tab == tabs.selected,
            onPressed: () => tabs.select(tab.id),
            builder: (context, button) => Cover(
              _covers[tab.id]!,
              framed: button.states.contains(WidgetState.selected),
              child: button.label,
            ),
            child: tab.label,
          ),
      ],
    );
  }
}
// #enddocregion look

class const Cover(
  final Photo photo, {
  required final bool framed,
  required final Widget child,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(22),
        side: framed
            ? BorderSide(color: GlassTheme.tintOf(context), width: 3)
            : BorderSide.none,
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.all(5),
      child: Container(
        padding: const EdgeInsets.all(10),
        alignment: AlignmentDirectional.bottomStart,
        decoration: ShapeDecoration(
          image: DecorationImage(image: photo.image, fit: BoxFit.cover),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(17),
          ),
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(
            color: Color(0xFFFFFFFF),
            fontSize: 15,
            fontWeight: FontWeight.w600,
            shadows: [Shadow(blurRadius: 10)],
          ),
          child: child,
        ),
      ),
    ),
  );
}
// #enddocregion

const demo = Demo(
  child: AppWindow(child: Gallery()),
  frame: DemoFrame.bare,
  width: 1000,
  height: 620,
);
