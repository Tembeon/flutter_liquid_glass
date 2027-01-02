// Menus under everything at once: fingers, the mouse, the keys, a screen
// reader and the app's own code, chosen at random, over entries, styles,
// directions and windows that change while a menu opens, stands, scrolls and
// closes. No frame throws, a host shows one menu, and what is left at rest is
// what a fresh menu shows, over controls that are whole again.
//
// A failure names its seed and lists the steps. To run more of them:
// --dart-define=MENU_SEEDS=200, from another seed with FROM.

import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_motion.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_layer_scope.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/walk_from.dart';

const _seeds = int.fromEnvironment('MENU_SEEDS', defaultValue: 6);
const _steps = int.fromEnvironment('MENU_STEPS', defaultValue: 40);

/// What the page builds from, changed step by step.
class _Page(final math.Random random) extends ChangeNotifier {
  this {
    entries = [for (var i = 0; i < 4; i++) _list(0)];
  }

  late List<List<GlassMenuEntry>> entries;
  final controllers = [for (var i = 0; i < 3; i++) GlassMenuController()];
  final states = [for (var i = 0; i < 4; i++) FocusNode(debugLabel: 'a$i')];
  final loads = <Completer<List<GlassMenuEntry>>>[];
  final scroll = ScrollController();
  bool shares = false;
  bool enabled = true;
  bool gone = false;
  TextDirection direction = TextDirection.ltr;
  double text = 1;
  int style = 0;
  int value = 0;

  void change(VoidCallback set) {
    set();
    notifyListeners();
  }

  int _named = 0;

  List<GlassMenuEntry> _list(int depth) {
    final count = switch (random.nextInt(10)) {
      0 => 0,
      1 => 14 + random.nextInt(14),
      _ => 1 + random.nextInt(6),
    };
    return [for (var i = 0; i < count; i++) entry(depth)];
  }

  GlassMenuEntry entry(int depth) {
    final title = '${'abcdefg'[random.nextInt(7)]}${_named++}';
    switch (random.nextInt(depth > 2 ? 9 : 13)) {
      case 0:
        return GlassMenuItem(title: title, enabled: false);
      case 1:
        return GlassMenuItem(
          title: title,
          keepsMenuOpen: true,
          state: GlassMenuItemState.values[random.nextInt(3)],
          onPressed: () => change(() => value++),
        );
      case 2:
        return GlassMenuItem(title: title, hidden: random.nextBool());
      case 3:
        return const GlassMenuDivider();
      case 4:
        final height = 20 + 10.0 * random.nextInt(5);
        return GlassMenuWidget(
          id: title,
          builder: (_) => SizedBox(height: height, child: Text(title)),
        );
      case 5:
        final load = Completer<List<GlassMenuEntry>>();
        loads.add(load);
        return GlassMenuDeferred(
          () => load.future,
          id: title,
          cache: random.nextBool(),
        );
      case 9 || 10:
        return GlassSubmenu(
          title: title,
          enabled: random.nextInt(5) > 0,
          subtitle: random.nextInt(4) == 0 ? 'under $title' : null,
          children: _list(depth + 1),
        );
      case 11:
        return GlassMenuSection(
          title: random.nextBool() ? title : null,
          elementSize: GlassMenuElementSize.values[random.nextInt(3)],
          palette: random.nextInt(4) == 0,
          children: _list(depth + 2),
        );
      case 12:
        return GlassPopUpItem<int>(value: random.nextInt(4), title: title);
      default:
        return GlassMenuItem(
          title: title,
          subtitle: random.nextInt(5) == 0 ? 'and $title' : null,
          onPressed: () {},
        );
    }
  }

  // The rows of one menu added to, taken from, turned round or swapped.
  void mutate() => change(() {
    final at = random.nextInt(entries.length);
    entries = List.of(entries);
    entries[at] = _mutated(entries[at], 0);
  });

  List<GlassMenuEntry> _mutated(List<GlassMenuEntry> from, int depth) {
    final list = List.of(from);
    if (list.isEmpty) return _list(depth);
    final i = random.nextInt(list.length);
    switch (random.nextInt(7)) {
      case 0:
        list.insert(i, entry(depth));
      case 1:
        list.removeAt(i);
      case 2:
        list.shuffle(random);
      case 3:
        return _list(depth);
      case 4:
        list[i] = entry(depth);
      default:
        list[i] = switch (list[i]) {
          GlassSubmenu(:final title, :final children) => GlassSubmenu(
            title: title,
            enabled: random.nextInt(6) > 0,
            children: _mutated(children, depth + 1),
          ),
          GlassMenuItem(:final title) => GlassMenuItem(
            title: title,
            enabled: random.nextBool(),
          ),
          _ => entry(depth),
        };
    }
    return list;
  }

  // The rows of a menu of actions, which holds no options.
  List<GlassMenuEntry> plain(List<GlassMenuEntry> entries) => [
    for (final entry in entries)
      ...switch (entry) {
        GlassPopUpItem() => const <GlassMenuEntry>[],
        GlassMenuSection() => [
          GlassMenuSection(
            title: entry.title,
            elementSize: entry.elementSize,
            palette: entry.palette,
            children: plain(entry.children),
          ),
        ],
        GlassSubmenu() => [
          GlassSubmenu(
            title: entry.title,
            subtitle: entry.subtitle,
            enabled: entry.enabled,
            children: plain(entry.children),
          ),
        ],
        _ => [entry],
      },
  ];

  @override
  void dispose() {
    for (final node in states) {
      node.dispose();
    }
    scroll.dispose();
    super.dispose();
  }
}

const _styles = [
  null,
  GlassMenuStyle(metrics: GlassMenuMetrics(rowHeight: 50)),
  GlassMenuStyle(metrics: GlassMenuMetrics(width: 220, cornerRadius: 0)),
  GlassMenuStyle(
    motion: GlassMenuMotionStyle(
      open: Spring.response(0.4),
      holdDelay: Duration(milliseconds: 300),
    ),
  ),
];

Widget _app(
  _Page page,
  GlobalKey<NavigatorState> navigator, {
  required bool inSheet,
}) => ListenableBuilder(
  listenable: page,
  builder: (context, _) => GlassTestApp(
    navigatorKey: navigator,
    textDirection: page.direction,
    home: GlassPageScaffold(
      child: inSheet
          ? const SizedBox.expand()
          : ListenableBuilder(
              listenable: page,
              builder: (context, _) => _body(page),
            ),
    ),
  ),
);

const _held = SizedBox(
  width: 140,
  height: 70,
  child: ColoredBox(color: Color(0xFF3478F6)),
);

Widget _body(_Page page) {
  final style = _styles[page.style];
  GlassMenuController of(int i) => page.controllers[page.shares ? 0 : i];
  Widget button(BuildContext _, GlassMenuController controller, Widget? _) =>
      GlassButton(
        onPressed: controller.open,
        focusNode: page.states[0],
        child: const Text('Menu'),
      );
  return ListView(
    controller: page.scroll,
    children: [
      const SizedBox(height: 60),
      Center(
        key: const ValueKey('a0'),
        child: page.gone
            ? const SizedBox(height: 44)
            : GlassMenuAnchor(
                controller: of(0),
                enabled: page.enabled,
                style: style,
                selection: GlassMenuSelection(value: page.value % 4),
                menuChildren: page.entries[0],
                builder: button,
              ),
      ),
      const SizedBox(height: 40),
      Align(
        key: const ValueKey('a1'),
        alignment: AlignmentDirectional.centerStart,
        child: GlassTooltip(
          message: 'tip',
          child: GlassPopUpButton<int>(
            controller: of(1),
            value: page.value % 4,
            style: GlassPopUpButtonStyle(menuStyle: style),
            focusNode: page.states[1],
            menuChildren: page.entries[1],
            onChanged: page.enabled
                ? (value) => page.change(() => page.value = value)
                : null,
          ),
        ),
      ),
      const SizedBox(height: 120),
      Align(
        key: const ValueKey('a2'),
        alignment: AlignmentDirectional.centerEnd,
        child: GlassContextMenu(
          controller: of(2),
          enabled: page.enabled,
          style: style,
          focusNode: page.states[2],
          menuChildren: page.plain(page.entries[2]),
          child: _held,
        ),
      ),
      const SizedBox(height: 80),
      Center(
        key: const ValueKey('a3'),
        child: GlassContextMenu(
          focusNode: page.states[3],
          menuChildren: page.plain(page.entries[3]),
          previewBuilder: (_) => const SizedBox(
            width: 220,
            height: 160,
            child: ColoredBox(color: Color(0xFF34C759)),
          ),
          child: _held,
        ),
      ),
      const SizedBox(height: 900),
    ],
  );
}

final _layers = find.byElementPredicate(
  (element) => element is StatefulElement && element.state is MenuLayerScope,
  skipOffstage: false,
);

final _hosts = find.byWidgetPredicate(
  (widget) => widget is GlassMenuAnchor || widget is GlassContextMenu,
  skipOffstage: false,
);

List<MenuLayerScope> _open(WidgetTester tester) => [
  for (final element in _layers.evaluate())
    (element as StatefulElement).state as MenuLayerScope,
];

class _Probe(final WidgetTester tester, final int seed) {
  late final random = math.Random(seed);
  late final page = _Page(random);
  final navigator = GlobalKey<NavigatorState>();
  final log = <String>[];
  TestGesture? finger;
  late final TestGesture mouse;
  Offset at = Offset.zero;
  Route<void>? _pushed;

  Never _fail(String what) => fail(
    'seed $seed: $what\n  ${log.join('\n  ')}\n'
    '${_open(tester).map(_told).join('\n')}',
  );

  static String _told(MenuLayerScope layer) {
    final motion = layer.motion;
    final rows = [
      for (final card in motion.cards)
        [for (final element in card.layout.elements) element.kind.name],
    ];
    return 'menu: ${motion.isOpen ? 'open' : 'closed'} at '
        '${motion.progress}, card ${motion.topCard} of '
        '${motion.cards.length}, settled ${motion.isSettled}, highlight '
        '${motion.highlighted} on ${motion.highlightedCard}, rows $rows';
  }

  Future<void> run() async {
    GlassTestWindows.iPhone.apply(tester);
    final inSheet = random.nextInt(3) == 0;
    await tester.pumpWidget(_app(page, navigator, inSheet: inSheet));
    if (inSheet) {
      log.add('in a sheet');
      unawaited(
        showGlassSheet<void>(
          context: navigator.currentContext!,
          detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
          builder: (_) => ListenableBuilder(
            listenable: page,
            builder: (context, _) => _body(page),
          ),
        ),
      );
      await _frames(40);
    }
    mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(5, 5));
    await _frames(2);
    for (var i = 0; i < _steps; i++) {
      await _step();
      await _frames(const [0, 1, 1, 2, 5, 12, 40][random.nextInt(7)]);
    }
    await _rest();
  }

  Future<void> _frames(int count) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(glassPumpStep);
      _check();
    }
  }

  void _check() {
    if (tester.takeException() case final error?) {
      _fail('$error'.split('\n').take(8).join('\n'));
    }
    final hosts = <Element>{};
    for (final layer in _open(tester)) {
      if (_hostOf(layer) case final host? when !hosts.add(host)) {
        _fail('two menus of one host');
      }
      final motion = layer.motion;
      final top = motion.topCard;
      final lit = motion.highlighted;
      if (lit != null &&
          lit >= motion.cards[motion.highlightedCard].layout.targets.length) {
        _fail('a highlight on no row');
      }
      if (motion.isOpen && layer.built.top != top) _fail('a card not built');
    }
  }

  // What [layer] is the menu of, null for one that fades where its host has
  // left the tree.
  static Element? _hostOf(MenuLayerScope layer) {
    Element? host;
    layer.context.visitAncestorElements((element) {
      if (element.widget is GlassMenuAnchor ||
          element.widget is GlassContextMenu) {
        host = element;
      }
      return host == null;
    });
    return host;
  }

  Offset _somewhere() {
    final open = [
      for (final layer in _open(tester))
        if (layer.motion.isOpen) layer.motion,
    ];
    if (open.isNotEmpty && random.nextInt(5) > 0) {
      final motion = open[random.nextInt(open.length)];
      final targets = motion.cards[motion.topCard].layout.targets.length;
      if (targets > 0) {
        final rect = motion.targetRect(random.nextInt(targets));
        if (rect != null) return rect.center;
      }
      final rect = motion.menuRect;
      return rect.topLeft +
          Offset(
            rect.width * random.nextDouble(),
            rect.height * random.nextDouble(),
          );
    }
    final hosts = _hosts.evaluate().toList();
    if (hosts.isNotEmpty && random.nextInt(4) > 0) {
      final box =
          hosts[random.nextInt(hosts.length)].renderObject! as RenderBox;
      return box.localToGlobal(box.size.center(Offset.zero));
    }
    return Offset(
      random.nextDouble() * tester.view.physicalSize.width / 3,
      random.nextDouble() * tester.view.physicalSize.height / 3,
    );
  }

  Offset _onScreen(Offset at) {
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    return Offset(
      at.dx.clamp(1, size.width - 1),
      at.dy.clamp(1, size.height - 1),
    );
  }

  Future<void> _step() async {
    switch (random.nextInt(31)) {
      case 0 || 1 || 2 || 3 || 4:
        final to = _onScreen(_somewhere());
        log.add('tap $to');
        if (finger != null) return;
        final touch = await tester.startGesture(to);
        await _frames(random.nextInt(6));
        await touch.up();
      case 5 || 6:
        if (finger != null) return;
        at = _onScreen(_somewhere());
        log.add('down $at');
        finger = await tester.startGesture(at);
      case 7 || 8 || 9:
        final down = finger;
        if (down == null) return;
        final to = _onScreen(_somewhere());
        log.add('move $to');
        final steps = 1 + random.nextInt(6);
        for (var i = 1; i <= steps; i++) {
          await down.moveTo(Offset.lerp(at, to, i / steps)!);
          await _frames(1);
        }
        at = to;
      case 10 || 11:
        final down = finger;
        finger = null;
        if (down == null) return;
        final cancels = random.nextInt(6) == 0;
        log.add(cancels ? 'cancel' : 'up');
        await (cancels ? down.cancel() : down.up());
      case 12 || 13:
        final to = _onScreen(_somewhere());
        log.add('hover $to');
        await mouse.moveTo(to);
      case 14:
        final to = _onScreen(_somewhere());
        log.add('click $to');
        await mouse.moveTo(to);
        await mouse.down(to);
        await _frames(random.nextInt(3));
        await mouse.up();
      case 15:
        final to = _onScreen(_somewhere());
        log.add('right click $to');
        final click = await tester.startGesture(
          to,
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryButton,
        );
        await _frames(random.nextInt(30));
        await click.up();
      case 16:
        final to = _onScreen(_somewhere());
        final by = Offset(0, random.nextInt(600) - 300);
        log.add('wheel $to $by');
        final wheel = TestPointer(77, PointerDeviceKind.mouse)..hover(to);
        await tester.sendEventToBinding(wheel.scroll(by));
      case 17 || 18 || 19 || 20:
        const keys = [
          LogicalKeyboardKey.tab,
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.arrowUp,
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.arrowLeft,
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.space,
          LogicalKeyboardKey.escape,
          LogicalKeyboardKey.home,
          LogicalKeyboardKey.end,
          LogicalKeyboardKey.keyA,
          LogicalKeyboardKey.keyC,
          LogicalKeyboardKey.contextMenu,
        ];
        for (var i = random.nextInt(4); i >= 0; i--) {
          final key = keys[random.nextInt(keys.length)];
          log.add('key ${key.keyLabel}');
          await tester.sendKeyEvent(key);
          await _frames(random.nextInt(2));
        }
      case 21 || 22:
        _speak();
      case 23:
        final i = random.nextInt(3);
        final open = random.nextInt(3) > 0;
        log.add('controller $i ${open ? 'opens' : 'closes'}');
        final controller = page.controllers[i];
        open ? controller.open() : controller.close();
      case 24 || 25 || 26:
        log.add('mutate');
        page.mutate();
      case 27:
        if (page.loads.isEmpty) return;
        final load = page.loads.removeAt(random.nextInt(page.loads.length));
        log.add('loaded');
        load.complete([
          for (var i = random.nextInt(4); i > 0; i--) page.entry(3),
        ]);
      case 28:
        _set();
      case 29:
        final to = random.nextDouble() * 120;
        log.add('scroll to $to');
        if (page.scroll.hasClients) page.scroll.jumpTo(to);
      case 30:
        log.add(_pushed == null ? 'push' : 'pop');
        _pushed == null ? _push() : _pop();
    }
  }

  void _push() {
    final route = _pushed = GlassPageRoute<void>(
      builder: (_) => const GlassPageScaffold(child: SizedBox()),
    );
    unawaited(
      navigator.currentState!.push(route).whenComplete(() => _pushed = null),
    );
  }

  void _pop() {
    if (_pushed?.isCurrent ?? false) navigator.currentState!.pop();
  }

  // An action of a screen reader on a node that offers it.
  void _speak() {
    final offers = <(SemanticsNode, SemanticsAction)>[];
    for (final node in find.semantics.byPredicate((_) => true).evaluate()) {
      final data = node.getSemanticsData();
      for (final action in [
        SemanticsAction.tap,
        SemanticsAction.longPress,
        SemanticsAction.dismiss,
        SemanticsAction.focus,
        // Flutter's own lists take no scroll while a finger drags them.
        if (finger == null) ...[
          SemanticsAction.scrollUp,
          SemanticsAction.scrollDown,
        ],
      ]) {
        if (data.hasAction(action)) offers.add((node, action));
      }
    }
    if (offers.isEmpty) return;
    final (node, action) = offers[random.nextInt(offers.length)];
    log.add('reader ${action.name} on "${node.label}"');
    node.owner!.performAction(node.id, action);
  }

  void _set() {
    switch (random.nextInt(8)) {
      case 0:
        log.add('shares');
        page.change(() => page.shares = !page.shares);
      case 1:
        log.add('enabled');
        page.change(() => page.enabled = !page.enabled);
      case 2:
        log.add('gone');
        page.change(() => page.gone = !page.gone);
      case 3 || 4:
        log.add('direction');
        page.change(
          () => page.direction = page.direction == TextDirection.ltr
              ? TextDirection.rtl
              : TextDirection.ltr,
        );
      case 5:
        final text = const [1.0, 1.2, 1.4, 2.0][random.nextInt(4)];
        log.add('text $text');
        tester.platformDispatcher.textScaleFactorTestValue = text;
      case 6:
        final style = random.nextInt(_styles.length);
        log.add('style $style');
        page.change(() => page.style = style);
      case 7:
        final width = const [402.0, 440.0, 700.0][random.nextInt(3)];
        log.add('window $width');
        tester.view.physicalSize = Size(width, 874) * 3;
    }
  }

  // Lifts what is down, lets everything load and settle, and holds what is
  // left to what a fresh menu shows.
  Future<void> _rest() async {
    log.add('rest');
    await finger?.up();
    await mouse.moveTo(const Offset(3, 3));
    _pop();
    for (var i = 0; i < 4 && page.loads.isNotEmpty; i++) {
      final loads = List.of(page.loads);
      page.loads.clear();
      for (final load in loads) {
        load.complete(const []);
      }
      await _frames(2);
    }
    await _settle();
    _open(tester).forEach(_checkRows);
    final left = {
      for (final element in _hosts.evaluate())
        // One with a card over it stands taller than a fresh one.
        if (_openOf(element) case final motion?)
          if (motion.cards.length == 1) element: _drawn(motion),
    };
    log.add('closes');
    await _closeAll();
    _checkControls();
    for (final MapEntry(key: host, value: stood) in left.entries) {
      if (!host.mounted) continue;
      final controller = switch (host.widget) {
        GlassMenuAnchor(:final controller) => controller,
        GlassContextMenu(:final controller) => controller,
        _ => null,
      };
      if (controller == null) continue;
      log.add('fresh');
      controller.open();
      await _settle();
      // The page may have scrolled under the menu that stood, and a menu that
      // opens the other way turns its rows round.
      if (_openOf(host) case final motion?
          when motion.opensDown == stood.down) {
        final fresh = _drawn(motion);
        if ('$fresh' != '$stood') {
          _fail('stood at\n$stood\na fresh one\n$fresh');
        }
      }
      await _closeAll();
    }
    await _checkFocus();
  }

  // The focus goes back to the control its menu was opened from.
  Future<void> _checkFocus() async {
    log.add('focus');
    for (final (i, node) in page.states.take(3).indexed) {
      // One whose row the list has let go keeps its context, and takes a focus
      // it is asked for now as the list builds the row again.
      final stands = node.parent != null && node.canRequestFocus;
      if (!stands || page.shares) continue;
      node.requestFocus();
      await _frames(1);
      if (!node.hasFocus) continue;
      page.controllers[i].open();
      await _frames(1 + random.nextInt(30));
      if (_open(tester).isEmpty) continue;
      if (node.hasPrimaryFocus) _fail('a menu that takes no focus');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await _frames(random.nextInt(3));
      await _closeAll();
      if (!node.hasPrimaryFocus) {
        _fail('$i lost the focus to ${FocusManager.instance.primaryFocus}');
      }
    }
  }

  Future<void> _closeAll() async {
    for (final controller in page.controllers) {
      controller.close();
    }
    await _settle();
    // The last anchor has no controller.
    for (var i = 0; i < 5 && _open(tester).isNotEmpty; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _settle();
    }
    if (_open(tester).isNotEmpty) _fail('a menu that does not close');
  }

  // Each row of the top card shows where a finger hits it.
  void _checkRows(MenuLayerScope layer) {
    final motion = layer.motion;
    if (!motion.isOpen) return;
    final layout = motion.cards[motion.topCard].layout;
    for (final (i, target) in layout.targets.indexed) {
      final title = switch (target.entry) {
        GlassMenuItem(:final title) || GlassSubmenu(:final title) => title,
        _ => null,
      };
      final row = layout.elements[target.element].kind == MenuPlacedKind.row;
      if (!row || title == null) continue;
      final drawn = find
          .descendant(
            of: find.byElementPredicate((e) => identical(e, layer.context)),
            matching: find.text(title),
          )
          .evaluate();
      if (drawn.isEmpty) continue;
      final box = drawn.last.renderObject! as RenderBox;
      final at = box.localToGlobal(box.size.center(Offset.zero));
      final hit = motion.targetRect(i)!;
      if (!hit.contains(at)) _fail('$title drawn at $at, hit at $hit');
    }
  }

  // The controls stand whole again: shown, and at their own size.
  void _checkControls() {
    for (final element in find.byType(MotionSourceBox).evaluate()) {
      if ((element.widget as MotionSourceBox).source.isHidden) {
        _fail('a source left hidden');
      }
    }
    for (final host in _hosts.evaluate()) {
      final box = host.renderObject! as RenderBox;
      RenderBox? inner;
      void visit(Element element) {
        if (inner != null) return;
        if (element.widget is GlassButton || identical(element.widget, _held)) {
          inner = element.renderObject! as RenderBox;
          return;
        }
        element.visitChildren(visit);
      }

      host.visitChildren(visit);
      final scale = inner!.getTransformTo(box).entry(0, 0).abs();
      if ((scale - 1).abs() > 0.005) _fail('a control left at $scale');
    }
  }

  // The open menu of the anchor at [host], or null.
  MenuMotion? _openOf(Element host) {
    for (final layer in _open(tester)) {
      if (layer.motion.isOpen && identical(_hostOf(layer), host)) {
        return layer.motion;
      }
    }
    return null;
  }

  // Where the menu and each of its rows stand, from the menu's corner.
  ({bool down, (int, int) size, int visible, List<Object> rows}) _drawn(
    MenuMotion motion,
  ) => (
    down: motion.opensDown,
    size: _near(motion.menuRect.size.bottomRight(Offset.zero)),
    visible: motion.visibleRootHeight.round(),
    rows: [
      for (final element in motion.layout.elements)
        (
          element.kind.name,
          _near(element.rect.topLeft),
          _near(element.rect.bottomRight),
          element.titleStart,
        ),
    ],
  );

  static (int, int) _near(Offset at) => (at.dx.round(), at.dy.round());

  Future<void> _settle() async {
    try {
      await tester.settleMotion();
    } on Object catch (error) {
      _fail('never rests: $error');
    }
    _check();
  }

  void dispose() {
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
  }
}

void main() {
  for (var seed = walkFrom; seed < walkFrom + _seeds; seed++) {
    testWidgets('menus under random hands, seed $seed', (tester) async {
      final probe = _Probe(tester, seed);
      addTearDown(probe.dispose);
      await probe.run();
      await tester.pumpWidget(const SizedBox());
      probe.page.dispose();
      expect(tester.takeException(), isNull);
    });
  }
}
