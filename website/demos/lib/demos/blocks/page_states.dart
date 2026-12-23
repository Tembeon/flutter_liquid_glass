import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
/// What a page has of its data.
sealed class const Load<T>() {}

final class const Loading<T>() extends Load<T> {}

final class const Loaded<T>(final T value) extends Load<T> {}

final class const Failed<T>() extends Load<T> {}

class const Order(
  final String title,
  final String when,
  final String price,
  final IconData icon,
  final Color color,
) {}

class const OrdersPage({
  required final Future<List<Order>> Function() fetch,
  super.key,
}) extends StatefulWidget {
  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState() extends State<OrdersPage> {
  Load<List<Order>> _orders = const Loading();

  @override
  void initState() {
    super.initState();
    unawaited(_fetch());
  }

  // #docregion fetch
  Future<void> _fetch() async {
    setState(() => _orders = const Loading());
    Load<List<Order>> orders;
    try {
      orders = Loaded(await widget.fetch());
    } on Exception {
      orders = const Failed();
    }
    if (mounted) setState(() => _orders = orders);
  }
  // #enddocregion fetch

  // #docregion page
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    backgroundColor: GlassColors.systemGroupedBackground,
    navigationBar: const GlassNavigationBar(title: Text('Orders')),
    child: GlassContentScroll(
      child: MotionContentTransition(
        transition: const ContentTransition.fade(),
        child: switch (_orders) {
          Loading() => const LoadingRows(label: 'Loading your orders'),
          Failed() => Notice(
            key: const ValueKey('failed'),
            icon: CupertinoIcons.wifi_slash,
            title: 'You are offline',
            text: 'Your orders show up here once you are connected.',
            action: 'Try again',
            onAction: _fetch,
          ),
          Loaded(value: []) => const Notice(
            key: ValueKey('empty'),
            icon: CupertinoIcons.bag,
            title: 'No orders yet',
            text: 'What you buy shows up here, from the oven to your door.',
          ),
          Loaded(:final value) => ListView(
            children: [
              GlassListSection(
                children: [
                  for (final order in value)
                    GlassListRow(
                      leading: OrderIcon(order),
                      title: Text(order.title),
                      subtitle: Text(order.when),
                      detail: Text(order.price),
                    ),
                ],
              ),
            ],
          ),
        },
      ),
    ),
  );
  // #enddocregion page
}

class const OrderIcon(final Order order, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: GlassDynamicColor.resolve(order.color, context),
      shape: BoxShape.circle,
    ),
    child: SizedBox.square(
      dimension: 36,
      child: Icon(order.icon, size: 19, color: const Color(0xFFFFFFFF)),
    ),
  );
}

// #docregion notice
/// An icon, a line that says what is up and a way on, for a page without
/// content.
class const Notice({
  required final IconData icon,
  required final String title,
  required final String text,
  final String? action,
  final VoidCallback? onAction,
  super.key,
}) extends StatefulWidget {
  @override
  State<Notice> createState() => _NoticeState();
}

class _NoticeState() extends State<Notice> {
  final _symbol = SymbolEffectMotion();

  @override
  void initState() {
    super.initState();
    _symbol.add(_symbol.clock.now, const BounceSymbolEffect());
  }

  @override
  Widget build(BuildContext context) {
    final colors = GlassTheme.colorsOf(context);
    TextStyle style(GlassTextRole role) =>
        GlassTheme.textStyleOf(context, role);
    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: SafeArea(
            minimum: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                MotionSymbol(
                  motion: _symbol,
                  child: Icon(
                    widget.icon,
                    size: 52,
                    color: colors.secondaryLabel,
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  container: true,
                  liveRegion: true,
                  header: true,
                  child: Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    style: style(GlassTextRole.title2).copyWith(
                      color: colors.label,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.text,
                  textAlign: TextAlign.center,
                  style: style(GlassTextRole.subheadline)
                      .copyWith(color: colors.secondaryLabel),
                ),
                if (widget.action case final action?) ...[
                  const SizedBox(height: 20),
                  GlassButton.filled(
                    onPressed: widget.onAction,
                    child: Text(action),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
// #enddocregion notice

// #docregion loading
/// Rows as tall as the ones to come, with a soft wave running down them.
class const LoadingRows({required final String label, super.key})
    extends StatelessWidget {
  static const _titles = [0.62, 0.45, 0.7, 0.52, 0.38, 0.58];

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: label,
    liveRegion: true,
    excludeSemantics: true,
    child: ListView(
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        GlassListSection(
          children: [
            for (final (row, width) in _titles.indexed)
              GlassListRow(
                leading: SizedBox(width: 36, child: Bone(row: row, height: 36)),
                title: Bone(row: row, width: width),
                subtitle: Bone(row: row, width: width * 0.6),
              ),
          ],
        ),
      ],
    ),
  );
}

/// A gray bar in place of a line of text, as tall as the line would be.
class const Bone({
  required final int row,

  /// The share of the line it takes.
  final double width = 1,
  final double height = 11,
  super.key,
}) extends StatefulWidget {
  @override
  State<Bone> createState() => _BoneState();
}

class _BoneState() extends State<Bone> {
  /// Runs from the start of the motion clock, so the bones of a row breathe
  /// together and each row a little after the one above.
  static const _breath = MotionKeyframes<double>(
    duration: 1.6,
    stops: [KeyframeStop(0, 1), KeyframeStop(0.5, 0.35), KeyframeStop(1, 1)],
    repeatCount: double.infinity,
  );

  late final _opacity = KeyframeValue(
    keyframes: _breath,
    startTime: widget.row * 0.12,
  );

  @override
  Widget build(BuildContext context) {
    final bar = FractionallySizedBox(
      widthFactor: widget.width,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: GlassDynamicColor.resolve(GlassColors.systemFill, context),
          shape: const StadiumBorder(),
        ),
        child: SizedBox(height: widget.height),
      ),
    );
    return Stack(
      alignment: AlignmentDirectional.centerStart,
      children: [
        const Text(''),
        if (GlassTraits.of(context).reduceMotion)
          bar
        else
          VisibleTickerMode(
            child: MotionTransition(opacity: _opacity, child: bar),
          ),
      ],
    );
  }
}
// #enddocregion loading
// #enddocregion

/// The first try finds no network, the second one the orders.
class const _Bakery() extends StatefulWidget {
  @override
  State<_Bakery> createState() => _BakeryState();
}

class _BakeryState() extends State<_Bakery> {
  var _online = false;

  Future<List<Order>> _fetch() async {
    final online = _online;
    _online = true;
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!online) throw Exception('no network');
    return const [
      Order(
        'Rye loaf and four buns',
        'Tomorrow, 8:00',
        '14.20',
        CupertinoIcons.clock_fill,
        GlassColors.systemOrange,
      ),
      Order(
        'Lemon tart',
        'Yesterday',
        '26.00',
        CupertinoIcons.gift_fill,
        GlassColors.systemPink,
      ),
      Order(
        'Sourdough starter',
        '12 May',
        '6.50',
        CupertinoIcons.drop_fill,
        GlassColors.systemTeal,
      ),
      Order(
        'Six croissants',
        '4 May',
        '15.00',
        CupertinoIcons.moon_fill,
        GlassColors.systemIndigo,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) => OrdersPage(fetch: _fetch);
}

const demo = Demo(child: _Bakery(), frame: DemoFrame.phone);
