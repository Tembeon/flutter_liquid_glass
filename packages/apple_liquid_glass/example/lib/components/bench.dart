import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/backdrop.dart';
import 'package:apple_liquid_glass_example/gallery_bar.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

/// One level a control is built at on a [BenchPage]: its name and what
/// of the library it takes there.
@immutable
final class BenchLevel {
  const BenchLevel(this.name, this.note);

  final String name;
  final String note;
}

/// What a [BenchPage] builds its control with: the level, and whether
/// X-ray outlines the control's parts.
typedef BenchBuilder = Widget Function(
  BuildContext context,
  BenchLevel level,
  bool xray,
);

/// A parameter of a [BenchPage]'s control that the panel sets.
sealed class BenchKnob {
  const BenchKnob(this.label);

  /// What the knob sets, in a few words.
  final String label;
}

/// A knob that turns one thing on or off: a round button that fills while
/// it is on, its [label] under it.
final class BenchToggle extends BenchKnob {
  const BenchToggle(
    super.label, {
    required this.icon,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  final IconData icon;
  final bool value;
  final ValueChanged<bool> onChanged;

  /// The knob's name for a screen reader, where [label] shortens it.
  final String? semanticLabel;
}

/// A knob that picks one of a few values, as a segmented control.
final class BenchChoice<T extends Object> extends BenchKnob {
  const BenchChoice(
    super.label, {
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;

  /// Each value and what it is called.
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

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

/// A measured law of a [BenchPage]'s control, as a card: what it does in a
/// line, and a button that sets the control up to show it.
class BenchNote extends StatelessWidget {
  const BenchNote(
    this.title,
    this.note, {
    required this.icon,
    this.action,
    this.onAction,
    super.key,
  });

  final String title;
  final String note;
  final IconData icon;

  /// What the button that sets the control up says, or null for none.
  final String? action;
  final VoidCallback? onAction;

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
/// built at (each a live preview of the control), the page's own [knobs],
/// the parts under X-ray, its measured laws ([notes]), the ground it stands
/// on, and the system's traits, which the bench sets on the control alone.
class BenchPage extends StatefulWidget {
  const BenchPage({
    required this.name,
    required this.summary,
    required this.levels,
    required this.builder,
    this.knobs = const [],
    this.notes = const [],
    this.legend = const [],
    this.stageHeight = 180,
    this.onReset,
    super.key,
  });

  /// The band the control stands in.
  static const stageKey = ValueKey<String>('bench stage');

  /// The class the page is about, as an app writes it.
  final String name;

  /// What the component is, in a sentence.
  final String summary;

  final List<BenchLevel> levels;
  final BenchBuilder builder;
  final List<BenchKnob> knobs;

  /// The control's measured laws, each a [BenchNote].
  final List<Widget> notes;

  /// The parts X-ray names, as (color, class, what replaces it).
  final List<(Color, String, String)> legend;

  /// The height of the band the control stands in on a phone.
  final double stageHeight;

  /// Sets the page's own knobs back, when the bar's Reset sets the bench's.
  final VoidCallback? onReset;

  @override
  State<BenchPage> createState() => _BenchPageState();
}

enum _Trait {
  reduceMotion('Reduce Motion', CupertinoIcons.slowmo),
  boldText('Bold Text', CupertinoIcons.bold),
  contrast('Contrast', CupertinoIcons.circle_lefthalf_fill),
  largeText('Largest text', CupertinoIcons.textformat_size),
  dark('Dark', CupertinoIcons.moon_fill),
  rtl('Right to left', CupertinoIcons.text_alignright);

  const _Trait(this.title, this.icon);

  final String title;
  final IconData icon;
}

enum _Ground {
  plain('Plain', null),
  alpine('Alpine', Wallpaper.alpine),
  aurora('Aurora', Wallpaper.aurora),
  city('City', Wallpaper.city);

  const _Ground(this.title, this.wallpaper);

  final String title;
  final Wallpaper? wallpaper;
}

Color _color(BuildContext context, GlassDynamicColor color) =>
    GlassDynamicColor.resolve(color, context);

Color _accent(BuildContext context) => GlassDynamicColor.resolve(
  GlassTheme.primaryColorOf(context) ?? GlassColors.systemBlue,
  context,
);

class _BenchPageState extends State<BenchPage> {
  late BenchLevel _level = widget.levels.first;
  bool _xray = false;
  _Ground _ground = _Ground.plain;
  final Set<_Trait> _traits = {};

  // The tallest the sheet stands: up to the band the control stands in.
  late final _belowStage = GlassSheetDetent.custom(
    (maximum) => maximum - widget.stageHeight,
    identifier: 'below the stage',
  );

  void _reset() {
    setState(() {
      _level = widget.levels.first;
      _xray = false;
      _ground = _Ground.plain;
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
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: KeyedSubtree(
        key: BenchPage.stageKey,
        child: Builder(
          builder: (context) => widget.builder(context, _level, _xray),
        ),
      ),
    ),
  );

  Route<void> _sheet(BuildContext context) => glassSheetRoute<void>(
    context,
    sizing: GlassSheetSizing.form,
    placement: GlassSheetPlacement.trailing,
    detents: [
      // The bar's 44 point buttons in the middle of the capsule, 16 points
      // clear above and below, its corners concentric with theirs.
      const GlassSheetDetent.height(16 + 44 + 16),
      GlassSheetDetent.medium,
      _belowStage,
    ],
    initialDetent: GlassSheetDetent.medium,
    largestUndimmedDetent: _belowStage,
    showDragHandle: true,
    isDismissible: false,
    semanticLabel: 'Customize',
    builder: (context) => GlassPageScaffold(
      navigationBar: _BenchScope.of(context)._bar(),
      child: GlassContentScroll(
        child: CustomScrollView(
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
      GlassBarButton(
        icon: const Icon(CupertinoIcons.viewfinder),
        semanticLabel: 'X-ray',
        selected: _xray,
        onPressed: _toggleXray,
      ),
    ],
  );

  Widget _narrow(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _traited(context, Builder(builder: _groundOf)),
      PresentationContext(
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

  List<Widget> _panel(BuildContext context) {
    final secondary = _color(context, GlassColors.secondaryLabel);
    final choices = widget.knobs.whereType<BenchChoice<Object>>();
    final toggles = widget.knobs.whereType<BenchToggle>();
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
                name: level.name,
                selected: level == _level,
                onPressed: () => setState(() => _level = level),
                preview: Builder(
                  builder: (context) => widget.builder(context, level, false),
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
      if (widget.knobs.isNotEmpty) ...[
        SliverToBoxAdapter(child: _section(context, 'Try it')),
        for (final choice in choices)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 6),
                    child: Text(
                      choice.label,
                      style: TextStyle(color: secondary, fontSize: 13),
                    ),
                  ),
                  choice._build(),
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
      if (_xray && widget.legend.isNotEmpty) ...[
        SliverToBoxAdapter(child: _section(context, 'Parts')),
        SliverToBoxAdapter(
          child: _Card(
            child: Column(
              children: [
                for (final (index, (color, part, replaced))
                    in widget.legend.indexed)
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
                                border: Border.all(color: color, width: 2),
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
                                part,
                                style: TextStyle(
                                  color: _color(context, GlassColors.label),
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                replaced,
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
      SliverToBoxAdapter(child: _section(context, 'Ground')),
      SliverToBoxAdapter(
        child: _rounds([
          for (final ground in _Ground.values)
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
      hidesTabBar: sheet,
      navigationBar: GlassNavigationBar(
        title: Text(widget.name),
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
class _BenchScope extends InheritedWidget {
  const _BenchScope({required this.bench, required super.child});

  final _BenchPageState bench;

  static _BenchPageState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_BenchScope>()!.bench;

  @override
  bool updateShouldNotify(_BenchScope oldWidget) => true;
}

// The band under the page's bar the control stands in, over the ground,
// with the sheet's navigator above it.
class _StageBand extends StatelessWidget {
  const _StageBand();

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

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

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

class _Badge extends StatelessWidget {
  const _Badge({required this.icon});

  final IconData icon;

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
class _Round extends StatelessWidget {
  const _Round({
    required this.label,
    required this.on,
    required this.onPressed,
    this.semanticLabel,
    this.child,
    this.swatch,
  });

  final String label;
  final bool on;
  final VoidCallback onPressed;
  final String? semanticLabel;
  final Widget? child;

  /// What fills the circle in place of the button's own fill, ringed
  /// while [on].
  final Widget? swatch;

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
// its name, tinted while chosen.
class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.name,
    required this.selected,
    required this.onPressed,
    required this.preview,
  });

  final String name;
  final bool selected;
  final VoidCallback onPressed;
  final Widget preview;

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
          Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
    return Semantics(
      selected: selected,
      child: selected
          ? GlassButton.tinted(
              onPressed: onPressed,
              style: _style,
              semanticLabel: 'Built as $name',
              child: content,
            )
          : GlassButton.gray(
              onPressed: onPressed,
              style: _style,
              semanticLabel: 'Built as $name',
              child: content,
            ),
    );
  }
}
