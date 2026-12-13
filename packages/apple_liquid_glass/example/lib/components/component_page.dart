import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/backdrop.dart';
import 'package:apple_liquid_glass_example/gallery_bar.dart';
import 'package:flutter/widgets.dart';

/// The page of one component, the same for every one of them: what it is
/// in a line, the component itself on a stage, the knobs that turn its own
/// parameters, and a few things to make with it.
class const ComponentPage({
  /// The class or function the page is about, as an app writes it.
  required final String name,

  /// What the component is, in a sentence.
  required final String summary,

  /// The component, as the knobs have it; null where it only shows in
  /// use, as a list or a sheet does.
  final Widget? stage,

  /// The photo the stage lies on, for a component of glass, or null for the
  /// page's own grouped card.
  final Wallpaper? backdrop,
  final double stageHeight = 190,

  /// Rows that set the component's parameters ([ToggleKnob], [ChoiceKnob],
  /// [AmountKnob]).
  final List<Widget> knobs = const [],

  /// The component through the library's customization levels, each an
  /// [Idea]: a style, a look that keeps some public parts and draws the
  /// others, a raw core with a look of its own, another size through its
  /// metrics.
  final List<Widget> yours = const [],

  /// The component's measured laws to play with, each an [Idea] whose
  /// note says what was measured.
  final List<Widget> laws = const [],

  /// Whether the page shows the stage under the system's traits: the
  /// largest accessibility text size, Bold Text with Increase Contrast, and
  /// dark.
  final bool accessible = false,

  /// What can be made with the component ([Idea]).
  final List<Widget> ideas = const [],

  /// More of the page as slivers, after the ideas: a list that animates its
  /// rows needs one of its own.
  final List<Widget> slivers = const [],
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final secondary = GlassDynamicColor.resolve(
      GlassColors.secondaryLabel,
      context,
    );
    return GlassPageScaffold(
      backgroundColor: GlassColors.systemGroupedBackground,
      navigationBar: GlassNavigationBar(
        title: Text(name),
        previousPageTitle: 'Components',
        backButtonDisplayMode: GlassBackButtonDisplayMode.minimal,
        trailing: galleryItems(context),
      ),
      child: GlassContentScroll(
        child: CustomScrollView(
          slivers: [
            SliverSafeArea(
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                      child: Text(
                        summary,
                        style: TextStyle(
                          color: secondary,
                          fontSize: 16,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ),
                  if (stage case final stage?)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Stage(
                          backdrop: backdrop,
                          height: stageHeight,
                          child: stage,
                        ),
                      ),
                    ),
                  if (knobs.isNotEmpty)
                    SliverToBoxAdapter(
                      child: GlassListSection(
                        header: const Text('Try it'),
                        children: knobs,
                      ),
                    ),
                  if (yours.isNotEmpty)
                    const SliverToBoxAdapter(child: _Heading('Make it yours')),
                  for (final idea in yours) SliverToBoxAdapter(child: idea),
                  if (laws.isNotEmpty)
                    const SliverToBoxAdapter(child: _Heading('Behavior')),
                  for (final law in laws) SliverToBoxAdapter(child: law),
                  if (accessible && stage != null) ...[
                    const SliverToBoxAdapter(child: _Heading('Accessibility')),
                    SliverToBoxAdapter(
                      child: _UnderTraits(
                        backdrop: backdrop,
                        height: stageHeight,
                        child: stage!,
                      ),
                    ),
                  ],
                  if (ideas.isNotEmpty)
                    const SliverToBoxAdapter(child: _Heading('Ideas')),
                  for (final idea in ideas) SliverToBoxAdapter(child: idea),
                  ...slivers,
                  const SliverToBoxAdapter(child: SizedBox(height: 32)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class const _Heading(final String text) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
    child: Text(
      text,
      style: TextStyle(
        color: GlassDynamicColor.resolve(GlassColors.label, context),
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
    ),
  );
}

/// Where a component stands to be looked at: a photo, for glass to have
/// something under it, or a card of the page's grouped color.
class const Stage({
  required final Widget child,
  final Wallpaper? backdrop,
  final double? height = 190,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ClipRSuperellipse(
    borderRadius: BorderRadius.circular(28),
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: height ?? 0),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: switch (backdrop) {
              final photo? => Image(image: photo.image, fit: BoxFit.cover),
              null => ColoredBox(
                color: GlassDynamicColor.resolve(
                  GlassColors.secondarySystemGroupedBackground,
                  context,
                ),
              ),
            },
          ),
          Padding(padding: const EdgeInsets.all(20), child: child),
        ],
      ),
    ),
  );
}

/// A knob that turns one thing on or off.
class const ToggleKnob(
  final String label, {
  required final bool value,
  required final ValueChanged<bool> onChanged,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassListRow(
    title: Text(label),
    accessories: [
      GlassListAccessory.custom(
        GlassSwitch(
          value: value,
          semanticLabel: label,
          onChanged: onChanged,
        ),
      ),
    ],
    onPressed: () => onChanged(!value),
  );
}

/// A knob that picks one of a few values.
class const ChoiceKnob<T extends Object>(
  final String label, {
  required final T value,

  /// Each value and what it is called.
  required final Map<T, String> options,
  required final ValueChanged<T> onChanged,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassListRow(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(
            color: GlassDynamicColor.resolve(
              GlassColors.secondaryLabel,
              context,
            ),
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 6),
        GlassSegmentedControl<T>(
          segments: [
            for (final MapEntry(:key, value: name) in options.entries)
              GlassSegment(value: key, label: Text(name)),
          ],
          groupValue: value,
          semanticLabel: label,
          onChanged: onChanged,
        ),
      ],
    ),
  );
}

/// A knob that sets an amount.
class const AmountKnob(
  final String label, {
  required final double value,
  required final ValueChanged<double> onChanged,
  final double min = 0,
  final double max = 1,
  final int ticks = 0,

  /// The amount as the row shows it; the rounded value by default.
  final String Function(double value)? shows,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassListRow(
    child: Row(
      children: [
        SizedBox(width: 92, child: Text(label)),
        Expanded(
          child: GlassSlider(
            value: value,
            min: min,
            max: max,
            ticks: ticks,
            semanticLabel: label,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            shows?.call(value) ?? '${value.round()}',
            textAlign: TextAlign.end,
            style: TextStyle(
              color: GlassDynamicColor.resolve(
                GlassColors.secondaryLabel,
                context,
              ),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    ),
  );
}

/// Something to make with a component: what it is, in a line, and the
/// thing itself. A [flush] child brings its own side margins, as a list
/// section does.
class const Idea(
  final String title,
  final String note, {
  required final Widget child,
  final bool flush = false,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18),
    child: Column(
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
                  color: GlassDynamicColor.resolve(GlassColors.label, context),
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                note,
                style: TextStyle(
                  color: GlassDynamicColor.resolve(
                    GlassColors.secondaryLabel,
                    context,
                  ),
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
    ),
  );
}

// The stage again under the traits an app must hold up under: the largest
// accessibility text size, Bold Text with Increase Contrast, and dark.
class const _UnderTraits({
  required final Widget child,
  required final Wallpaper? backdrop,
  required final double height,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    Widget under(String title, String note, MediaQueryData data) => Idea(
      title,
      note,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: MediaQuery(
          data: data,
          child: Stage(backdrop: backdrop, height: height, child: child),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        under(
          'The largest text size',
          'Accessibility XXXL, as Dynamic Type sets it.',
          media.copyWith(textScaler: const TextScaler.linear(3.12)),
        ),
        under(
          'Bold Text and Increase Contrast',
          'Both on, as Settings turns them.',
          media.copyWith(boldText: true, highContrast: true),
        ),
        under(
          'Dark',
          'The dark appearance.',
          media.copyWith(platformBrightness: Brightness.dark),
        ),
      ],
    );
  }
}
