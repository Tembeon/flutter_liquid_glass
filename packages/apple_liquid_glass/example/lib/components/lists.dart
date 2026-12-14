import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/components/component_page.dart';
import 'package:apple_liquid_glass_example/widgets.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

enum _Accessory() {
  none,
  disclosure,
  checkmark,
  detail,
}

enum _Edit() {
  off,
  delete,
  insert,
  select,
}

class const ListPage({super.key}) extends StatefulWidget {
  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState() extends State<ListPage> {
  static const _more = ['Mist the fern', 'Turn the fig', 'Feed the lily'];

  var _accessory = _Accessory.disclosure;
  var _leading = true;
  var _subtitle = true;
  var _detail = false;
  var _headers = true;
  var _separators = true;
  var _layout = GlassListLayout.insetGrouped;
  var _edgeToEdge = false;
  var _roomy = false;
  final _tasks = ['Water the monstera', 'Repot the jade', 'Wipe the leaves'];
  var _next = 0;
  var _size = 1;
  var _edit = _Edit.off;
  var _tight = false;
  var _animation = GlassListRowAnimation.automatic;
  final _picked = GlassListSelectionController<Object>();
  var _open = false;

  void _change(VoidCallback change) =>
      withSpring(Spring.smooth, () => setState(change));

  @override
  void dispose() {
    _picked.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const add = #add;
    final ids = <Object>[..._tasks, add];
    return ComponentPage(
      name: 'GlassListSection',
      summary:
          'Grouped rows, as a settings page has them: a GlassListSection '
          'of GlassListRows that highlight under a press.',
      knobs: [
        ChoiceKnob<GlassListLayout>(
          'Layout',
          value: _layout,
          options: const {
            GlassListLayout.insetGrouped: 'Inset',
            GlassListLayout.grouped: 'Grouped',
            GlassListLayout.plain: 'Plain',
          },
          onChanged: (layout) => setState(() => _layout = layout),
        ),
        ChoiceKnob<_Accessory>(
          'Accessory',
          value: _accessory,
          options: const {
            _Accessory.none: 'None',
            _Accessory.disclosure: 'Chevron',
            _Accessory.checkmark: 'Check',
            _Accessory.detail: 'Info',
          },
          onChanged: (accessory) => setState(() => _accessory = accessory),
        ),
        ChoiceKnob<_Edit>(
          'Editing',
          value: _edit,
          options: const {
            _Edit.off: 'Off',
            _Edit.delete: 'Delete',
            _Edit.insert: 'Insert',
            _Edit.select: 'Select',
          },
          onChanged: (edit) => setState(() => _edit = edit),
        ),
        ToggleKnob(
          'Leading icon',
          value: _leading,
          onChanged: (on) => setState(() => _leading = on),
        ),
        ToggleKnob(
          'Subtitle',
          value: _subtitle,
          onChanged: (on) => setState(() => _subtitle = on),
        ),
        ToggleKnob(
          'Detail',
          value: _detail,
          onChanged: (on) => setState(() => _detail = on),
        ),
        ToggleKnob(
          'Header and footer',
          value: _headers,
          onChanged: (on) => setState(() => _headers = on),
        ),
        ToggleKnob(
          'Separators',
          value: _separators,
          onChanged: (on) => setState(() => _separators = on),
        ),
        ToggleKnob(
          'Separators edge to edge',
          value: _edgeToEdge,
          onChanged: (on) => setState(() => _edgeToEdge = on),
        ),
        ToggleKnob(
          'Roomy rows',
          value: _roomy,
          onChanged: (on) => setState(() => _roomy = on),
        ),
        ToggleKnob(
          'Tight sections',
          value: _tight,
          onChanged: (on) => setState(() => _tight = on),
        ),
        ChoiceKnob<GlassListRowAnimation>(
          'Row animation',
          value: _animation,
          options: const {
            GlassListRowAnimation.automatic: 'Auto',
            GlassListRowAnimation.fade: 'Fade',
            GlassListRowAnimation.left: 'Left',
            GlassListRowAnimation.middle: 'Middle',
          },
          onChanged: (animation) => setState(() => _animation = animation),
        ),
      ],
      ideas: [
        Idea(
          'The rows the knobs make',
          'Every row here is one GlassListRow with the parts turned on '
              'above. In editing a GlassListEditing above the section '
              'gives each row its minus, plus or selection ring. Hold a row '
              'for a GlassListContextMenu: over the whole selection when '
              'the row is selected in editing.',
          flush: true,
          child: _menus(
            GlassListSection(
              layout: _layout,
              showsSeparators: _separators,
              style: GlassListStyle(
                separatorIndent: _edgeToEdge ? 0 : null,
                separatorEndIndent: _edgeToEdge ? 0 : null,
                contentPadding: _roomy
                    ? const EdgeInsetsDirectional.fromSTEB(24, 22, 24, 22)
                    : null,
                sectionMargin: _tight ? 8 : null,
                sectionSpacing: _tight ? 12 : null,
              ),
              header: _headers ? const Text('Living room') : null,
              footer: _headers
                  ? const Text('Three plants by the east window.')
                  : null,
              children: [
                for (final (name, kind, icon) in const [
                  ('Monstera', 'Every 7 days', CupertinoIcons.tree),
                  ('Jade plant', 'Every 14 days', CupertinoIcons.circle_fill),
                  ('Peace lily', 'Every 5 days', CupertinoIcons.drop_fill),
                ])
                  GlassListRow(
                    leading: _leading
                        ? SettingsIcon(
                            icon: icon,
                            color: GlassColors.systemGreen,
                          )
                        : null,
                    title: Text(name),
                    subtitle: _subtitle ? Text(kind) : null,
                    detail: _detail ? const Text('Today') : null,
                    accessories: [
                      ...switch (_accessory) {
                        _Accessory.none => const <GlassListAccessory>[],
                        _Accessory.disclosure => const [
                          GlassListAccessory.disclosureIndicator(),
                        ],
                        _Accessory.checkmark => const [
                          GlassListAccessory.checkmark(),
                        ],
                        _Accessory.detail => [
                          GlassListAccessory.detail(onPressed: () {}),
                          const GlassListAccessory.disclosureIndicator(),
                        ],
                      },
                      if (_edit == _Edit.delete)
                        GlassListAccessory.delete(onPressed: () {}),
                      if (_edit == _Edit.insert)
                        GlassListAccessory.insert(onPressed: () {}),
                    ],
                    onPressed: () {},
                    id: name,
                  ),
              ],
            ),
          ),
        ),
        Idea(
          'Outline rows',
          'A row with GlassListAccessory.outlineDisclosure turns its chevron '
              'as it opens; its children stand 10 points in per '
              'indentationLevel.',
          flush: true,
          child: GlassListSection(
            children: [
              GlassListRow(
                title: const Text('Shelves'),
                header: true,
                accessories: [
                  GlassListAccessory.outlineDisclosure(
                    onPressed: () => _change(() => _open = !_open),
                  ),
                ],
                expanded: _open,
              ),
              if (_open) ...const [
                GlassListRow(title: Text('Top shelf'), indentationLevel: 1),
                GlassListRow(title: Text('Pothos'), indentationLevel: 2),
                GlassListRow(title: Text('Bottom shelf'), indentationLevel: 1),
              ],
            ],
          ),
        ),
        Idea(
          'Pick one',
          'A checkmark on the row last pressed.',
          flush: true,
          child: GlassListSection(
            children: [
              for (final (index, name) in const [
                'Small pot',
                'Medium pot',
                'Large pot',
              ].indexed)
                GlassListRow(
                  title: Text(name),
                  accessories: [
                    if (_size == index) const GlassListAccessory.checkmark(),
                  ],
                  onPressed: () => setState(() => _size = index),
                ),
            ],
          ),
        ),
        Idea(
          'An index of sections',
          "A GlassSectionIndex stands the sections' titles at the trailing "
              'edge: a touch jumps to the section it picks, and a slide '
              'jumps through every title it passes.',
          flush: true,
          child: GlassListSection(
            children: [
              GlassListRow(
                title: const Text('Plants from A to Z'),
                accessories: const [GlassListAccessory.disclosureIndicator()],
                onPressed: () => unawaited(
                  Navigator.of(context, rootNavigator: true).push(
                    GlassPageRoute<void>(
                      builder: (context) => const _PlantIndex(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Idea(
          'Rows that come and go',
          'A GlassSliverListSection with ids moves its rows on a spring '
              'as the list changes. GlassSwipeActions puts actions on both '
              "sides of a row; a full swipe takes the side's first. In "
              'editing a task deletes from its minus and moves by its grip '
              '(onReorderItem).',
          flush: true,
          child: SizedBox.shrink(),
        ),
      ],
      slivers: [
        _editing(
          GlassSliverListSection(
            ids: ids,
            itemCount: ids.length,
            rowAnimation: _animation,
            onReorderItem: (from, to) => setState(() {
              if (from >= _tasks.length) return;
              final task = _tasks.removeAt(from);
              _tasks.insert(math.min(to, _tasks.length), task);
            }),
            itemBuilder: (context, i) {
              final id = ids[i];
              if (id == add) {
                return GlassListRow(
                  leading: const SettingsIcon(
                    icon: CupertinoIcons.plus,
                    color: GlassColors.systemBlue,
                  ),
                  title: const Text('Add a task'),
                  accessories: const [GlassListAccessory.reorder(hidden: true)],
                  onPressed: () => _change(() {
                    final round = _next ~/ _more.length;
                    final name = _more[_next++ % _more.length];
                    _tasks.add(round == 0 ? name : '$name ${round + 1}');
                  }),
                );
              }
              final task = id as String;
              if (_edit != _Edit.off) {
                return GlassListRow(
                  title: Text(task),
                  id: task,
                  accessories: [
                    GlassListAccessory.delete(
                      onPressed: () => _change(() => _tasks.remove(task)),
                    ),
                  ],
                );
              }
              return GlassSwipeActions(
                trailing: [
                  GlassSwipeAction(
                    title: 'Done',
                    destructive: true,
                    onPressed: () => _change(() => _tasks.remove(task)),
                  ),
                ],
                leading: [
                  GlassSwipeAction(
                    title: 'First',
                    backgroundColor: GlassColors.systemBlue,
                    onPressed: () => _change(() {
                      _tasks
                        ..remove(task)
                        ..insert(0, task);
                    }),
                  ),
                ],
                child: GlassListRow(title: Text(task)),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _menus(Widget list) => GlassListContextMenu(
    menuBuilder: (context, values) => [
      GlassMenuItem(
        title: values.length == 1
            ? 'Water ${values.single}'
            : 'Water ${values.length} plants',
        icon: const Icon(CupertinoIcons.drop),
        onPressed: () {},
      ),
      GlassMenuItem(
        title: 'Move to the porch',
        icon: const Icon(CupertinoIcons.sun_max),
        onPressed: () {},
      ),
    ],
    child: _editing(list),
  );

  Widget _editing(Widget list) => GlassListEditing(
    editing: _edit != _Edit.off,
    selection: _edit == _Edit.select ? _picked : null,
    child: list,
  );
}

class const _PlantIndex() extends StatelessWidget {
  static const _plants = {
    'A': ['Aloe', 'Alocasia', 'Anthurium', 'Areca palm', 'Asparagus fern'],
    'B': ['Begonia', 'Bird of paradise', 'Boston fern', 'Bromeliad'],
    'C': ['Calathea', 'Cast iron plant', 'Chinese evergreen', 'Croton'],
    'D': ['Dieffenbachia', 'Dracaena', 'Dumb cane'],
    'F': ['Fiddle leaf fig', 'Fittonia', 'Foxtail fern'],
    'H': ['Haworthia', 'Heartleaf philodendron', 'Hoya'],
    'J': ['Jade', 'Japanese aralia'],
    'K': ['Kalanchoe', 'Kentia palm'],
    'M': ['Maidenhair fern', 'Monstera', 'Money tree'],
    'P': ['Peace lily', 'Peperomia', 'Philodendron', 'Pothos', 'Prayer plant'],
    'R': ['Rattlesnake plant', 'Rubber plant'],
    'S': ['Snake plant', 'Spider plant', 'String of pearls', 'Swiss cheese'],
    'U': ['Umbrella tree'],
    'Z': ['Zebra plant', 'ZZ plant'],
  };

  @override
  Widget build(BuildContext context) {
    final letters = _plants.keys.toList();
    return GlassPageScaffold(
      navigationBar: const GlassNavigationBar(title: Text('Plants')),
      child: GlassSectionIndex(
        titles: letters,
        child: GlassContentScroll(
          child: CustomScrollView(
            slivers: [
              for (final letter in letters)
                GlassSliverListSection(
                  layout: GlassListLayout.plain,
                  header: Text(letter),
                  itemCount: _plants[letter]!.length,
                  itemBuilder: (context, i) =>
                      GlassListRow(title: Text(_plants[letter]![i])),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
