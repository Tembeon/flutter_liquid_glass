import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_example/backdrop.dart';
import 'package:apple_liquid_glass_example/gallery_bar.dart';
import 'package:apple_liquid_glass_example/widgets.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// One level of the library a component is built at on a [BenchPage]. A page
/// lists its own as an enum, so its builder answers for every one of them.
abstract interface class BenchLevel() {
  /// The level in a word, on its card.
  String get title;

  /// What of the library the component takes there.
  String get note;
}

/// One part of a component, as X-ray outlines it and the panel's legend
/// names it. A page lists its own as an enum.
abstract interface class BenchPart() {
  /// The color of its outline.
  Color get color;

  /// The part in a word, beside its outline.
  String get tag;

  /// The class an app names it by.
  String get title;

  /// Where an app replaces it.
  String get replaced;
}

/// Where a part's tag stands against its outline: clear of another part's,
/// or nowhere for a part outlined many times.
enum XrayTag() {
  above,
  below,
  none,
}

/// Outlines [child], a [part] of the component on the stage, while the
/// page's X-ray is on.
class const XrayPart({
  required final BenchPart part,
  required final Widget child,

  /// The frames that place the part in [child]'s box, or null for a part
  /// that fills it.
  final ValueListenable<GlassFrame>? frame,

  /// Where the part's tag stands.
  final XrayTag tagAt = XrayTag.above,
  super.key,
}) extends StatelessWidget {
  /// Whether the component being built stands under X-ray.
  static bool isOn(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_XrayScope>()?.on ?? false;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: isOn(context) ? _XrayPainter(part, frame, tagAt) : null,
    child: child,
  );
}

class const _XrayScope({required final bool on, required super.child})
    extends InheritedWidget {
  @override
  bool updateShouldNotify(_XrayScope oldWidget) => oldWidget.on != on;
}

class _XrayPainter(
  final BenchPart part,
  final ValueListenable<GlassFrame>? frame,
  final XrayTag tagAt,
) extends CustomPainter {
  this : super(repaint: frame);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = frame?.value.rect ?? Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..color = part.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    if (tagAt == XrayTag.none) return;
    final tag = TextPainter(
      text: TextSpan(
        text: part.tag,
        style: TextStyle(
          color: part.color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tag
      ..paint(
        canvas,
        tagAt == XrayTag.below
            ? rect.bottomLeft.translate(0, 1)
            : rect.topLeft.translate(0, -tag.height - 1),
      )
      ..dispose();
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_XrayPainter oldDelegate) =>
      part != oldDelegate.part ||
      frame != oldDelegate.frame ||
      tagAt != oldDelegate.tagAt;
}

/// A parameter of a [BenchPage]'s control that the panel sets.
sealed class const BenchKnob(
  /// What the knob sets, in a few words.
  final String label,
) {}

/// A knob that turns one thing on or off: a round button that fills while
/// it is on, its [label] under it.
final class const BenchToggle(
  super.label, {
  required final IconData icon,
  required final bool value,
  required final ValueChanged<bool> onChanged,

  /// The knob's name for a screen reader, where [label] shortens it.
  final String? semanticLabel,
}) extends BenchKnob {}

/// A knob that picks one of a few values, as a segmented control.
final class const BenchChoice<T extends Object>(
  super.label, {
  required final T value,

  /// Each value and what it is called.
  required final Map<T, String> options,
  required final ValueChanged<T> onChanged,
}) extends BenchKnob {
  Widget _build() => GlassSegmentedControl<T>(
    groupValue: value,
    semanticLabel: label,
    segments: [
      for (final MapEntry(:key, value: name) in options.entries)
        GlassSegment(value: key, label: Text(name)),
    ],
    onChanged: onChanged,
  );
}

/// A knob that sets an amount on a slider.
final class const BenchAmount(
  super.label, {
  required final double value,
  required final ValueChanged<double> onChanged,

  /// The amount as the panel reads it.
  required final String Function(double value) shows,
  final double min = 0,
  final double max = 1,
  final int ticks = 0,
}) extends BenchKnob {
  Widget _build() => GlassSlider(
    value: value,
    min: min,
    max: max,
    ticks: ticks,
    semanticLabel: label,
    onChanged: onChanged,
  );
}

/// The component at work in an app: what it does there, in a line, and the
/// thing itself.
class const BenchUse(
  final String title,
  final String note, {
  required final Widget child,

  /// Whether [child] brings its own side margins, as a list section does.
  final bool flush = false,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: _color(context, GlassColors.label),
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              note,
              style: TextStyle(
                color: _color(context, GlassColors.secondaryLabel),
                fontSize: 15,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
      SizedBox(height: flush ? 0 : 10),
      if (flush)
        child
      else
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: child,
        ),
    ],
  );
}

/// A measured law of a [BenchPage]'s control, as a card: what it does in a
/// line, and a button that sets the control up to show it.
class const BenchNote(
  final String title,
  final String note, {
  required final IconData icon,

  /// What the button that sets the control up says, or null for none.
  final String? action,
  final VoidCallback? onAction,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => _Card(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Badge(icon: icon),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: _color(context, GlassColors.label),
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                note,
                style: TextStyle(
                  color: _color(context, GlassColors.secondaryLabel),
                  fontSize: 15,
                  height: 1.3,
                ),
              ),
              if (action case final action?)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: GlassButton.tinted(
                    onPressed: onAction,
                    style: GlassButton.styleFrom(
                      controlSize: GlassControlSize.small,
                    ),
                    child: Text(action),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A component's page as a bench to customize it on. The control stands
/// under the bar and never leaves the screen; everything done to it lives
/// in a panel, a glass sheet with a bar of its own below it on a phone and
/// a column beside it on a wide window, so every change shows on the
/// control at once.
///
/// The panel holds what the component is, the level of the library it is
/// built at (each a live preview), the page's own [knobs], the parts under
/// X-ray, its measured laws ([notes]), the component at work in an app
/// ([uses]), the ground it stands on, and the system's traits, which the
/// bench sets on the control alone.
class const BenchPage<L extends BenchLevel>({
  /// The class the page is about, as an app writes it.
  required final String name,

  /// What the component is, in a sentence.
  required final String summary,

  /// The levels the component is built at; the panel offers them from two.
  required final List<L> levels,

  /// Builds the component at a level, for the stage.
  required final Widget Function(BuildContext context, L level) builder,

  /// Builds a level's card, 112 by 52 points, where the component itself
  /// says too little in that space; null shows what [builder] builds.
  final Widget Function(BuildContext context, L level)? preview,
  final List<BenchKnob> knobs = const [],

  /// The control's measured laws, each a [BenchNote].
  final List<Widget> notes = const [],

  /// The parts X-ray outlines ([XrayPart]); a page with none has no X-ray.
  final List<BenchPart> parts = const [],

  /// The component at work in an app, each a [BenchUse].
  final List<Widget> uses = const [],

  /// What the component stands on at first.
  final BenchGround ground = BenchGround.plain,

  /// The height of the band the control stands in on a phone.
  final double stageHeight = 180,

  /// Whether the component runs from side to side of the stage, as a list and
  /// a bar do, rather than standing in from its edges.
  final bool flush = false,

  /// Sets the page's own knobs back, when the bar's Reset sets the bench's.
  final VoidCallback? onReset,
  super.key,
}) extends StatefulWidget {
  /// The band the control stands in.
  static const stageKey = ValueKey<String>('bench stage');

  /// The level the bench around [context] builds its component at, for what
  /// the panel shows of it in [uses].
  static L levelOf<L extends BenchLevel>(BuildContext context) =>
      _BenchScope.of(context)._level as L;

  /// What scrolls the panel.
  static const panelKey = ValueKey<String>('bench panel');

  @override
  State<BenchPage<L>> createState() => _BenchPageState<L>();
}

enum _Trait(final String title, final IconData icon) {
  reduceMotion('Reduce Motion', CupertinoIcons.slowmo),
  boldText('Bold Text', CupertinoIcons.bold),
  contrast('Contrast', CupertinoIcons.circle_lefthalf_fill),
  largeText('Largest text', CupertinoIcons.textformat_size),
  dark('Dark', CupertinoIcons.moon_fill),
  rtl('Right to left', CupertinoIcons.text_alignright),
}

/// What a component stands on: the page's plain ground, or a photo for glass
/// to have something under it.
enum BenchGround(final String title, final Wallpaper? wallpaper) {
  plain('Plain', null),
  alpine('Alpine', Wallpaper.alpine),
  coast('Coast', Wallpaper.coast),
  dunes('Dunes', Wallpaper.dunes),
  bloom('Bloom', Wallpaper.bloom),
  aurora('Aurora', Wallpaper.aurora),
  city('City', Wallpaper.city),
}

Color _color(BuildContext context, GlassDynamicColor color) =>
    GlassDynamicColor.resolve(color, context);

Color _accent(BuildContext context) => GlassDynamicColor.resolve(
  GlassTheme.primaryColorOf(context) ?? GlassColors.systemBlue,
  context,
);

class _BenchPageState<L extends BenchLevel>() extends State<BenchPage<L>> {
  late L _level = widget.levels.first;
  bool _xray = false;
  late BenchGround _ground = widget.ground;
  final Set<_Trait> _traits = {};

  // The tallest the sheet stands: up to the band the control stands in.
  late final _belowStage = GlassSheetDetent.custom(
    (context) => context.maximum - widget.stageHeight,
    identifier: 'below the stage',
  );

  void _reset() {
    setState(() {
      _level = widget.levels.first;
      _xray = false;
      _ground = widget.ground;
      _traits.clear();
    });
    widget.onReset?.call();
  }

  void _toggleXray() => setState(() => _xray = !_xray);

  Widget _traited(BuildContext context, Widget child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      disableAnimations: _traits.contains(_Trait.reduceMotion) ? true : null,
      boldText: _traits.contains(_Trait.boldText) ? true : null,
      highContrast: _traits.contains(_Trait.contrast) ? true : null,
      textScaler: _traits.contains(_Trait.largeText)
          ? const TextScaler.linear(3.12)
          : null,
      platformBrightness: _traits.contains(_Trait.dark)
          ? Brightness.dark
          : null,
    ),
    child: Directionality(
      textDirection: _traits.contains(_Trait.rtl)
          ? TextDirection.rtl
          : TextDirection.ltr,
      child: child,
    ),
  );

  Widget _groundOf(BuildContext context) => switch (_ground.wallpaper) {
    final wallpaper? => Image(image: wallpaper.image, fit: BoxFit.cover),
    null => ColoredBox(
      color: _color(context, GlassColors.systemGroupedBackground),
    ),
  };

  Widget _control() => Center(
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: widget.flush ? 0 : 28),
      child: KeyedSubtree(
        key: BenchPage.stageKey,
        child: _XrayScope(
          on: _xray,
          child: Builder(builder: (context) => widget.builder(context, _level)),
        ),
      ),
    ),
  );

  // Whether the stage's band reaches past the top half of the window, where
  // a sheet at the medium detent would cover it.
  bool _standsTall(BuildContext context) =>
      MediaQuery.paddingOf(context).top + widget.stageHeight >
      MediaQuery.sizeOf(context).height / 2;

  Route<void> _sheet(BuildContext context) => glassSheetRoute<void>(
    context: context,
    sizing: GlassSheetSizing.form,
    placement: GlassSheetPlacement.trailing,
    detents: [
      // The bar's 44 point buttons in the middle of the capsule, 16 points
      // clear above and below, its corners concentric with theirs.
      const GlassSheetDetent.height(16 + 44 + 16),
      if (!_standsTall(context)) GlassSheetDetent.medium,
      _belowStage,
    ],
    initialDetent: _standsTall(context) ? _belowStage : GlassSheetDetent.medium,
    largestUndimmedDetent: _belowStage,
    showDragHandle: true,
    isDismissible: false,
    semanticLabel: 'Customize',
    builder: (context) => GlassPageScaffold(
      navigationBar: _BenchScope.of(context)._bar(),
      child: GlassContentScroll(
        child: CustomScrollView(
          key: BenchPage.panelKey,
          controller: GlassSheet.scrollControllerOf(context),
          slivers: [
            SliverSafeArea(
              sliver: SliverMainAxisGroup(
                slivers: _BenchScope.of(context)._panel(context),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  GlassNavigationBar _bar() => GlassNavigationBar(
    automaticallyImplyLeading: false,
    title: const Text('Customize'),
    leading: [
      GlassBarButton(
        icon: const Icon(CupertinoIcons.arrow_counterclockwise),
        semanticLabel: 'Reset',
        onPressed: _reset,
      ),
    ],
    trailing: [
      if (widget.parts.isNotEmpty)
        GlassBarButton(
          icon: const Icon(CupertinoIcons.viewfinder),
          semanticLabel: 'X-ray',
          selected: _xray,
          onPressed: _toggleXray,
        ),
    ],
  );

  // Beside the catalog on an iPad the tab bar stays, for the way to the other
  // tabs, and the sheet stands over it.
  Widget _aboveTabBar(BuildContext context, {required Widget child}) {
    if (!GlassEnvironment.of(context).isRegularWidth) return child;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: MediaQuery.removePadding(
        context: context,
        removeBottom: true,
        child: child,
      ),
    );
  }

  Widget _narrow(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _traited(context, Builder(builder: _groundOf)),
      _aboveTabBar(
        context,
        child: PresentationContext(
          child: Navigator(
            onGenerateInitialRoutes: (navigator, name) => [
              PageRouteBuilder<void>(
                opaque: false,
                transitionDuration: Duration.zero,
                pageBuilder: (context, animation, secondary) =>
                    const _StageBand(),
              ),
              _sheet(context),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _wide(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Row(
      children: [
        Expanded(
          child: _traited(
            context,
            Stack(
              fit: StackFit.expand,
              children: [
                Builder(builder: _groundOf),
                Padding(
                  padding: EdgeInsets.only(top: top),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: _control(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          width: 0.5,
          child: ColoredBox(color: _color(context, GlassColors.separator)),
        ),
        SizedBox(
          width: 340,
          child: ColoredBox(
            color: _color(context, GlassColors.systemGroupedBackground),
            child: GlassContentScroll(
              child: CustomScrollView(
                key: BenchPage.panelKey,
                slivers: [
                  SliverSafeArea(
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        SliverToBoxAdapter(child: _wideHeader(context)),
                        ..._BenchScope.of(context)._panel(context),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _wideHeader(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
    child: Row(
      children: [
        Expanded(child: _heading(context, 'Customize', large: true)),
        GlassButton(
          onPressed: _reset,
          semanticLabel: 'Reset',
          child: const Icon(CupertinoIcons.arrow_counterclockwise),
        ),
        if (widget.parts.isNotEmpty) ...[
          const SizedBox(width: 8),
          if (_xray)
            GlassButton.prominent(
              onPressed: _toggleXray,
              semanticLabel: 'X-ray',
              child: const Icon(CupertinoIcons.viewfinder),
            )
          else
            GlassButton(
              onPressed: _toggleXray,
              semanticLabel: 'X-ray',
              child: const Icon(CupertinoIcons.viewfinder),
            ),
        ],
      ],
    ),
  );

  Widget _heading(BuildContext context, String text, {bool large = false}) =>
      Text(
        text,
        style: TextStyle(
          color: _color(context, GlassColors.label),
          fontSize: large ? 28 : 22,
          fontWeight: FontWeight.w700,
          letterSpacing: large ? 0.38 : 0.35,
        ),
      );

  Widget _section(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 26, 20, 10),
    child: _heading(context, title),
  );

  Widget _rounds(List<Widget> children) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Wrap(runSpacing: 14, children: children),
  );

  // What a knob that takes the panel's width reads, over its control.
  static (String, Widget)? _wideKnob(BenchKnob knob) => switch (knob) {
    BenchChoice() => (knob.label, knob._build()),
    BenchAmount() => (
      '${knob.label}, ${knob.shows(knob.value)}',
      knob._build(),
    ),
    BenchToggle() => null,
  };

  List<Widget> _panel(BuildContext context) {
    final secondary = _color(context, GlassColors.secondaryLabel);
    final toggles = widget.knobs.whereType<BenchToggle>();
    final preview = widget.preview ?? widget.builder;
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          child: Text(
            widget.summary,
            style: TextStyle(color: secondary, fontSize: 15, height: 1.3),
          ),
        ),
      ),
      if (widget.levels.length > 1) ...[
        SliverToBoxAdapter(child: _section(context, 'Built as')),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: widget.levels.length,
              separatorBuilder: (context, index) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final level = widget.levels[index];
                return _LevelCard(
                  title: level.title,
                  selected: level == _level,
                  onPressed: () => setState(() => _level = level),
                  preview: Builder(
                    builder: (context) => preview(context, level),
                  ),
                );
              },
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Text(
              _level.note,
              style: TextStyle(color: secondary, fontSize: 14, height: 1.3),
            ),
          ),
        ),
      ],
      if (widget.knobs.isNotEmpty) ...[
        SliverToBoxAdapter(child: _section(context, 'Try it')),
        for (final knob in widget.knobs)
          if (_wideKnob(knob) case (final reading, final control)?)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 6),
                      child: Text(
                        reading,
                        style: TextStyle(color: secondary, fontSize: 13),
                      ),
                    ),
                    control,
                  ],
                ),
              ),
            ),
        if (toggles.isNotEmpty)
          SliverToBoxAdapter(
            child: _rounds([
              for (final toggle in toggles)
                _Round(
                  label: toggle.label,
                  semanticLabel: toggle.semanticLabel ?? toggle.label,
                  on: toggle.value,
                  onPressed: () => toggle.onChanged(!toggle.value),
                  child: Icon(toggle.icon),
                ),
            ]),
          ),
      ],
      if (_xray && widget.parts.isNotEmpty) ...[
        SliverToBoxAdapter(child: _section(context, 'Parts')),
        SliverToBoxAdapter(
          child: _Card(
            child: Column(
              children: [
                for (final (index, part) in widget.parts.indexed)
                  Padding(
                    padding: EdgeInsets.only(top: index == 0 ? 0 : 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: SizedBox.square(
                            dimension: 14,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                border: Border.all(color: part.color, width: 2),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                part.title,
                                style: TextStyle(
                                  color: _color(context, GlassColors.label),
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                part.replaced,
                                style: TextStyle(
                                  color: secondary,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
      if (widget.notes.isNotEmpty) ...[
        SliverToBoxAdapter(child: _section(context, 'Behavior')),
        for (final note in widget.notes)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: note,
            ),
          ),
      ],
      if (widget.uses.isNotEmpty) ...[
        SliverToBoxAdapter(child: _section(context, 'In an app')),
        for (final use in widget.uses)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 22),
              child: use,
            ),
          ),
      ],
      SliverToBoxAdapter(child: _section(context, 'Ground')),
      SliverToBoxAdapter(
        child: _rounds([
          for (final ground in BenchGround.values)
            _Round(
              label: ground.title,
              semanticLabel: '${ground.title} ground',
              on: ground == _ground,
              onPressed: () => setState(() => _ground = ground),
              swatch: switch (ground.wallpaper) {
                final wallpaper? => Image(
                  image: wallpaper.image,
                  fit: BoxFit.cover,
                ),
                null => ColoredBox(
                  color: _color(context, GlassColors.systemGroupedBackground),
                ),
              },
            ),
        ]),
      ),
      SliverToBoxAdapter(child: _section(context, 'Traits')),
      SliverToBoxAdapter(
        child: _rounds([
          for (final trait in _Trait.values)
            _Round(
              label: trait.title,
              on: _traits.contains(trait),
              onPressed: () => setState(
                () => _traits.contains(trait)
                    ? _traits.remove(trait)
                    : _traits.add(trait),
              ),
              child: Icon(trait.icon),
            ),
        ]),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Text(
            'The traits are set on the control alone, as Settings sets them '
            'for a whole app.',
            style: TextStyle(color: secondary, fontSize: 13, height: 1.3),
          ),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final environment = GlassEnvironment.of(context);
    final sheet = environment.isRegularHeight;
    return GlassPageScaffold(
      backgroundColor: GlassColors.systemGroupedBackground,
      hidesTabBar: sheet && !environment.isRegularWidth,
      navigationBar: GlassNavigationBar(
        title: _ground.wallpaper == null
            ? Text(widget.name)
            : PhotoText(widget.name, size: 17, weight: FontWeight.w600),
        previousPageTitle: 'Components',
        backButtonDisplayMode: GlassBackButtonDisplayMode.minimal,
        trailing: galleryItems(context),
      ),
      child: _BenchScope(
        bench: this,
        child: Builder(
          builder: (context) => sheet ? _narrow(context) : _wide(context),
        ),
      ),
    );
  }
}

// The bench to the panel wherever it is built: the sheet stands on a
// navigator of its own, so a knob turned in it rebuilds the panel through
// this scope, in the same frame as the control.
class const _BenchScope({
  required final _BenchPageState bench,
  required super.child,
}) extends InheritedWidget {
  static _BenchPageState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_BenchScope>()!.bench;

  @override
  bool updateShouldNotify(_BenchScope oldWidget) => true;
}

// The band under the page's bar the control stands in, over the ground,
// with the sheet's navigator above it.
class const _StageBand() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final bench = _BenchScope.of(context);
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        child: SizedBox(
          height: bench.widget.stageHeight,
          child: bench._traited(context, bench._control()),
        ),
      ),
    );
  }
}

class const _Card({required final Widget child}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: ClipRSuperellipse(
      borderRadius: BorderRadius.circular(24),
      child: ColoredBox(
        color: _color(context, GlassColors.tertiarySystemFill),
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
}

class const _Badge({required final IconData icon}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final accent = _accent(context);
    return SizedBox.square(
      dimension: 36,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.18),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: accent),
      ),
    );
  }
}

const _roundSize = 56.0;

// A knob, a trait or a ground: a round button over its label.
class const _Round({
  required final String label,
  required final bool on,
  required final VoidCallback onPressed,
  final String? semanticLabel,
  final Widget? child,

  /// What fills the circle in place of the button's own fill, ringed
  /// while [on].
  final Widget? swatch,
}) extends StatelessWidget {
  static final _style = GlassButton.styleFrom(
    shape: const LiquidOval(),
    padding: EdgeInsets.zero,
    minimumSize: const Size.square(_roundSize),
    iconSize: 22,
  );

  @override
  Widget build(BuildContext context) {
    final accent = _accent(context);
    final Widget button = switch (swatch) {
      final swatch? => GestureDetector(
        onTap: onPressed,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: on ? accent : const Color(0x00000000),
              width: 2.5,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(3.5),
            child: ClipOval(
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _color(context, GlassColors.separator),
                    width: 0.5,
                  ),
                ),
                child: swatch,
              ),
            ),
          ),
        ),
      ),
      null when on => GlassButton.filled(
        onPressed: onPressed,
        style: _style,
        semanticLabel: semanticLabel ?? label,
        child: child!,
      ),
      null => GlassButton.gray(
        onPressed: onPressed,
        style: _style,
        semanticLabel: semanticLabel ?? label,
        child: child!,
      ),
    };
    return SizedBox(
      width: 94,
      child: Semantics(
        toggled: on,
        label: swatch == null ? null : semanticLabel ?? label,
        button: swatch != null,
        child: Column(
          children: [
            SizedBox.square(dimension: _roundSize, child: button),
            const SizedBox(height: 6),
            ExcludeSemantics(
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                  color: _color(context, GlassColors.label),
                  fontSize: 13,
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// A level the control is built at: a live preview of it at that level and
// its title, tinted while chosen.
class const _LevelCard({
  required final String title,
  required final bool selected,
  required final VoidCallback onPressed,
  required final Widget preview,
}) extends StatelessWidget {
  static final _style = GlassButton.styleFrom(
    shape: const LiquidRoundedSuperellipse(radius: 22),
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
  );

  @override
  Widget build(BuildContext context) {
    final content = SizedBox(
      width: 112,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 52,
            child: Center(
              child: IgnorePointer(
                child: ExcludeSemantics(child: ExcludeFocus(child: preview)),
              ),
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    return Semantics(
      selected: selected,
      child: selected
          ? GlassButton.tinted(
              onPressed: onPressed,
              style: _style,
              semanticLabel: 'Built as $title',
              child: content,
            )
          : GlassButton.gray(
              onPressed: onPressed,
              style: _style,
              semanticLabel: 'Built as $title',
              child: content,
            ),
    );
  }
}
