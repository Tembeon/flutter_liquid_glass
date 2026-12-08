import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/backdrop.dart';
import 'package:apple_liquid_glass_example/components/component_page.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

GlassMenuItemState _on(bool on) =>
    on ? GlassMenuItemState.on : GlassMenuItemState.off;

class const MenuPage({super.key}) extends StatefulWidget {
  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState() extends State<MenuPage> {
  var _size = GlassMenuElementSize.large;
  var _icons = true;
  var _sections = true;
  var _favorite = false;
  var _sort = 'Thirst';
  var _more = false;
  var _water = 'Every week';
  var _light = 'Bright';

  List<GlassMenuEntry> _actions() => [
    for (final (title, icon) in const [
      ('Water', CupertinoIcons.drop),
      ('Move', CupertinoIcons.arrow_right_arrow_left),
      ('Share', CupertinoIcons.share),
    ])
      GlassMenuItem(
        title: title,
        icon: Icon(icon),
        iconVisibility: _icons
            ? GlassMenuIconVisibility.automatic
            : GlassMenuIconVisibility.hidden,
        onPressed: () {},
      ),
  ];

  List<GlassMenuEntry> _menu() => [
    if (_sections)
      GlassMenuSection(elementSize: _size, children: _actions())
    else
      ..._actions(),
    GlassMenuItem(
      title: _favorite ? 'Unfavorite' : 'Favorite',
      icon: const Icon(CupertinoIcons.heart),
      selectedIcon: const Icon(CupertinoIcons.heart_fill),
      iconVisibility: _icons
          ? GlassMenuIconVisibility.automatic
          : GlassMenuIconVisibility.hidden,
      state: _on(_favorite),
      onPressed: () => setState(() => _favorite = !_favorite),
    ),
    GlassMenuItem(
      title: 'Compost',
      icon: const Icon(CupertinoIcons.trash),
      iconVisibility: _icons
          ? GlassMenuIconVisibility.automatic
          : GlassMenuIconVisibility.hidden,
      destructive: true,
      onPressed: () {},
    ),
  ];

  @override
  Widget build(BuildContext context) => ComponentPage(
    name: 'GlassMenuItem',
    summary:
        'A menu that grows out of the glass of what opened it: a control '
        'in a GlassMenuAnchor, a bar item, or anything under a '
        'GlassContextMenu.',
    backdrop: Wallpaper.city,
    stageHeight: 130,
    stage: GlassMenuAnchor(
      menuChildren: _menu(),
      builder: (context, controller, child) => GlassButton(
        onPressed: controller.open,
        child: const Text('Open the menu'),
      ),
    ),
    knobs: [
      ToggleKnob(
        'Icons',
        value: _icons,
        onChanged: (on) => setState(() => _icons = on),
      ),
      ToggleKnob(
        'Actions in a section',
        value: _sections,
        onChanged: (on) => setState(() => _sections = on),
      ),
      ChoiceKnob<GlassMenuElementSize>(
        "The section's size",
        value: _size,
        options: const {
          GlassMenuElementSize.small: 'Small',
          GlassMenuElementSize.medium: 'Medium',
          GlassMenuElementSize.large: 'Large',
        },
        onChanged: (size) => setState(() => _size = size),
      ),
    ],
    ideas: [
      Idea(
        'A menu that changes while open',
        'A row with keepsMenuOpen runs its action and stays: here it '
            'shows more rows, and the menu grows on a spring. A '
            'GlassSubmenu unfolds in place.',
        child: Stage(
          backdrop: Wallpaper.dunes,
          height: 96,
          child: GlassMenuAnchor(
            menuChildren: [
              GlassMenuItem(
                title: 'New plant',
                icon: const Icon(CupertinoIcons.plus),
                onPressed: () {},
              ),
              if (_more)
                GlassMenuItem(
                  title: 'New room',
                  icon: const Icon(CupertinoIcons.house),
                  onPressed: () {},
                ),
              GlassMenuItem(
                title: _more ? 'Show less' : 'Show more',
                icon: Icon(
                  _more
                      ? CupertinoIcons.chevron_up
                      : CupertinoIcons.chevron_down,
                ),
                keepsMenuOpen: true,
                onPressed: () => setState(() => _more = !_more),
              ),
              GlassSubmenu(
                title: 'Sort by',
                subtitle: _sort,
                icon: const Icon(CupertinoIcons.arrow_up_arrow_down),
                children: [
                  GlassMenuSection(
                    singleSelection: true,
                    children: [
                      for (final sort in const ['Thirst', 'Name', 'Room'])
                        GlassMenuItem(
                          title: sort,
                          state: _on(sort == _sort),
                          onPressed: () => setState(() => _sort = sort),
                        ),
                    ],
                  ),
                ],
              ),
            ],
            builder: (context, controller, child) => GlassButton(
              onPressed: controller.open,
              child: const Text('Options'),
            ),
          ),
        ),
      ),
      Idea(
        'Out of a row',
        'The menu grows out of anything, glass or not: here the value of '
            'a list row. Pick another, and the new value rides the closing '
            'menu back into the row.',
        flush: true,
        child: GlassListSection(
          children: [
            _PopUpRow(
              title: 'Water',
              options: const [
                'Every day',
                'Every 3 days',
                'Every week',
                'Every two weeks',
              ],
              value: _water,
              onChanged: (water) => setState(() => _water = water),
            ),
            _PopUpRow(
              title: 'Light',
              options: const ['Shade', 'Bright', 'Full sun'],
              value: _light,
              onChanged: (light) => setState(() => _light = light),
            ),
          ],
        ),
      ),
      Idea(
        'Hold anything',
        'GlassContextMenu lifts its child out of the page under a long '
            'press and grows the menu beside it. A tap on the lifted '
            'picture opens it: the page grows out of it (onPreviewPressed).',
        child: Stage(
          height: null,
          child: Row(
            children: [
              for (final wallpaper in const [
                Wallpaper.bloom,
                Wallpaper.dunes,
                Wallpaper.alpine,
              ]) ...[
                Expanded(
                  child: GlassContextMenu(
                    onPreviewPressed: (preview) => Navigator.of(context).push(
                      GlassPageRoute<void>(
                        source: preview,
                        title: wallpaper.title,
                        builder: (_) => GlassPageScaffold(
                          navigationBar: GlassNavigationBar(
                            title: Text(wallpaper.title),
                          ),
                          child: SizedBox.expand(
                            child: Image(
                              image: wallpaper.image,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    ),
                    menuChildren: [
                      GlassMenuItem(
                        title: 'Share ${wallpaper.title}',
                        icon: const Icon(CupertinoIcons.share),
                        onPressed: () {},
                      ),
                      GlassMenuItem(
                        title: 'Set as cover',
                        icon: const Icon(CupertinoIcons.photo),
                        onPressed: () {},
                      ),
                      GlassMenuItem(
                        title: 'Delete',
                        icon: const Icon(CupertinoIcons.trash),
                        destructive: true,
                        onPressed: () {},
                      ),
                    ],
                    child: ClipRSuperellipse(
                      borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Image(image: wallpaper.image, fit: BoxFit.cover),
                      ),
                    ),
                  ),
                ),
                if (wallpaper != Wallpaper.alpine) const SizedBox(width: 10),
              ],
            ],
          ),
        ),
      ),
    ],
  );
}

class const _PopUpRow({
  required final String title,
  required final List<String> options,
  required final String value,
  required final ValueChanged<String> onChanged,
}) extends StatefulWidget {
  @override
  State<_PopUpRow> createState() => _PopUpRowState();
}

class _PopUpRowState() extends State<_PopUpRow> {
  final _menu = GlassMenuController();

  @override
  Widget build(BuildContext context) => GlassListRow(
    title: Text(widget.title),
    detail: GlassMenuAnchor(
      controller: _menu,
      semanticLabel: widget.title,
      menuChildren: [
        GlassMenuSection(
          singleSelection: true,
          children: [
            for (final option in widget.options)
              GlassMenuItem(
                title: option,
                state: _on(option == widget.value),
                onPressed: () => widget.onChanged(option),
              ),
          ],
        ),
      ],
      builder: (context, controller, child) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(widget.value)),
          const SizedBox(width: 4),
          Icon(
            CupertinoIcons.chevron_up_chevron_down,
            size: 15,
            color: DefaultTextStyle.of(context).style.color,
          ),
        ],
      ),
    ),
    onPressed: _menu.open,
  );
}
