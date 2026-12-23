import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Command(
  final String title,
  final IconData icon,
  final VoidCallback run, {
  final String keys = '',
}) {}

// #docregion open
/// Opens [commands] over the window, and runs the picked one once it is gone.
Future<void> showCommandPalette(
  BuildContext context,
  List<Command> commands,
) async {
  final picked = await showPresentation<Command>(
    context,
    PresentationRoute(
      presentation: Presentation<Command, PaletteMotion>(
        motion: (environment) => PaletteMotion(clock: environment.clock),
        dim: (motion) => 0.12 * motion.progress.clamp(0, 1),
        semanticsLabel: 'Commands',
        barrierLabel: 'Close',
        builder: (context, motion) => Palette(commands, motion),
      ),
    ),
  );
  picked?.run();
}

final class PaletteMotion({super.clock}) extends PresentedProgress {
  this
    : super(
        openAnimation: const Spring(duration: 0.35, bounce: 0.2),
        leaveAnimation: const Spring(duration: 0.2),
      );

  GlassFrame get frame => GlassFrame(
    shape: const LiquidRoundedSuperellipse(radius: 28),
    scaleX: traits.reduceMotion ? 1 : 0.94 + 0.06 * progress,
    scaleY: traits.reduceMotion ? 1 : 0.94 + 0.06 * progress,
    opacity: progress.clamp(0, 1),
  );
}
// #enddocregion open

class const Palette(
  final List<Command> commands,
  final PaletteMotion motion, {
  super.key,
}) extends StatefulWidget {
  @override
  State<Palette> createState() => _PaletteState();
}

class _PaletteState() extends State<Palette> {
  static const _shown = 7;

  late final _frame = widget.motion.select((motion) => motion.frame);
  final _scroll = ScrollController();
  final _marked = MotionValue<double>(0);
  late final _mark = MotionSelection(
    () => MotionPose(offsetFraction: Offset(0, _marked.value)),
  );
  late var _found = widget.commands;
  var _at = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  double get _row => MediaQuery.textScalerOf(context).scale(24) + 20;

  // #docregion search
  void _search(String text) {
    final words = text.toLowerCase().split(' ');
    setState(() {
      _found = [
        for (final command in widget.commands)
          if (words.every(command.title.toLowerCase().contains)) command,
      ];
    });
    _go(0, jumps: true);
  }
  // #enddocregion search

  // #docregion keys
  void _step(int by) {
    if (_found.isEmpty) return;
    _go((_at + by) % _found.length);
  }

  void _go(int at, {bool jumps = false}) {
    setState(() => _at = at);
    if (jumps) {
      _marked.target = at.toDouble();
    } else {
      withSpring(Spring.snappy, () => _marked.target = at.toDouble());
    }
    if (!_scroll.hasClients) return;
    final view = _scroll.position;
    _scroll.jumpTo(
      view.pixels.clamp(
        math.max(0, (at + 1) * _row - view.viewportDimension),
        at * _row,
      ),
    );
  }

  void _run(int at) {
    if (at >= _found.length) return;
    PresentationHandle.of(
      context,
    ).dismiss(DismissTrigger.programmatic, _found[at]);
  }
  // #enddocregion keys

  // #docregion build
  @override
  Widget build(BuildContext context) {
    final height = _row * math.min(math.max(_found.length, 1), _shown);
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 72, 16, 16),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: GlassSurface.live(
            frame: _frame,
            role: GlassRole.panel,
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                    _step(1),
                const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                    _step(-1),
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _field(),
                  Flexible(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      height: height,
                      child: _results(),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
  // #enddocregion build

  Widget _field() => Padding(
    padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
    child: Row(
      spacing: 12,
      children: [
        const Icon(CupertinoIcons.search, size: 22),
        Expanded(
          child: GlassTextField(
            autofocus: true,
            placeholder: 'What do you want to do?',
            semanticLabel: 'Search commands',
            autocorrect: false,
            textCapitalization: TextCapitalization.none,
            // The field keeps the focus, so a ring says nothing.
            style: GlassTextField.styleFrom(
              focusColor: const Color(0x00000000),
            ),
            onChanged: _search,
            onEditingComplete: () => _run(_at),
          ),
        ),
      ],
    ),
  );

  // #docregion results
  Widget _results() {
    if (_found.isEmpty) {
      return Semantics(
        container: true,
        liveRegion: true,
        child: const Center(child: Text('Nothing by that name')),
      );
    }
    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Stack(
        children: [
          MotionTransition(
            pose: _mark,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: GlassTheme.tintOf(context),
                shape: const RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.all(Radius.circular(18)),
                ),
              ),
              child: SizedBox(height: _row, width: double.infinity),
            ),
          ),
          Column(
            children: [
              for (final (i, command) in _found.indexed)
                CommandRow(
                  command,
                  key: ValueKey(command.title),
                  height: _row,
                  isMarked: i == _at,
                  onHover: () => _go(i),
                  onPressed: () => _run(i),
                ),
            ],
          ),
        ],
      ),
    );
  }
  // #enddocregion results
}

class const CommandRow(
  final Command command, {
  required final double height,
  required final bool isMarked,
  required final VoidCallback onHover,
  required final VoidCallback onPressed,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = GlassTheme.colorsOf(context);
    const white = Color(0xFFFFFFFF);
    final ink = isMarked ? white : colors.label;
    return Semantics(
      button: true,
      selected: isMarked,
      liveRegion: isMarked,
      child: MouseRegion(
        // Rows that move under a mouse at rest must not take the mark.
        onHover: (event) {
          if (event.delta != Offset.zero && !isMarked) onHover();
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                spacing: 14,
                children: [
                  Icon(command.icon, size: 20, color: ink),
                  Expanded(
                    child: Text(
                      command.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: ink),
                    ),
                  ),
                  if (command.keys.isNotEmpty)
                    ExcludeSemantics(
                      child: Text(
                        command.keys,
                        style: TextStyle(
                          color: isMarked ? white : colors.secondaryLabel,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class const Workspace({super.key}) extends StatelessWidget {
  // #docregion shortcut
  @override
  Widget build(BuildContext context) {
    void say(String what) => showGlassToast(
      context: context,
      builder: (context, toast) => GlassToast(title: Text(what)),
    );
    void open() => unawaited(
      showCommandPalette(context, [
        Command('New note', CupertinoIcons.square_pencil, keys: 'N', () {
          say('New note');
        }),
        Command('New folder', CupertinoIcons.folder_badge_plus, () {
          say('New folder');
        }),
        Command('Move note to folder', CupertinoIcons.folder, keys: 'M', () {
          say('Note moved');
        }),
        Command('Share note', CupertinoIcons.share, () => say('Shared')),
        Command('Lock note', CupertinoIcons.lock, keys: 'L', () {
          say('Note locked');
        }),
        Command('Delete note', CupertinoIcons.trash, () {
          say('Note deleted');
        }),
        Command('Settings', CupertinoIcons.gear, keys: ',', () {
          say('Settings');
        }),
      ]),
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): open,
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): open,
      },
      child: Focus(autofocus: true, child: NotesPage(onCommands: open)),
    );
  }
  // #enddocregion shortcut
}
// #enddocregion

class const NotesPage({required final VoidCallback onCommands, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: const Text('Lake trip'),
      trailing: [
        GlassBarItem(
          icon: const Icon(CupertinoIcons.command),
          semanticLabel: 'Commands',
          onPressed: onCommands,
        ),
      ],
    ),
    child: GlassContentScroll(
      child: Builder(
        builder: (context) => ListView(
          padding: MediaQuery.paddingOf(
            context,
          ).add(const EdgeInsets.symmetric(horizontal: 120, vertical: 12)),
          children: [
            const Text(
              'Friday to Monday. The key is under the third stone, the boat '
              'needs oars from the shed, and whoever is up first makes coffee.',
            ),
            const SizedBox(height: 16),
            ClipRSuperellipse(
              borderRadius: BorderRadius.circular(24),
              child: Image(
                image: Photo.alpine.image,
                height: 460,
                fit: BoxFit.cover,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

const demo = Demo(
  child: Workspace(),
  frame: DemoFrame.window,
);
