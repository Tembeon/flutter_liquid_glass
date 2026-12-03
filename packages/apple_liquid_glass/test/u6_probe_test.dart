// WIP evidence for bars-on-public-islands U6, not to merge: the cost of a
// toolbar drawn on the public island API (an app's GlassToolbar: a container
// of toolbar variant, an island per item, a union per capsule, items in a
// MotionLayout) against GlassToolbar itself, on the cost harness. A proxy:
// the bar on islands would draw these bodies and more. Lines print as PROBE.
@Tags(['macos_pixels'])
library;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart'
    show debugLiquidGlassReadsCopies;

import 'conformance/harness.dart';

typedef Capsule = (String union, List<String> items, {bool tinted});

enum Change { delayedToolbar, toolbar, bare }

class ProxyToolbar extends StatefulWidget implements PreferredSizeWidget {
  const ProxyToolbar({
    required this.leading,
    required this.trailing,
    this.oneContainer = false,
    this.text = true,
    this.unions = true,
    this.slides = true,
    this.interactive = true,
    this.change = Change.delayedToolbar,
    super.key,
  });

  final bool text;
  final bool unions;
  final bool slides;
  final bool interactive;
  final Change change;

  final List<Capsule> leading;
  final List<Capsule> trailing;
  final bool oneContainer;

  @override
  Size get preferredSize => const Size.fromHeight(48 + 28);

  @override
  State<ProxyToolbar> createState() => ProxyToolbarState();
}

class ProxyToolbarState extends State<ProxyToolbar> {
  late List<Capsule> leading = widget.leading;
  late List<Capsule> trailing = widget.trailing;

  void show(List<Capsule> l, List<Capsule> t) {
    void apply() => setState(() {
      leading = l;
      trailing = t;
    });
    switch (widget.change) {
      case Change.delayedToolbar:
        withGlassContainerAnimation(
          apply,
          change: const GlassContainerChange(
            variant: GlassContainerVariant.toolbar,
            delay: 0.05,
          ),
        );
      case Change.toolbar:
        withGlassContainerAnimation(
          apply,
          change: const GlassContainerChange(
            variant: GlassContainerVariant.toolbar,
          ),
        );
      case Change.bare:
        apply();
    }
  }

  List<Widget> _side(List<Capsule> capsules) => [
    for (final (index, (union, items, :tinted)) in capsules.indexed) ...[
      if (index > 0) SizedBox(key: ValueKey('gap-$union'), width: 12),
      for (final id in items)
        GlassIsland(
          key: ValueKey(id),
          id: id,
          union: widget.unions ? union : null,
          interactive: widget.interactive,
          glass: tinted
              ? const Glass.regular(tint: Color(0xFF0A84FF))
              : const Glass.regular(),
          child: SizedBox(
            width: 44,
            height: 48,
            child: widget.text ? Center(child: Text(id, maxLines: 1)) : null,
          ),
        ),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom + 28;
    Widget row(List<Capsule> capsules) => widget.slides
        ? MotionLayout(
            layoutBuilder: (context, children) =>
                Row(mainAxisSize: MainAxisSize.min, children: children),
            children: _side(capsules),
          )
        : Row(mainAxisSize: MainAxisSize.min, children: _side(capsules));
    final body = widget.oneContainer
        ? GlassContainer(
            spacing: 12,
            variant: GlassContainerVariant.toolbar,
            child: Row(
              children: [row(leading), const Spacer(), row(trailing)],
            ),
          )
        : Row(
            children: [
              GlassContainer(
                spacing: 12,
                variant: GlassContainerVariant.toolbar,
                child: row(leading),
              ),
              const Spacer(),
              GlassContainer(
                spacing: 12,
                variant: GlassContainerVariant.toolbar,
                child: row(trailing),
              ),
            ],
          );
    return Padding(
      padding: EdgeInsets.fromLTRB(28, 0, 28, bottom),
      child: SizedBox(height: 48, child: body),
    );
  }
}

final class _Worst {
  var _passes = 0;
  var _reads = 0;
  var _filters = 0;
  var _pictures = 0;
  var _layers = 0;

  void _hear(LiquidGlassFrameReport report) {
    if (!report.planned) return;
    if (report.passes > _passes) _passes = report.passes;
    if (report.reads.length > _reads) _reads = report.reads.length;
    if (report.filtersBuilt > _filters) _filters = report.filtersBuilt;
    if (report.picturesRecorded > _pictures) {
      _pictures = report.picturesRecorded;
    }
    if (report.layersReplayed > _layers) _layers = report.layersReplayed;
  }

  void listen() => LiquidGlassFrameReports.addListener(_hear);

  void stop() => LiquidGlassFrameReports.removeListener(_hear);

  String take() {
    final cost = '$_passes $_reads $_filters $_pictures $_layers';
    _passes = _reads = _filters = _pictures = _layers = 0;
    return cost;
  }
}

final class _Diag {
  LiquidGlassFrameReport? worst;

  void _hear(LiquidGlassFrameReport report) {
    if (!report.planned) return;
    if (worst == null || report.passes > worst!.passes) worst = report;
  }

  void listen() => LiquidGlassFrameReports.addListener(_hear);

  void stop() => LiquidGlassFrameReports.removeListener(_hear);

  String take() {
    final text = '${worst ?? 'none'}';
    worst = null;
    return text;
  }
}

Widget _sceneApp(Widget home) => WidgetsApp(
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) =>
      GlassScope(renderer: const LiquidGlassRenderer(), child: child!),
  home: home,
);

Widget _list() => GlassContentScroll(
  child: ListView(
    children: [
      for (var i = 0; i < 30; i++)
        GlassListRow(title: Text('Row $i'), onPressed: () {}),
    ],
  ),
);

GlassBarItem _barItem(String name) => GlassBarItem(
  key: ValueKey(name),
  icon: const SizedBox.square(dimension: 22),
  semanticLabel: name,
  onPressed: () {},
);

final _out = <String>[];

String _brief(LiquidGlassReadReport read) =>
    '${read.source.name}/n${read.nesting}/p${read.passes}/g${read.glassCount}';

void main() {
  setUp(() {
    MotionClock.debugReset();
    debugLiquidGlassReadsCopies = true;
  });

  tearDownAll(() {
    for (final line in _out) {
      debugPrint('PROBE $line');
    }
  });

  for (final one in [false, true]) {
    testWidgets('proxy rest and pressed, one container: $one', (tester) async {
      final worst = _Worst()..listen();
      try {
        usePhone(tester);
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            builder: (context, _) => glassRoot(
              Brightness.light,
              ColoredBox(
                color: const Color(0xFFFFFFFF),
                child: Center(
                  child: SizedBox(
                    width: 402,
                    height: 200,
                    child: GlassPageScaffold(
                      toolbar: ProxyToolbar(
                        oneContainer: one,
                        leading: const [
                          ('l', ['Edit'], tinted: false),
                        ],
                        trailing: const [
                          ('t', ['Done'], tinted: true),
                        ],
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
              renderer: const LiquidGlassRenderer(),
            ),
          ),
        );
        await settle(tester);
        _out.add('proxy(one=$one) rest ${worst.take()}');
        final press = await tester.startGesture(
          tester.getCenter(find.text('Edit')),
        );
        await settle(tester, 20);
        final lifted = [
          for (final element in find.byType(GlassSurface).evaluate())
            if ((element.widget as GlassSurface).frame?.value case final frame?)
              frame.scaleX,
        ].fold<double>(1, (a, b) => a > b ? a : b);
        _out.add(
          'proxy(one=$one) pressed ${worst.take()} (largest scaleX $lifted)',
        );
        await press.up();
        await settle(tester);
      } finally {
        worst.stop();
        await tester.pumpWidget(const SizedBox());
        await settle(tester, 30);
      }
    });

    testWidgets('proxy swap and hide, one container: $one', (tester) async {
      final worst = _Worst()..listen();
      try {
        usePhone(tester);
        const lead = [
          ('trash', ['trash'], tinted: false),
        ];
        const trail = [
          ('compose', ['compose'], tinted: false),
        ];
        await tester.pumpWidget(
          _sceneApp(
            GlassPageScaffold(
              toolbar: ProxyToolbar(
                oneContainer: one,
                leading: lead,
                trailing: trail,
              ),
              child: _list(),
            ),
          ),
        );
        await settle(tester);
        _out.add('proxy(one=$one) scene rest ${worst.take()}');
        final bar = tester.state<ProxyToolbarState>(find.byType(ProxyToolbar));
        bar.show(
          [
            ...lead,
            ('folder', ['folder'], tinted: false),
          ],
          [
            ('reply', ['reply', 'share', 'heart'], tinted: false),
            ...trail,
          ],
        );
        await settle(tester);
        _out.add('proxy(one=$one) swap in ${worst.take()}');
        bar.show(lead, trail);
        await settle(tester);
        _out.add('proxy(one=$one) swap back ${worst.take()}');
        bar.show(const [], const []);
        await settle(tester);
        _out.add('proxy(one=$one) hide ${worst.take()}');
      } finally {
        worst.stop();
        await tester.pumpWidget(const SizedBox());
        await settle(tester, 30);
      }
    });
  }

  for (final (one, text, unions, rm) in [
    (true, false, true, false),
    (true, true, false, false),
    (true, true, true, true),
    (true, false, false, true),
    (false, false, false, true),
  ]) {
    testWidgets('attribution one=$one text=$text unions=$unions rm=$rm', (
      tester,
    ) async {
      final worst = _Worst()..listen();
      final tag = 'attr(one=$one text=$text unions=$unions rm=$rm)';
      try {
        usePhone(tester);
        const lead = [
          ('trash', ['trash'], tinted: false),
        ];
        const trail = [
          ('compose', ['compose'], tinted: false),
        ];
        await tester.pumpWidget(
          MotionTraitsOverride(
            traits: MotionTraits(reduceMotion: rm),
            child: _sceneApp(
              GlassPageScaffold(
                toolbar: ProxyToolbar(
                  oneContainer: one,
                  text: text,
                  unions: unions,
                  leading: lead,
                  trailing: trail,
                ),
                child: _list(),
              ),
            ),
          ),
        );
        await settle(tester);
        _out.add('$tag scene rest ${worst.take()}');
        final bar = tester.state<ProxyToolbarState>(find.byType(ProxyToolbar));
        bar.show(
          [
            ...lead,
            ('folder', ['folder'], tinted: false),
          ],
          [
            ('reply', ['reply', 'share', 'heart'], tinted: false),
            ...trail,
          ],
        );
        await settle(tester);
        _out.add('$tag swap in ${worst.take()}');
        bar.show(lead, trail);
        await settle(tester);
        _out.add('$tag swap back ${worst.take()}');
        bar.show(const [], const []);
        await settle(tester);
        _out.add('$tag hide ${worst.take()}');
      } finally {
        worst.stop();
        await tester.pumpWidget(const SizedBox());
        await settle(tester, 30);
      }
    });
  }

  for (final rm in [false, true]) {
    for (final n in [1, 2, 3]) {
      testWidgets('hide of $n bodies rm=$rm', (tester) async {
        final worst = _Worst()..listen();
        final tag = 'hide n=$n rm=$rm (one container, no text, no union)';
        try {
          usePhone(tester);
          final trail = [
            for (var i = 0; i < n; i++) ('c$i', ['c$i'], tinted: false),
          ];
          await tester.pumpWidget(
            MotionTraitsOverride(
              traits: MotionTraits(reduceMotion: rm),
              child: _sceneApp(
                GlassPageScaffold(
                  toolbar: ProxyToolbar(
                    oneContainer: true,
                    text: false,
                    unions: false,
                    leading: const [],
                    trailing: trail,
                  ),
                  child: _list(),
                ),
              ),
            ),
          );
          await settle(tester);
          _out.add('$tag rest ${worst.take()}');
          final bar = tester.state<ProxyToolbarState>(
            find.byType(ProxyToolbar),
          );
          bar.show(const [], const []);
          await settle(tester);
          _out.add('$tag hide ${worst.take()}');
        } finally {
          worst.stop();
          await tester.pumpWidget(const SizedBox());
          await settle(tester, 30);
        }
      });
    }
  }

  for (final (unions, rm, text) in [
    (false, false, true),
    (true, false, true),
    (false, true, true),
    (false, false, false),
    (false, true, false),
  ]) {
    testWidgets('a match only: unions=$unions rm=$rm text=$text', (
      tester,
    ) async {
      final worst = _Worst()..listen();
      final tag = 'match only unions=$unions rm=$rm text=$text';
      try {
        usePhone(tester);
        const lead = [
          ('trash', ['trash'], tinted: false),
        ];
        const trail = [
          ('compose', ['compose'], tinted: false),
        ];
        await tester.pumpWidget(
          MotionTraitsOverride(
            traits: MotionTraits(reduceMotion: rm),
            child: _sceneApp(
              GlassPageScaffold(
                toolbar: ProxyToolbar(
                  oneContainer: true,
                  unions: unions,
                  text: text,
                  leading: lead,
                  trailing: trail,
                ),
                child: _list(),
              ),
            ),
          ),
        );
        await settle(tester);
        _out.add('$tag rest ${worst.take()}');
        final bar = tester.state<ProxyToolbarState>(find.byType(ProxyToolbar));
        bar.show([
          ...lead,
          ('folder', ['folder'], tinted: false),
        ], trail);
        await settle(tester);
        _out.add('$tag in ${worst.take()}');
        bar.show(lead, trail);
        await settle(tester);
        _out.add('$tag out ${worst.take()}');
        bar.show(lead, [
          ('compose', ['compose', 'share'], tinted: false),
        ]);
        await settle(tester);
        _out.add('$tag member joins ${worst.take()}');
        bar.show(lead, trail);
        await settle(tester);
        _out.add('$tag member leaves ${worst.take()}');
      } finally {
        worst.stop();
        await tester.pumpWidget(const SizedBox());
        await settle(tester, 30);
      }
    });
  }

  for (final (slides, interactive, change, pageSlot) in [
    (true, true, Change.delayedToolbar, true),
    (false, true, Change.delayedToolbar, true),
    (true, false, Change.delayedToolbar, true),
    (true, true, Change.toolbar, true),
    (true, true, Change.bare, true),
    (false, false, Change.bare, true),
    (true, true, Change.delayedToolbar, false),
    (false, false, Change.bare, false),
  ]) {
    testWidgets(
      'factor: slides=$slides interactive=$interactive change=$change '
      'pageSlot=$pageSlot',
      (tester) async {
        final worst = _Worst()..listen();
        final tag =
            'factor(slides=$slides interactive=$interactive '
            'change=${change.name} pageSlot=$pageSlot)';
        try {
          usePhone(tester);
          const lead = [
            ('trash', ['trash'], tinted: false),
          ];
          const trail = [
            ('compose', ['compose'], tinted: false),
          ];
          final toolbar = ProxyToolbar(
            oneContainer: true,
            unions: false,
            slides: slides,
            interactive: interactive,
            change: change,
            leading: lead,
            trailing: trail,
          );
          await tester.pumpWidget(
            _sceneApp(
              pageSlot
                  ? GlassPageScaffold(toolbar: toolbar, child: _list())
                  : Stack(
                      children: [
                        Positioned.fill(child: _list()),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: toolbar,
                        ),
                      ],
                    ),
            ),
          );
          await settle(tester);
          _out.add('$tag rest ${worst.take()}');
          final bar = tester.state<ProxyToolbarState>(
            find.byType(ProxyToolbar),
          );
          bar.show([
            ...lead,
            ('folder', ['folder'], tinted: false),
          ], trail);
          await settle(tester);
          _out.add('$tag match in ${worst.take()}');
          bar.show(lead, trail);
          await settle(tester);
          _out.add('$tag match out ${worst.take()}');
        } finally {
          worst.stop();
          await tester.pumpWidget(const SizedBox());
          await settle(tester, 30);
        }
      },
    );
  }

  for (final (one, unions) in [(true, true), (false, true), (true, false)]) {
    testWidgets('over the page: one=$one unions=$unions', (tester) async {
      final worst = _Worst()..listen();
      final tag = 'over the page(one=$one unions=$unions)';
      try {
        usePhone(tester);
        const lead = [
          ('trash', ['trash'], tinted: false),
        ];
        const trail = [
          ('compose', ['compose'], tinted: false),
        ];
        await tester.pumpWidget(
          _sceneApp(
            Stack(
              children: [
                Positioned.fill(child: GlassPageScaffold(child: _list())),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ProxyToolbar(
                    oneContainer: one,
                    unions: unions,
                    leading: lead,
                    trailing: trail,
                  ),
                ),
              ],
            ),
          ),
        );
        await settle(tester);
        _out.add('$tag rest ${worst.take()}');
        final bar = tester.state<ProxyToolbarState>(find.byType(ProxyToolbar));
        bar.show(
          [
            ...lead,
            ('folder', ['folder'], tinted: false),
          ],
          [
            ('reply', ['reply', 'share', 'heart'], tinted: false),
            ...trail,
          ],
        );
        await settle(tester);
        _out.add('$tag swap in ${worst.take()}');
        bar.show(lead, trail);
        await settle(tester);
        _out.add('$tag swap back ${worst.take()}');
        bar.show([
          ...lead,
          ('folder', ['folder'], tinted: false),
        ], trail);
        await settle(tester);
        _out.add('$tag match in ${worst.take()}');
        bar.show(lead, trail);
        await settle(tester);
        _out.add('$tag match out ${worst.take()}');
        bar.show(const [], const []);
        await settle(tester);
        _out.add('$tag hide ${worst.take()}');
      } finally {
        worst.stop();
        await tester.pumpWidget(const SizedBox());
        await settle(tester, 30);
      }
    });
  }

  testWidgets('diagnose over the page', (tester) async {
    final diag = _Diag()..listen();
    try {
      usePhone(tester);
      const lead = [
        ('trash', ['trash'], tinted: false),
      ];
      const trail = [
        ('compose', ['compose'], tinted: false),
      ];
      await tester.pumpWidget(
        _sceneApp(
          Stack(
            children: [
              Positioned.fill(child: GlassPageScaffold(child: _list())),
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ProxyToolbar(
                  oneContainer: true,
                  leading: lead,
                  trailing: trail,
                ),
              ),
            ],
          ),
        ),
      );
      await settle(tester);
      _out.add('DIAG rest\n${diag.take()}');
      final bar = tester.state<ProxyToolbarState>(find.byType(ProxyToolbar));
      bar.show(
        [
          ...lead,
          ('folder', ['folder'], tinted: false),
        ],
        [
          ('reply', ['reply', 'share', 'heart'], tinted: false),
          ...trail,
        ],
      );
      await settle(tester);
      _out.add('DIAG swap in\n${diag.take()}');
      bar.show(lead, trail);
      await settle(tester);
      _out.add('DIAG swap back\n${diag.take()}');
      bar.show(const [], const []);
      await settle(tester);
      _out.add('DIAG hide\n${diag.take()}');
    } finally {
      diag.stop();
      await tester.pumpWidget(const SizedBox());
      await settle(tester, 30);
    }
  });

  testWidgets('diagnose a materialize frame by frame', (tester) async {
    final lines = <String>[];
    void hear(LiquidGlassFrameReport r) {
      if (!r.planned) return;
      lines.add(
        'f${r.frame} passes ${r.passes} reads '
        '${[for (final read in r.reads) _brief(read)]}'
        ' replayed ${r.layersReplayed} notes ${r.notes}',
      );
    }

    LiquidGlassFrameReports.addListener(hear);
    try {
      usePhone(tester);
      final ids = ValueNotifier([0, 1, 2]);
      addTearDown(ids.dispose);
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => GlassScope(
            renderer: const LiquidGlassRenderer(),
            child: ColoredBox(
              color: const Color(0xFF3366CC),
              child: Center(
                child: GlassContainer(
                  spacing: 12,
                  child: ValueListenableBuilder(
                    valueListenable: ids,
                    builder: (context, ids, _) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final id in ids) ...[
                          SizedBox(width: id == 9 ? 120 : 8),
                          GlassIsland(
                            key: ValueKey(id),
                            id: id,
                            child: const SizedBox(width: 56, height: 44),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await settle(tester);
      lines.add('--- materialize in');
      ids.value = [0, 1, 2, 9];
      await settle(tester, 40);
      lines.add('--- materialize out');
      ids.value = [0, 1, 2];
      await settle(tester, 40);
    } finally {
      LiquidGlassFrameReports.removeListener(hear);
      for (final line in lines) {
        _out.add('MAT $line');
      }
    }
  });

  for (final overlay in ['none', 'container', 'group', 'hidden']) {
    testWidgets('empty glass over a scrolled list: $overlay', (tester) async {
      final worst = _Worst()..listen();
      final diag = _Diag()..listen();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      try {
        usePhone(tester);
        await tester.pumpWidget(
          _sceneApp(
            Stack(
              children: [
                Positioned.fill(
                  child: GlassPageScaffold(
                    navigationBar: const GlassNavigationBar(
                      title: Text('Title'),
                    ),
                    child: GlassContentScroll(
                      child: ListView(
                        controller: scroll,
                        children: [
                          for (var i = 0; i < 40; i++)
                            GlassListRow(
                              title: Text('Row $i'),
                              onPressed: () {},
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (overlay == 'container')
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 40,
                    height: 48,
                    child: GlassContainer(
                      spacing: 12,
                      child: SizedBox.expand(),
                    ),
                  ),
                if (overlay == 'hidden')
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 40,
                    height: 48,
                    child: GlassGroup(
                      merge: const GlassMerge.spacing(12),
                      child: GlassSurface.written(
                        frame: ValueNotifier(
                          const GlassFrame(rect: Rect.zero, opacity: 0),
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                if (overlay == 'group')
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 40,
                    height: 48,
                    child: GlassGroup(
                      merge: GlassMerge.spacing(12),
                      child: SizedBox.expand(),
                    ),
                  ),
              ],
            ),
          ),
        );
        final idle = <String>[];
        void hearIdle(LiquidGlassFrameReport r) => idle.add(
          'f${r.frame} planned ${r.planned} pictures ${r.picturesRecorded} '
          'replayed ${r.layersReplayed} repaints ${r.repaintsAsked} '
          '(late ${r.lateRepaints}) filters ${r.filtersBuilt}',
        );
        await tester.pump();
        LiquidGlassFrameReports.addListener(hearIdle);
        await settle(tester, 12);
        LiquidGlassFrameReports.removeListener(hearIdle);
        for (final line in idle) {
          _out.add('IDLE $overlay $line');
        }
        await settle(tester);
        worst.take();
        diag.take();
        final frames = <String>[];
        void hear(LiquidGlassFrameReport r) => frames.add(
          'f${r.frame} planned ${r.planned} passes ${r.passes} pictures '
          '${r.picturesRecorded} replayed ${r.layersReplayed} repaints '
          '${r.repaintsAsked} (late ${r.lateRepaints})',
        );
        LiquidGlassFrameReports.addListener(hear);
        scroll.jumpTo(600);
        await settle(tester, 30);
        LiquidGlassFrameReports.removeListener(hear);
        for (final f in frames) {
          _out.add('EF $overlay $f');
        }
        _out.add('empty $overlay scrolled ${worst.take()}');
        _out.add('EMPTYDIAG $overlay ${diag.take()}');
      } finally {
        worst.stop();
        diag.stop();
        await tester.pumpWidget(const SizedBox());
        await settle(tester, 30);
      }
    });
  }

  testWidgets('bar swap and hide without a push', (tester) async {
    final worst = _Worst()..listen();
    final diag = _Diag()..listen();
    addTearDown(diag.stop);
    final state = ValueNotifier(0);
    addTearDown(state.dispose);
    try {
      usePhone(tester);
      await tester.pumpWidget(
        _sceneApp(
          ValueListenableBuilder(
            valueListenable: state,
            builder: (context, s, _) => GlassPageScaffold(
              toolbar: GlassToolbar(
                items: [
                  if (s < 2) _barItem('trash'),
                  if (s == 1) ...[const GlassBarSpacer(), _barItem('folder')],
                  const GlassBarSpacer.flexible(),
                  if (s == 1) ...[
                    _barItem('reply'),
                    _barItem('share'),
                    _barItem('heart'),
                    const GlassBarSpacer(),
                  ],
                  if (s < 2) _barItem('compose'),
                ],
              ),
              child: _list(),
            ),
          ),
        ),
      );
      await settle(tester);
      _out.add('bar scene rest ${worst.take()}');
      diag.take();
      state.value = 1;
      await settle(tester);
      _out.add('bar swap in ${worst.take()}\nDIAG ${diag.take()}');
      state.value = 0;
      await settle(tester);
      _out.add('bar swap back ${worst.take()}\nDIAG ${diag.take()}');
      state.value = 2;
      await settle(tester);
      _out.add('bar hide (items gone) ${worst.take()}\nDIAG ${diag.take()}');
    } finally {
      worst.stop();
      await tester.pumpWidget(const SizedBox());
      await settle(tester, 30);
    }
  });
}
