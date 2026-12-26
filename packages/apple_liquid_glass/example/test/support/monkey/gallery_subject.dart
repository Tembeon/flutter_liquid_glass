import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/app.dart';
import 'package:apple_liquid_glass_example/components/components_page.dart';
import 'package:apple_liquid_glass_example/greenhouse/greenhouse_page.dart';
import 'package:apple_liquid_glass_example/home.dart';
import 'package:apple_liquid_glass_example/moments/moments_section.dart';
import 'package:apple_liquid_glass_example/scenes/lava_page.dart';
import 'package:apple_liquid_glass_example/scenes/lens_page.dart';
import 'package:apple_liquid_glass_example/scenes/pads_page.dart';
import 'package:apple_liquid_glass_example/settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'subject.dart';

/// The example's gallery, opened on the page [start] of [pages].
final class GallerySubject(final int start) extends MonkeySubject {
  static final pages = <(String, Widget Function()?)>[
    for (final (_, _, title, _, page) in ComponentsPage.all) (title, page),
    ('Lava', LavaPage.new),
    ('Lens', LensPage.new),
    ('Pads', PadsPage.new),
    ('Greenhouse', GreenhousePage.new),
    for (final (_, _, title, _, page) in MomentsSection.pages) (title, page),
    ('glass tab', null),
    ('motion tab', null),
    ('catalog', null),
  ];

  final _settings = ValueNotifier(
    const GallerySettings(renderer: GalleryRenderer.flat),
  );

  @override
  String get name => 'gallery on ${pages[start].$1}';

  @override
  GlobalKey<NavigatorState>? get navigator => null;

  @override
  Widget build(TextDirection direction) => GalleryApp(
    notifier: _settings,
    home: Directionality(
      textDirection: direction,
      child: const GalleryHome(),
    ),
  );

  GlassTabScaffold? get _scaffold => find
      .byType(GlassTabScaffold, skipOffstage: false)
      .evaluate()
      .map((element) => element.widget as GlassTabScaffold)
      .where((scaffold) => scaffold.tabs.first.id == 'components')
      .firstOrNull;

  /// Opens the page the run starts on.
  void open() => _open(start);

  void _open(int index) {
    final tabs = _scaffold?.controller;
    if (tabs == null) return;
    switch (pages[index % pages.length]) {
      case (_, final page?):
        tabs
          ..selectedTab = 'components'
          ..setPages('components', [GlassPage(child: page())]);
      case ('glass tab', _):
        tabs.selectedTab = 'glass';
      case ('motion tab', _):
        tabs.selectedTab = 'motion';
      case _:
        tabs
          ..selectedTab = 'components'
          ..popToRoot('components');
    }
  }

  void _set(GallerySettings Function(GallerySettings) change) =>
      _settings.value = change(_settings.value);

  @override
  List<(String, void Function())> get code => [
    ('open the start', open),
    ('open the next page', () => _open(start + 1)),
    ('pop a page', () => _scaffold?.controller?.pop('components')),
    (
      'select the glass tab',
      () => _scaffold?.controller?.selectedTab = 'glass',
    ),
    for (final renderer in GalleryRenderer.values)
      (
        'draw ${renderer.name}',
        () => _set((s) => s.copyWith(renderer: renderer)),
      ),
    for (final pose in GalleryPose.values)
      ('pose ${pose.name}', () => _set((s) => s.copyWith(pose: pose))),
    for (final layout in GalleryTabLayout.values)
      ('tabs ${layout.name}', () => _set((s) => s.copyWith(tabLayout: layout))),
    ('accent', () => _set((s) => s.copyWith(accent: GalleryAccent.green))),
    (
      'reduce transparency',
      () => _set(
        (s) => s.copyWith(reduceTransparency: !s.reduceTransparency),
      ),
    ),
    (
      'show borders',
      () => _set((s) => s.copyWith(showBorders: !s.showBorders)),
    ),
    ('cross fade', () => _set((s) => s.copyWith(crossFade: !s.crossFade))),
    ('open the search', () => _search?.openView()),
    ('close the search', () => _search?.closeView()),
  ];

  GlassSearchController? get _search => _scaffold?.search?.controller;

  // The pages of indicators, timers and the lens that moves by itself
  // (gallery_matrix_test.dart); rest_test.dart holds each page to its rest.
  @override
  bool get movesOnPurpose =>
      _scaffold?.controller?.selectedTab != 'components' ||
      _scaffold!.controller!.pagesOf('components').isNotEmpty;

  @override
  void settle() {
    _search
      ?..closeView()
      ..clear();
    _scaffold?.controller
      ?..layoutState = GlassTabController().layoutState
      ..sidebarShown = null
      ..splitOf('components').state = GlassSplitViewController().state
      ..popToRoot('components')
      ..popToRoot('glass')
      ..popToRoot('motion')
      ..selectedTab = 'components';
  }

  @override
  GallerySubject direct() =>
      GallerySubject(start).._settings.value = _settings.value;

  @override
  List<ChangeNotifier> get held => [_settings];

  @override
  void dispose() => _settings.dispose();
}
