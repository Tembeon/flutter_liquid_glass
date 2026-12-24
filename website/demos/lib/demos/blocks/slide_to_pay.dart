import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/rendering.dart' show SemanticsProperties;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const PayCard(final String name, final String left, final Color color);

const wallet = [
  PayCard('Everyday', '2,846.50', Color(0xFFB4472A)),
  PayCard('Travel', '431.20', Color(0xFF2F5D50)),
  PayCard('Shared', '762.10', Color(0xFF4B4A6B)),
];

class const PayPage({super.key}) extends StatefulWidget {
  @override
  State<PayPage> createState() => _PayPageState();
}

class _PayPageState() extends State<PayPage> {
  var _card = 0;

  void _paid() => showGlassToast(
    context: context,
    toast: GlassToast(
      title: const Text('42.50 paid'),
      subtitle: Text('From ${wallet[_card].name}'),
    ),
  );

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(title: Text('Pay')),
    child: GlassSafeAreaBar(
      edge: AxisDirection.down,
      bar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: SlideToConfirm(label: 'Slide to pay', onConfirmed: _paid),
      ),
      child: GlassContentScroll(
        child: ListView(
          children: [
            CardHand(
              selected: _card,
              onSelected: (card) => setState(() => _card = card),
            ),
            GlassListSection(
              children: [
                const GlassListRow(
                  title: Text('Corner Bakery'),
                  detail: Text('42.50'),
                ),
                GlassListRow(
                  title: const Text('From'),
                  detail: Text(wallet[_card].name),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// The cards, one on the other. A tap fans them out, and a tap on one of
/// them picks it and gathers the hand again.
class const CardHand({
  required final int selected,
  required final ValueChanged<int> onSelected,
  super.key,
}) extends StatefulWidget {
  @override
  State<CardHand> createState() => _CardHandState();
}

class _CardHandState() extends State<CardHand> {
  var _open = false;

  // #docregion pose
  MotionPose _poseOf(int i) {
    final away = (i - widget.selected).abs();
    if (!_open) {
      return MotionPose(
        offset: Offset(0, -10.0 * away),
        scale: 1 - 0.06 * away,
      );
    }
    final mirror = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    final side = (i - (wallet.length - 1) / 2) * mirror;
    return MotionPose(
      offset: Offset(side * 52, 14 * side * side - (away == 0 ? 20 : 0)),
      rotation: side * 0.17,
      scale: 0.75,
    );
  }
  // #enddocregion pose

  // A key or a screen reader reaches a covered card too, and picks it at once.
  void _press(int i) {
    final fans = !_open && i == widget.selected;
    if (!fans) widget.onSelected(i);
    setState(() => _open = fans);
  }

  // #docregion hand
  @override
  Widget build(BuildContext context) {
    int away(int i) => (i - widget.selected).abs();
    final order = [for (final (i, _) in wallet.indexed) i]
      ..sort((a, b) => away(b) - away(a));
    return SafeArea(
      top: false,
      bottom: false,
      minimum: const EdgeInsets.fromLTRB(24, 44, 24, 24),
      child: Center(
        child: SizedBox(
          width: 310,
          height: 195,
          child: Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              // The picked card comes last, over its neighbors.
              for (final i in order)
                MotionPosed(
                  key: ValueKey(i),
                  pose: _poseOf(i),
                  animation: const Spring(duration: 0.45, bounce: 0.25),
                  alignment: Alignment.bottomCenter,
                  child: RawGlassButton(
                    onPressed: () => _press(i),
                    isSelected: i == widget.selected,
                    semanticLabel: '${wallet[i].name}, ${wallet[i].left} left',
                    builder: (context, details) => GlassHighlightPaint(
                      statesListenable: details.statesListenable,
                      shape: const LiquidRoundedSuperellipse(radius: 22),
                      child: details.label,
                    ),
                    child: _Face(wallet[i]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
  // #enddocregion hand
}

class const _Face(final PayCard card) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: card.color,
      shadows: const [BoxShadow(color: Color(0x40000000), blurRadius: 14)],
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(22)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      // The print on a card keeps its size, as on a real one.
      child: MediaQuery.withNoTextScaling(
        child: DefaultTextStyle(
          style: GlassTheme.textStyleOf(
            context,
            GlassTextRole.title2,
          ).copyWith(color: const Color(0xFFFFFFFF)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(card.name), const Spacer(), Text(card.left)],
          ),
        ),
      ),
    ),
  );
}

/// A knob that has to reach the far end of its track. A key and a screen
/// reader, which cannot slide, confirm at once.
class const SlideToConfirm({
  required final String label,
  required final VoidCallback onConfirmed,
  super.key,
}) extends StatefulWidget {
  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState() extends State<SlideToConfirm> {
  static const _height = 64.0;
  static const _knob = 54.0;

  final _states = WidgetStatesController();
  var _travel = 0.0;
  var _done = false;

  // #docregion slide
  final _way = MotionValue<double>(0);
  late final _shift = MotionSelection(
    () => Directionality.of(context) == TextDirection.rtl
        ? -_way.value
        : _way.value,
  );
  late final _hint = MotionSelection(
    () => (1 - 2 * _way.value / math.max(_travel, 1)).clamp(0.0, 1.0),
  );

  late final List<Interaction> _interactions = [
    DragInteraction(
      axis: Axis.horizontal,
      followsTextDirection: true,
      onUpdate: (drag) => _way.target = RubberBand(
        0,
        _travel,
        dimension: 12,
      ).apply(drag.translation.dx),
      onEnd: (drag) {
        _way.velocity = drag.velocity.dx;
        _way.value > _travel * 0.9 ? _confirm() : _back();
      },
      onCancel: (_) => _back(),
    ),
    CommandInteraction(onActivate: (_) => _confirm()),
  ];

  void _back() => withSpring(Spring.snappy, () => _way.target = 0);

  void _confirm() {
    setState(() => _done = true);
    withSpring(
      Spring.snappy,
      () => _way.target = _travel,
      completion: (arrived) {
        if (!arrived || !mounted) return;
        MotionHaptic.success.play(context);
        widget.onConfirmed();
        setState(() => _done = false);
        withSpring(Spring.smooth, () => _way.target = 0, delay: 0.6);
      },
    );
  }
  // #enddocregion slide

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tint = GlassTheme.tintOf(context);
    return InputRegion(
      interactions: _interactions,
      statesController: _states,
      enabled: !_done,
      semantics: SemanticsProperties(label: widget.label, button: true),
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            _travel = constraints.maxWidth - _height;
            return GlassSurface(
              statesListenable: _states,
              child: SizedBox(
                height: _height,
                child: Stack(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: _height),
                      child: Center(
                        child: MotionTransition(
                          opacity: _hint,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(widget.label),
                          ),
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      start: (_height - _knob) / 2,
                      top: (_height - _knob) / 2,
                      width: _knob,
                      height: _knob,
                      child: MotionTransition(
                        translateX: _shift,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: tint,
                            shape: BoxShape.circle,
                          ),
                          child: MotionContentTransition(
                            child: Icon(
                              key: ValueKey(_done),
                              _done
                                  ? CupertinoIcons.checkmark
                                  : CupertinoIcons.chevron_forward,
                              color: GlassTheme.contentColorOf(context)(tint),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
// #enddocregion

const demo = Demo(child: PayPage(), frame: DemoFrame.phone);
