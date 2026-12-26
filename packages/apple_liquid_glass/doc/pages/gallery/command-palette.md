---
title: Command palette
words: spotlight, command menu, quick open, shortcuts
---

# Command palette

Everything the app can do, one shortcut and a few letters away. A glass panel over the window that is run from the keyboard.

*Recording: A panel of glass comes up over a page with a search field and seven commands. A blue mark slides down the rows by the arrow keys. Typing note leaves five of them, the mark steps to the second, and Escape closes the panel.*

```dart
import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class const Command(
  final String title,
  final IconData icon,
  final VoidCallback run, {
  final String keys = '',
}) {}

/// Opens [commands] over the window, and runs the picked one as it leaves.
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
        semanticLabel: 'Commands',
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
  @override
  Widget build(BuildContext context) {
    void say(String what) => showGlassToast(
      context: context,
      toast: GlassToast(title: Text(what)),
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
        const KeyShortcut(LogicalKeyboardKey.keyK, command: true): open,
      },
      child: Focus(autofocus: true, child: NotesPage(onCommands: open)),
    );
  }
}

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
  );
}
```

[`Photo`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/src/stage/backdrop.dart#L6) is this site's set of pictures. Put an image of yours in its place.

`showCommandPalette` takes a list of `Command`s, a title, an icon and what to do. `Workspace` shows the
shortcut that opens it, Command K or Control K.

## How it is built

### A presentation of its own

A sheet comes from below and an alert asks a question, so this is a `Presentation`. It brings the
barrier, Escape, Back and the focus, and one number that goes from 0 to 1:

[`blocks/command_palette.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/command_palette.dart)

```dart
/// Opens [commands] over the window, and runs the picked one as it leaves.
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
        semanticLabel: 'Commands',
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
```

The picked command is the result, and it runs after the panel has begun to leave. A command that pushes a
page or shows a sheet then finds the window free.

### Keys go to the list, letters to the field

The field keeps the focus. `CallbackShortcuts` around it takes the two arrows before the field does, and
Return arrives as the field's `onEditingComplete`:

[`blocks/command_palette.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/command_palette.dart)

```dart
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
```

After the last row the mark goes on at the first. `_go` also scrolls the marked row into view.

### One mark slides

[`blocks/command_palette.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/command_palette.dart)

```dart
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
```

The mark is one box behind the rows. A `MotionPose` moves it by shares of its own height, so it stands on
the right row at every text size. After a search it jumps to the first row, because the rows have moved
under it. A mouse that moves over a row marks it, and one that lies still does not when the rows change.

## Accessibility

The marked row is a live region, so a screen reader reads each row the arrows reach while the focus stays
in the field. Rows are buttons, for touch and for a screen reader's own cursor. Under Reduce Motion the
panel fades without growing.

## Take it further

- Show the last three commands first while nothing is typed.
- Let a command open a second list, such as the folders of "Move note to folder", by calling
  `showCommandPalette` again from its `run`.

The parts of this page: [presentations of your own](motion/presentations),
[keys, commands and zones](motion/keyboard), [GlassSurface](glass/surface) and
[text field](widgets/text-field).
