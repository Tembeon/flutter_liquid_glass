import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/components/bench.dart';
import 'package:apple_liquid_glass_example/components/mini_window.dart';
import 'package:apple_liquid_glass_example/widgets.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

/// The sidebar of a tab scaffold on the bench, in the window of a small iPad:
/// groups that collapse and rows that open menus.
class const TabSidebarPage({super.key}) extends StatefulWidget {
  @override
  State<TabSidebarPage> createState() => _TabSidebarPageState();
}

enum _Level(@override final String title, @override final String note)
    implements BenchLevel {
  ios('iOS', 'The sidebar of a GlassTabScaffold, as it ships.'),
  style(
    'Style',
    'GlassTabSidebarStyle: the pill of the selected row, the text of a '
        "group's header and the space above it.",
  ),
  parts(
    'Parts',
    'sidebarRowBuilder: headers of your own, which turn a leaf as their '
        'group collapses.',
  ),
}

class _TabSidebarPageState() extends State<TabSidebarPage> {
  var _menus = true;
  var _collapsible = true;
  var _rail = false;

  void _reset() => setState(() {
    _menus = true;
    _collapsible = true;
    _rail = false;
  });

  Widget _plants(_Level level) => _Plants(
    level: level,
    menus: _menus,
    collapsible: _collapsible,
    rail: _rail,
  );

  @override
  Widget build(BuildContext context) => BenchPage<_Level>(
    name: 'GlassTabSidebar',
    summary:
        'The tabs of an app in a wide window: in groups under headers that '
        'collapse, each row with a menu.',
    ground: BenchGround.bloom,
    stageHeight: 292,
    flush: true,
    onReset: _reset,
    levels: _Level.values,
    preview: (context, level) => SizedBox(
      width: 72,
      height: 48,
      child: CustomPaint(
        painter: _RowsPicture(
          level,
          GlassDynamicColor.resolve(GlassColors.secondaryLabel, context),
        ),
      ),
    ),
    builder: (context, level) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: MiniWindow(
        size: const Size(800, 580),
        regularWidth: true,
        home: (context) => _plants(level),
      ),
    ),
    knobs: [
      BenchToggle(
        'Menus',
        icon: CupertinoIcons.ellipsis_circle,
        semanticLabel: 'A menu on every row',
        value: _menus,
        onChanged: (on) => setState(() => _menus = on),
      ),
      BenchToggle(
        'Collapsible',
        icon: CupertinoIcons.chevron_down,
        semanticLabel: 'Headers collapse their groups',
        value: _collapsible,
        onChanged: (on) => setState(() => _collapsible = on),
      ),
      BenchToggle(
        'Rail',
        icon: CupertinoIcons.sidebar_left,
        semanticLabel: 'Folded into a rail',
        value: _rail,
        onChanged: (on) => setState(() => _rail = on),
      ),
    ],
    notes: const [
      BenchNote(
        'Hold a row',
        'It lifts out of the sidebar over its menu. A right click opens the '
            'menu at the pointer, Shift+F10 on the focused row.',
        icon: CupertinoIcons.hand_draw,
      ),
      BenchNote(
        'A bar knows no groups',
        'In a window too narrow for a sidebar the same tabs stand in a bar, '
            'in the order they are listed, but for those with sidebarOnly.',
        icon: CupertinoIcons.rectangle_dock,
      ),
    ],
    uses: [
      BenchUse(
        'On the whole screen',
        'The same app in the window you hold. Drag the edge of its sidebar '
            'to fold it into a rail.',
        child: Align(
          alignment: Alignment.centerLeft,
          child: Builder(
            builder: (context) => GlassButton.prominent(
              onPressed: () => unawaited(
                Navigator.of(context, rootNavigator: true).push(
                  GlassPageRoute<void>(
                    builder: (_) => _plants(BenchPage.levelOf<_Level>(context)),
                  ),
                ),
              ),
              child: const Text('Open the plants'),
            ),
          ),
        ),
      ),
    ],
  );
}

const _green = GlassDynamicColor.withBrightness(
  color: Color(0xFF1F8A4C),
  darkColor: Color(0xFF46C27C),
);

const _icons = {
  'Kitchen': CupertinoIcons.flame,
  'Bedroom': CupertinoIcons.bed_double,
  'Thirsty': CupertinoIcons.drop,
  'New leaves': CupertinoIcons.sparkles,
};

const _groups = {
  'Rooms': ['Kitchen', 'Bedroom'],
  'Care': ['Thirsty', 'New leaves'],
};

/// An app of plants whose sidebar stands its rooms and its chores in groups.
class const _Plants({
  required final _Level level,
  required final bool menus,
  required final bool collapsible,
  required final bool rail,
}) extends StatefulWidget {
  @override
  State<_Plants> createState() => _PlantsState();
}

class _PlantsState() extends State<_Plants> {
  late final _tabs = GlassTabController()..showsSidebarAsRail = widget.rail;
  Map<String, List<String>> _places = _groups;

  @override
  void didUpdateWidget(_Plants oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rail != widget.rail) _tabs.showsSidebarAsRail = widget.rail;
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _set(String group, List<String> places) => withSpring(
    Spring.smooth,
    () => setState(() => _places = {..._places, group: places}),
  );

  List<GlassMenuEntry> _menuOf(String group, String place) => [
    GlassMenuItem(
      title: 'Move to the Top',
      icon: const Icon(CupertinoIcons.arrow_up),
      enabled: place != _places[group]!.first,
      onPressed: () => _set(group, [
        place,
        for (final other in _places[group]!)
          if (other != place) other,
      ]),
    ),
    GlassMenuItem(
      title: 'Remove',
      icon: const Icon(CupertinoIcons.trash),
      destructive: true,
      enabled: _places[group]!.length > 1,
      onPressed: () => _set(group, [
        for (final other in _places[group]!)
          if (other != place) other,
      ]),
    ),
  ];

  List<GlassMenuEntry> _menuOfGroup(String group) => [
    GlassMenuItem(
      title: 'Bring Back All',
      icon: const Icon(CupertinoIcons.arrow_counterclockwise),
      enabled: _places[group]!.length < _groups[group]!.length,
      onPressed: () => _set(group, _groups[group]!),
    ),
    GlassMenuItem(
      title: 'Collapse All Groups',
      icon: const Icon(CupertinoIcons.chevron_up),
      enabled:
          widget.collapsible && _tabs.collapsedGroups.length < _groups.length,
      onPressed: () => _tabs.collapsedGroups = _groups.keys.toSet(),
    ),
  ];

  GlassTab _tab(
    String title,
    IconData icon, {
    GlassTabGroup? group,
    List<GlassMenuEntry> menu = const [],
  }) => GlassTab(
    id: title,
    icon: Icon(icon),
    label: Text(title),
    badge: title == 'Thirsty' ? const GlassBadge.count(3) : null,
    group: group,
    menuChildren: menu,
    builder: (context) => _PlantList(title),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _tabs,
    builder: (context, _) => GlassTabScaffold(
      controller: _tabs,
      layout: const GlassTabLayoutPolicy.desktop(),
      sidebarStyle: widget.level == _Level.style
          ? GlassTabSidebar.styleFrom(
              indicatorColor: _green,
              iconColor: _green,
              groupTextStyle: const TextStyle(
                color: _green,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
              groupSpacing: 18,
            )
          : null,
      sidebarRowBuilder: widget.level == _Level.parts
          ? (context, row) => row.group == null
                ? GlassTabSidebarRow(details: row)
                : _LeafHeader(row: row)
          : null,
      tabs: [
        _tab('Today', CupertinoIcons.sun_max),
        for (final MapEntry(key: name, value: places) in _places.entries)
          for (final place in places)
            _tab(
              place,
              _icons[place]!,
              group: GlassTabGroup(
                id: name,
                label: Text(name),
                collapsible: widget.collapsible,
                menuChildren: widget.menus ? _menuOfGroup(name) : const [],
              ),
              menu: widget.menus ? _menuOf(name, place) : const [],
            ),
      ],
    ),
  );
}

class const _PlantList(final String title) extends StatelessWidget {
  static const _plants = [
    'Monstera',
    'Jade plant',
    'Peace lily',
    'Boston fern',
    'Pothos',
    'Snake plant',
    'Calathea',
    'Aloe',
    'Hoya',
    'Begonia',
  ];

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: GlassNavigationBar(
      largeTitle: Text(title),
      previousPageTitle: 'Tab sidebar',
    ),
    child: ListView(
      children: [
        GlassListSection(
          children: [
            for (final plant in _plants)
              GlassListRow(
                leading: const SettingsIcon(
                  icon: CupertinoIcons.tree,
                  color: GlassColors.systemGreen,
                ),
                title: Text(plant),
                subtitle: Text(title),
              ),
          ],
        ),
      ],
    ),
  );
}

/// A header of the app's own: a leaf that lies down as its group collapses.
class const _LeafHeader({required final GlassTabSidebarRowDetails row})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final color = GlassDynamicColor.resolve(_green, context);
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          const SizedBox(width: 12),
          AnimatedRotation(
            turns: row.isCollapsed ? 0 : 0.25,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutBack,
            child: Icon(CupertinoIcons.leaf_arrow_circlepath, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Opacity(
              opacity: row.open,
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  color: color,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                child: row.destination.label,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class const _RowsPicture(final _Level level, final Color color)
    extends CustomPainter {
  static const _leaf = Color(0xFF1F8A4C);

  @override
  void paint(Canvas canvas, Size size) {
    final mark = level == _Level.ios ? color : _leaf;
    final line = Paint()..color = color.withValues(alpha: 0.7);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(9)),
      Paint()..color = color.withValues(alpha: 0.18),
    );
    for (final (top, header) in const [
      (7.0, true),
      (16.0, false),
      (26.0, true),
      (35.0, false),
    ]) {
      canvas.drawRect(
        Rect.fromLTWH(header ? 8 : 18, top, header ? 26 : 34, 4),
        header ? (Paint()..color = mark) : line,
      );
      if (!header) canvas.drawCircle(Offset(11, top + 2), 2.5, line);
    }
    final chevron = Paint()
      ..color = mark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final top in const [7.0, 26.0]) {
      if (level == _Level.parts) {
        canvas.drawCircle(Offset(62, top + 2), 3.5, Paint()..color = mark);
      } else {
        canvas.drawPath(
          Path()
            ..moveTo(58, top)
            ..lineTo(61.5, top + 3.5)
            ..lineTo(65, top),
          chevron,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RowsPicture oldDelegate) =>
      level != oldDelegate.level || color != oldDelegate.color;
}
