---
title: Assistant
words: ai chat, llm, streaming text, typewriter, prompt
---

# Assistant

A question and an answer that is written as you watch. The words fade in at an even pace, the page follows them, and Send turns into Stop.

*Recording: A tap on a suggested question sends it. A small star breathes, then an answer appears word by word, each fading in, while a round stop button stands beside the field. Another question is typed and sent, and the page moves up to it.*

```dart
import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';

/// A question and what has come of its answer.
class Turn(final String question) {
  final answer = StringBuffer();
  bool isDone = false;
}

class const AssistantPage({
  /// Answers a question, piece by piece.
  required final Stream<String> Function(String question) ask,
  final List<String> ideas = const [],
  super.key,
}) extends StatefulWidget {
  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState() extends State<AssistantPage> {
  final _turns = <Turn>[];
  final _scroll = ScrollController();
  StreamSubscription<String>? _answering;
  var _atEnd = true;

  @override
  void dispose() {
    unawaited(_answering?.cancel());
    _scroll.dispose();
    super.dispose();
  }

  void _ask(String question) {
    final turn = Turn(question);
    setState(() => _turns.add(turn));
    WidgetsBinding.instance.addPostFrameCallback((_) => _toEnd());
    _answering = widget
        .ask(question)
        .listen(
          (piece) => setState(() => turn.answer.write(piece)),
          onDone: _stop,
          onError: (Object _) => _stop(),
        );
  }

  void _stop() {
    unawaited(_answering?.cancel());
    setState(() {
      _answering = null;
      _turns.last.isDone = true;
    });
  }

  void _toEnd() => unawaited(
    _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    ),
  );

  bool _scrolled(ScrollMetrics metrics) {
    final atEnd = metrics.extentAfter < 40;
    if (atEnd != _atEnd) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _atEnd = atEnd);
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    resizeToAvoidBottomInset: false,
    navigationBar: const GlassNavigationBar(title: Text('Garden help')),
    child: GlassKeyboardBar(
      bar: Composer(
        ideas: _turns.isEmpty ? widget.ideas : const [],
        onAsk: _ask,
        onStop: _answering == null ? null : _stop,
        onToEnd: _atEnd ? null : _toEnd,
      ),
      child: GlassContentScroll(
        keyboardDismissBehavior: GlassKeyboardDismissBehavior.interactive,
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (change) => _scrolled(change.metrics),
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (change) => _scrolled(change.metrics),
            child: CustomScrollView(
              controller: _scroll,
              physics: const StaysAtEnd(),
              slivers: [
                // It alone hears of the keyboard, frame after frame.
                SliverSafeArea(
                  sliver: SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      _side(context) + 4,
                      12,
                      _side(context) + 4,
                      16,
                    ),
                    sliver: SliverList.builder(
                      itemCount: _turns.length,
                      itemBuilder: (context, i) =>
                          TurnView(_turns[i], key: ObjectKey(_turns[i])),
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

/// The room beside the conversation, which stays a readable column in a wide
/// window.
double _side(BuildContext context) =>
    math.max(14, (MediaQuery.sizeOf(context).width - 680) / 2);

/// Keeps a list that stands at its end there as it grows, and leaves one that
/// was scrolled away where it is.
class const StaysAtEnd({super.parent}) extends ScrollPhysics {
  @override
  StaysAtEnd applyTo(ScrollPhysics? ancestor) =>
      StaysAtEnd(parent: buildParent(ancestor));

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) => !isScrolling && oldPosition.extentAfter < 1
      ? newPosition.maxScrollExtent
      : super.adjustPositionForNewDimensions(
          oldPosition: oldPosition,
          newPosition: newPosition,
          isScrolling: isScrolling,
          velocity: velocity,
        );
}

class const TurnView(final Turn turn, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final answer = '${turn.answer}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              start: 60,
              top: 14,
              bottom: 16,
            ),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: GlassDynamicColor.resolve(
                  GlassColors.secondarySystemGroupedBackground,
                  context,
                ),
                shape: const RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 10,
                ),
                child: Text(turn.question),
              ),
            ),
          ),
        ),
        Semantics(
          container: true,
          liveRegion: true,
          excludeSemantics: true,
          label: !turn.isDone
              ? 'Answering'
              : answer.isEmpty
              ? 'Stopped'
              : answer,
          child: answer.isEmpty
              ? turn.isDone
                    ? const Text('Stopped')
                    : const Thinking()
              : FadingWords(answer),
        ),
      ],
    );
  }
}

class const Thinking({super.key}) extends StatefulWidget {
  @override
  State<Thinking> createState() => _ThinkingState();
}

class _ThinkingState() extends State<Thinking> {
  final _symbol = SymbolEffectMotion();

  @override
  void initState() {
    super.initState();
    _symbol.add(_symbol.clock.now, const BreatheSymbolEffect());
  }

  @override
  Widget build(BuildContext context) => MotionSymbol(
    motion: _symbol,
    child: Icon(
      CupertinoIcons.sparkles,
      size: 24,
      color: GlassTheme.tintOf(context),
    ),
  );
}

/// Text whose new words fade in one after another at an even pace, however
/// unevenly they arrive.
class const FadingWords(final String text, {super.key}) extends StatefulWidget {
  @override
  State<FadingWords> createState() => _FadingWordsState();
}

class _FadingWordsState() extends State<FadingWords> {
  /// How many words a fade is spread over.
  static const _soft = 5;

  late final _shown = MotionValue<double>(0);
  late List<String> _words;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(FadingWords oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _follow();
  }

  void _follow() {
    _words = widget.text.split(RegExp(r'(?<=\s)(?=\S)'));
    withSpring(
      const Spring(duration: 1.2),
      () => _shown.target = _words.length + _soft.toDouble(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ink = GlassTheme.colorsOf(context).label;
    return ValueListenableBuilder(
      valueListenable: _shown,
      builder: (context, shown, _) {
        final done = (shown - _soft).floor().clamp(0, _words.length);
        return Text.rich(
          TextSpan(
            text: _words.take(done).join(),
            style: TextStyle(color: ink, height: 1.4),
            children: [
              for (final (i, word) in _words.indexed.skip(done))
                TextSpan(
                  text: word,
                  style: TextStyle(
                    color: ink.withValues(
                      alpha: ((shown - i) / _soft).clamp(0, 1) * ink.a,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class const Composer({
  required final List<String> ideas,
  required final ValueChanged<String> onAsk,

  /// Stops the answer under way, or null while there is none.
  required final VoidCallback? onStop,

  /// Goes to the end of the page, or null while it shows.
  required final VoidCallback? onToEnd,
  super.key,
}) extends StatefulWidget {
  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState() extends State<Composer> {
  final _draft = TextEditingController();

  @override
  void initState() {
    super.initState();
    _draft.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  void _send() {
    widget.onAsk(_draft.text.trim());
    _draft.clear();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: _side(context)),
    child: GlassContainer(
      spacing: 14,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 10,
        children: [
          if (widget.onToEnd case final toEnd?)
            _round(#end, CupertinoIcons.arrow_down, 'To the end', toEnd),
          for (final idea in widget.ideas)
            GlassButton(onPressed: () => widget.onAsk(idea), child: Text(idea)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 10,
            children: [
              Expanded(child: _field()),
              if (widget.onStop case final stop?)
                _round(#send, CupertinoIcons.stop_fill, 'Stop', stop)
              else if (_draft.text.trim().isNotEmpty)
                _round(#send, CupertinoIcons.arrow_up, 'Ask', _send),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _round(
    Object id,
    IconData icon,
    String label,
    VoidCallback onPressed,
  ) {
    final tint = id == #send ? GlassTheme.tintOf(context) : null;
    return GlassIsland(
      id: id,
      interactive: true,
      glass: Glass.regular(tint: tint),
      child: InputRegion(
        interactions: [PressInteraction(onTap: (_) => onPressed())],
        semantics: SemanticsProperties(label: label, button: true),
        child: SizedBox.square(
          dimension: 44,
          child: MotionContentTransition(
            child: Icon(
              icon,
              key: ValueKey(icon),
              size: 21,
              color: tint == null
                  ? GlassTheme.colorsOf(context).label
                  : const Color(0xFFFFFFFF),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field() => Stack(
    children: [
      const Positioned.fill(
        child: GlassIsland(
          id: #field,
          shape: LiquidRoundedSuperellipse(radius: 22),
          child: SizedBox.expand(),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: GlassTextField(
          controller: _draft,
          placeholder: 'Ask about your plants',
          minLines: 1,
          maxLines: 5,
        ),
      ),
    ],
  );
}

const _tips =
    'Brown tips mostly come from dry air or too much salt in the soil.\n\n'
    'Start with the water. Let the top two centimeters dry out, then water '
    'until it runs through, and pour away what stands in the saucer. '
    'Every second month, rinse the pot with plenty of rain water.\n\n'
    'Then look at the place. Over a heater the air is dry all winter. Move '
    'the fern a meter away, or stand it on a tray of wet pebbles.\n\n'
    'Cut the brown tips off with sharp scissors and leave a thin brown '
    'edge, or the leaf dries on. New leaves tell you in three weeks whether '
    'it worked.';
const _winter =
    'In winter water it half as often, with water as warm as the room, and '
    'keep it off the cold glass at night.\n\n'
    'It needs no plant food before March.';

Stream<String> _answer(String question) async* {
  final text = question == 'And in winter?' ? _winter : _tips;
  await Future<void>.delayed(const Duration(milliseconds: 900));
  final words = text.split(' ');
  for (var i = 0; i < words.length; i += 6) {
    yield '${words.skip(i).take(6).join(' ')} ';
    await Future<void>.delayed(const Duration(milliseconds: 190));
  }
}
```

Give `AssistantPage` an `ask`: a function that takes the question and returns a `Stream` of pieces of
text, as the client of a language model does.

## How it is built

### Words at an even pace

A network brings nothing for half a second and then thirty words at once. `_shown` counts the words on
the page. It is a `MotionValue` that springs after the number that has arrived, so a burst flows in:

[`blocks/assistant.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/assistant.dart)

```dart
/// Text whose new words fade in one after another at an even pace, however
/// unevenly they arrive.
class const FadingWords(final String text, {super.key}) extends StatefulWidget {
  @override
  State<FadingWords> createState() => _FadingWordsState();
}

class _FadingWordsState() extends State<FadingWords> {
  /// How many words a fade is spread over.
  static const _soft = 5;

  late final _shown = MotionValue<double>(0);
  late List<String> _words;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(FadingWords oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _follow();
  }

  void _follow() {
    _words = widget.text.split(RegExp(r'(?<=\s)(?=\S)'));
    withSpring(
      const Spring(duration: 1.2),
      () => _shown.target = _words.length + _soft.toDouble(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ink = GlassTheme.colorsOf(context).label;
    return ValueListenableBuilder(
      valueListenable: _shown,
      builder: (context, shown, _) {
        final done = (shown - _soft).floor().clamp(0, _words.length);
        return Text.rich(
          TextSpan(
            text: _words.take(done).join(),
            style: TextStyle(color: ink, height: 1.4),
            children: [
              for (final (i, word) in _words.indexed.skip(done))
                TextSpan(
                  text: word,
                  style: TextStyle(
                    color: ink.withValues(
                      alpha: ((shown - i) / _soft).clamp(0, 1) * ink.a,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
```

Words on their way have a place in the paragraph already and only change their opacity, so nothing jumps
to the next line while you read.

### The page follows, until you scroll

A list that stands at its end stays there as it grows. One that was scrolled up to read again stays
where it is. A `ScrollPhysics` can say that before the frame is painted, so the page never lags:

[`blocks/assistant.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/assistant.dart)

```dart
/// Keeps a list that stands at its end there as it grows, and leaves one that
/// was scrolled away where it is.
class const StaysAtEnd({super.parent}) extends ScrollPhysics {
  @override
  StaysAtEnd applyTo(ScrollPhysics? ancestor) =>
      StaysAtEnd(parent: buildParent(ancestor));

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) => !isScrolling && oldPosition.extentAfter < 1
      ? newPosition.maxScrollExtent
      : super.adjustPositionForNewDimensions(
          oldPosition: oldPosition,
          newPosition: newPosition,
          isScrolling: isScrolling,
          velocity: velocity,
        );
}
```

Away from the end a round button with an arrow buds out of the field and leads back.

### Send turns into Stop

[`blocks/assistant.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/assistant.dart)

```dart
@override
Widget build(BuildContext context) => Padding(
  padding: EdgeInsets.symmetric(horizontal: _side(context)),
  child: GlassContainer(
    spacing: 14,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 10,
      children: [
        if (widget.onToEnd case final toEnd?)
          _round(#end, CupertinoIcons.arrow_down, 'To the end', toEnd),
        for (final idea in widget.ideas)
          GlassButton(onPressed: () => widget.onAsk(idea), child: Text(idea)),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 10,
          children: [
            Expanded(child: _field()),
            if (widget.onStop case final stop?)
              _round(#send, CupertinoIcons.stop_fill, 'Stop', stop)
            else if (_draft.text.trim().isNotEmpty)
              _round(#send, CupertinoIcons.arrow_up, 'Ask', _send),
          ],
        ),
      ],
    ),
  ),
);

Widget _round(
  Object id,
  IconData icon,
  String label,
  VoidCallback onPressed,
) {
  final tint = id == #send ? GlassTheme.tintOf(context) : null;
  return GlassIsland(
    id: id,
    interactive: true,
    glass: Glass.regular(tint: tint),
    child: InputRegion(
      interactions: [PressInteraction(onTap: (_) => onPressed())],
      semantics: SemanticsProperties(label: label, button: true),
      child: SizedBox.square(
        dimension: 44,
        child: MotionContentTransition(
          child: Icon(
            icon,
            key: ValueKey(icon),
            size: 21,
            color: tint == null
                ? GlassTheme.colorsOf(context).label
                : const Color(0xFFFFFFFF),
          ),
        ),
      ),
    ),
  );
}
```

Both buttons are one `GlassIsland` with one `id`, so the glass stays and the icon in it blurs into the
other. Stop cancels the subscription, which closes the connection of a well-made client, and keeps what
has come so far.

## Accessibility

A screen reader hears "Answering", and the whole answer once it is done. Read out as it grows, the
answer would start over with every word:

[`blocks/assistant.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/blocks/assistant.dart)

```dart
Semantics(
  container: true,
  liveRegion: true,
  excludeSemantics: true,
  label: !turn.isDone
      ? 'Answering'
      : answer.isEmpty
      ? 'Stopped'
      : answer,
  child: answer.isEmpty
      ? turn.isDone
            ? const Text('Stopped')
            : const Thinking()
      : FadingWords(answer),
),
```

## Take it further

- Show the reason after an error: `onError` ends the answer here as Stop does.
- Draw Markdown: give each finished paragraph to your Markdown widget and keep `FadingWords` for the
  last one. That also keeps a long answer cheap, as only the last paragraph is laid out again.
- [Chat](gallery/chat) has the bubbles, the attachments and the reactions of a talk between people.

The parts of this page: [containers and islands](glass/containers),
[bars of your own](widgets/safe-area-bar), [MotionValue](motion/values) and
[text, numbers and symbols](motion/text-and-symbols).
