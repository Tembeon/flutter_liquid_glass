import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass_example/kinesis/demos/interactions.dart';
import 'package:apple_liquid_glass_example/kinesis/demos/layout.dart';
import 'package:apple_liquid_glass_example/kinesis/demos/presentations.dart';
import 'package:apple_liquid_glass_example/kinesis/demos/release.dart';
import 'package:apple_liquid_glass_example/kinesis/demos/scroll.dart';
import 'package:apple_liquid_glass_example/kinesis/demos/springs.dart';
import 'package:apple_liquid_glass_example/kinesis/demos/symbols.dart';
import 'package:apple_liquid_glass_example/kinesis/demos/text.dart';
import 'package:apple_liquid_glass_example/kinesis/demos/timelines.dart';
import 'package:apple_liquid_glass_example/kinesis/demos/visibility.dart';
import 'package:apple_liquid_glass_example/kinesis/demos/zones.dart';
import 'package:apple_liquid_glass_example/kinesis/kit.dart';
import 'package:flutter/widgets.dart';

@immutable
final class const Demo(
  final String title,
  final String summary,
  final WidgetBuilder builder,
) {}

@immutable
final class const DemoGroup(final String title, final List<Demo> demos) {}

final List<DemoGroup> demoGroups = [
  DemoGroup('Motion', [
    Demo(
      'Springs',
      'withSpring, timing curves, values of any type, Reduce Motion',
      (_) => const SpringsDemo(),
    ),
    Demo(
      'Keyframes and animators',
      'MotionKeyframes, KeyframeValue, MotionAnimator',
      (_) => const TimelinesDemo(),
    ),
    Demo(
      'Release',
      'Projection, RubberBand, PagingPhysics, ScrollDeceleration',
      (_) => const ReleaseDemo(),
    ),
  ]),
  DemoGroup('Text and symbols', [
    Demo(
      'Text',
      'MotionNumericText, MotionText, MotionContentTransition',
      (_) => const TextDemo(),
    ),
    Demo(
      'Symbol effects',
      'MotionSymbol with bounce, pulse, wiggle and the rest',
      (_) => const SymbolsDemo(),
    ),
  ]),
  DemoGroup('Layout', [
    Demo(
      'Layout changes',
      'MotionLayout and SliverMotionList',
      (_) => const LayoutDemo(),
    ),
    Demo('Scroll', 'MotionScroll, ScrollToTopCurve', (_) => const ScrollDemo()),
    Demo(
      'Visibility and caret',
      'MotionVisibility, CaretBlinkMotion',
      (_) => const VisibilityDemo(),
    ),
  ]),
  DemoGroup('Input', [
    Demo(
      'Interactions',
      'InputRegion with press, tap, long press, drag and more',
      (_) => const InteractionsDemo(),
    ),
    Demo(
      'Input zones',
      'InputZones: many targets under one finger',
      (_) => const ZonesDemo(),
    ),
  ]),
  DemoGroup('Overlays', [
    Demo(
      'Presentations',
      'PresentationRoute, PresentationPortal, a sheet the finger dismisses',
      (_) => const PresentationsDemo(),
    ),
  ]),
];

class const KinesisGallery({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'kinesis',
    color: Palette.light.accent,
    debugShowCheckedModeBanner: false,
    onGenerateRoute: (settings) => PageRouteBuilder<void>(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) =>
          const CatalogPage(),
    ),
    builder: (context, child) =>
        FrameCadenceScope(child: _Ambient(child: child!)),
  );
}

class const _Ambient({required final Widget child}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
    style: TextStyles.body.copyWith(color: Palette.of(context).label),
    child: child,
  );
}

class DemoRoute(final Demo demo) extends PresentationPageRoute<void> {
  this : super(settings: RouteSettings(name: demo.title));

  @override
  late final Presentation<void, Presented> presentation =
      Presentation<void, PageSlide>(
        motion: (environment) => PageSlide(clock: environment.clock),
        dismiss: DismissPolicy.allButOutside,
        dim: (motion) => 0.15 * motion.opacity,
        semanticsLabel: demo.title,
        builder: (context, motion) => MotionTransition(
          pose: motion.pose,
          child: DemoTitle(title: demo.title, child: demo.builder(context)),
        ),
      );
}

final class PageSlide({super.clock}) extends PresentedProgress {
  this
    : super(
        openAnimation: const Spring(duration: 0.45),
        restDistance: () => 1e-3,
      );

  late final MotionSelection<MotionPose> pose = select(
    (m) => MotionPose(offsetFraction: Offset(1 - m.progress, 0)),
  );
}

class const CatalogPage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return ColoredBox(
      color: palette.background,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: pageInsets(context, top: 28),
          children: [
            const Text('kinesis', style: TextStyles.title),
            const SizedBox(height: 8),
            Text(
              'Springs that keep their speed, gestures as plain logic, '
              'presentations, and time a test can replay. Each page shows '
              'one part of the library with the least code that uses it.',
              style: TextStyles.body.copyWith(color: palette.secondaryLabel),
            ),
            for (final group in demoGroups) ...[
              const SizedBox(height: 28),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 4),
                child: Text(
                  group.title,
                  style: TextStyles.label.copyWith(
                    color: palette.secondaryLabel,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Card(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final (index, demo) in group.demos.indexed) ...[
                      if (index > 0)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: 16),
                          child: SizedBox(
                            height: 1,
                            child: ColoredBox(color: palette.separator),
                          ),
                        ),
                      _DemoRow(demo),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class const _DemoRow(final Demo demo) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Tappable(
      onTap: () => Navigator.of(context).push(DemoRoute(demo)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(demo.title, style: TextStyles.label),
                  const SizedBox(height: 2),
                  Text(
                    demo.summary,
                    style: TextStyles.caption.copyWith(
                      color: palette.secondaryLabel,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Chevron(color: palette.secondaryLabel),
          ],
        ),
      ),
    );
  }
}
