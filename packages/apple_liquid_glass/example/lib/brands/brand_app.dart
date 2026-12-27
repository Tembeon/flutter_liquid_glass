import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/brands/brand.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

/// A small app of five pages in a brand's words: three tabs, a page pushed
/// over them and a sheet, with a menu, an alert and a toast.
///
/// It names no color, font or shape. The theme above it gives it all of its
/// look, and only the layout of its lists comes from [brand].
class const BrandApp({
  required final Brand brand,

  /// Leaves the brand, or null for none.
  final VoidCallback? onClose,

  /// The tab it opens on: home, list or form.
  final String initialTab = 'home',
  super.key,
}) extends StatefulWidget {
  @override
  State<BrandApp> createState() => _BrandAppState();
}

class _BrandAppState() extends State<BrandApp> {
  late final _tabs = GlassTabController(initialTab: widget.initialTab);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brand = widget.brand;
    final [home, list, form] = brand.tabs;
    return GlassTabScaffold(
      controller: _tabs,
      tabs: [
        GlassTab(
          id: 'home',
          icon: Icon(home.$1),
          label: Text(home.$2),
          builder: (context) =>
              BrandHome(brand: brand, onClose: widget.onClose),
        ),
        GlassTab(
          id: 'list',
          icon: Icon(list.$1),
          label: Text(list.$2),
          badge: const GlassBadge.count(2),
          builder: (context) => BrandList(brand: brand),
        ),
        GlassTab(
          id: 'form',
          icon: Icon(form.$1),
          label: Text(form.$2),
          builder: (context) => BrandForm(brand: brand),
        ),
      ],
    );
  }
}

GlassListRow _row(
  BrandItem item, {
  VoidCallback? onPressed,
}) => GlassListRow(
  leading: Icon(item.icon),
  title: Text(item.title),
  subtitle: Text(item.note),
  detail: Text(item.value),
  accessories: const [GlassListAccessory.disclosureIndicator()],
  onPressed: onPressed ?? () {},
);

/// The first tab: a figure, a choice, two actions and a few rows.
class const BrandHome({
  required final Brand brand,
  final VoidCallback? onClose,
  super.key,
}) extends StatefulWidget {
  @override
  State<BrandHome> createState() => _BrandHomeState();
}

class _BrandHomeState() extends State<BrandHome> {
  var _span = 1;

  void _open() => GlassTabStack.of(context).push(
    GlassPage<void>(child: BrandDetail(brand: widget.brand)),
  );

  @override
  Widget build(BuildContext context) {
    final brand = widget.brand;
    return GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        largeTitle: Text(brand.title),
        leading: [
          if (widget.onClose case final close?)
            GlassBarItem(
              icon: const Icon(CupertinoIcons.xmark),
              semanticLabel: 'Close',
              onPressed: close,
            ),
        ],
        trailing: [
          GlassBarItem(
            icon: const Icon(CupertinoIcons.bell),
            semanticLabel: 'News',
            badge: const GlassBadge.indicator(),
            onPressed: () {},
          ),
        ],
      ),
      child: ListView(
        children: [
          if (brand.picture case final picture?)
            SafeArea(
              top: false,
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                // In a wide window it is a banner, with the figure in view.
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 440),
                  child: AspectRatio(
                    aspectRatio: 1.05,
                    child: Image(
                      image: picture,
                      fit: BoxFit.cover,
                      color: const Color(0xFF808080),
                      colorBlendMode: BlendMode.saturation,
                    ),
                  ),
                ),
              ),
            ),
          SafeArea(
            top: false,
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  GlassDefaultTextStyle(
                    role: GlassTextRole.subheadline,
                    child: Text(brand.figureNote),
                  ),
                  GlassDefaultTextStyle(
                    role: GlassTextRole.extraLargeTitle,
                    child: Text(brand.figure),
                  ),
                  const SizedBox(height: 10),
                  GlassSegmentedControl<int>(
                    value: _span,
                    onChanged: (span) => setState(() => _span = span),
                    segments: [
                      for (final (i, span) in brand.spans.indexed)
                        GlassSegment(value: i, label: Text(span)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: GlassButton.prominent(
                          onPressed: _open,
                          child: Text(brand.action),
                        ),
                      ),
                      Expanded(
                        child: GlassButton(
                          onPressed: () {},
                          child: Text(brand.otherAction),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          GlassListSection(
            layout: brand.layout,
            header: Text(brand.tabs[1].$2),
            children: [
              for (final item in brand.items.take(3))
                _row(item, onPressed: _open),
            ],
          ),
        ],
      ),
    );
  }
}

/// The second tab: rows to search, sort and swipe.
class const BrandList({required final Brand brand, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      largeTitle: Text(brand.tabs[1].$2),
      searchField: const GlassSearchField(),
      trailing: [
        GlassBarItem(
          icon: const Icon(CupertinoIcons.ellipsis),
          semanticLabel: 'More',
          menuChildren: [
            GlassMenuItem(
              title: 'Sort by name',
              state: GlassMenuItemState.on,
              onPressed: () {},
            ),
            GlassMenuItem(
              title: 'Sort by value',
              subtitle: 'Largest first',
              onPressed: () {},
            ),
            GlassMenuItem(
              title: 'Clear the list',
              icon: const Icon(CupertinoIcons.trash),
              destructive: true,
              onPressed: () {},
            ),
          ],
        ),
      ],
    ),
    child: ListView(
      children: [
        for (final (i, part) in [
          brand.items.take(4),
          brand.items.skip(4),
        ].indexed)
          GlassListSection(
            layout: brand.layout,
            header: Text(i == 0 ? 'Today' : 'Earlier'),
            footer: i == 1 ? const Text('Swipe a row for more.') : null,
            children: [
              for (final item in part)
                GlassSwipeActions(
                  key: ValueKey(item.title),
                  trailing: [
                    GlassSwipeAction(
                      title: 'Delete',
                      icon: const Icon(CupertinoIcons.trash),
                      destructive: true,
                      onPressed: () {},
                    ),
                    GlassSwipeAction(
                      title: 'Pin',
                      icon: const Icon(CupertinoIcons.pin),
                      onPressed: () {},
                    ),
                  ],
                  child: _row(item),
                ),
            ],
          ),
      ],
    ),
  );
}

/// A page over the tabs: every kind of button, and what they open.
class const BrandDetail({required final Brand brand, super.key})
    extends StatelessWidget {
  void _sheet(BuildContext context) => showGlassSheet<void>(
    context: context,
    detents: const [GlassSheetDetent.medium],
    builder: (context) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(title: Text(brand.action)),
      child: ListView(
        children: [
          GlassListSection(
            layout: brand.layout,
            children: [for (final item in brand.items.take(3)) _row(item)],
          ),
          SafeArea(
            top: false,
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: GlassButton.prominent(
                onPressed: () => Navigator.pop(context),
                child: Text(brand.action),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  void _ask(BuildContext context) => showGlassAlert(
    context: context,
    title: Text('Delete ${brand.items.first.title}?'),
    message: const Text('It leaves every device you use.'),
    actions: const [
      GlassAlertCancel(child: Text('Keep')),
      GlassAlertAction(value: true, destructive: true, child: Text('Delete')),
    ],
  );

  void _tell(BuildContext context) => showGlassToast(
    context: context,
    toast: GlassToast(
      icon: const Icon(CupertinoIcons.check_mark_circled),
      title: const Text('Saved'),
      subtitle: Text(brand.items.first.title),
      action: GlassToastAction(
        onPressed: () {},
        child: const Text('Undo'),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: Text(brand.items.first.title),
      subtitle: Text(brand.items.first.note),
    ),
    hidesTabBar: true,
    toolbar: GlassToolbar(
      items: [
        GlassBarItem(
          icon: const Icon(CupertinoIcons.share),
          semanticLabel: 'Share',
          onPressed: () {},
        ),
        const GlassBarSpacer.flexible(),
        GlassBarItem.prominent(
          label: Text(brand.action),
          onPressed: () => _sheet(context),
        ),
      ],
    ),
    child: Builder(
      builder: (context) => ListView(
        padding: MediaQuery.paddingOf(context) + const EdgeInsets.all(20),
        children: [
          GlassDefaultTextStyle(
            role: GlassTextRole.extraLargeTitle2,
            child: Text(brand.items.first.value),
          ),
          const SizedBox(height: 16),
          for (final (label, button) in [
            (
              'Open the sheet',
              (Widget child) => GlassButton.filled(
                onPressed: () => _sheet(context),
                child: child,
              ),
            ),
            (
              'Say it is saved',
              (Widget child) => GlassButton.tinted(
                onPressed: () => _tell(context),
                child: child,
              ),
            ),
            (
              'A quiet one',
              (Widget child) => GlassButton.gray(
                onPressed: () {},
                child: child,
              ),
            ),
            (
              'Delete',
              (Widget child) => GlassButton.filled(
                onPressed: () => _ask(context),
                style: GlassTheme.variantOf(context, BrandLook.danger),
                child: child,
              ),
            ),
            (
              'Not now',
              (Widget child) => GlassButton.plain(
                onPressed: () {},
                child: child,
              ),
            ),
            (
              'Disabled',
              (Widget child) =>
                  GlassButton.filled(onPressed: null, child: child),
            ),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SizedBox(
                width: double.infinity,
                child: button(Text(label)),
              ),
            ),
        ],
      ),
    ),
  );
}

/// The third tab: a form with every control.
class const BrandForm({required final Brand brand, super.key})
    extends StatefulWidget {
  @override
  State<BrandForm> createState() => _BrandFormState();
}

class _BrandFormState() extends State<BrandForm> {
  var _on = true;
  var _level = 0.6;
  var _count = 2.0;
  var _choice = 0;
  var _date = DateTime(2026, 5, 14, 9, 30);

  GlassListRow _control(String title, Widget control) => GlassListRow(
    title: Text(title),
    accessories: [GlassListAccessory.custom(control)],
  );

  @override
  Widget build(BuildContext context) {
    final brand = widget.brand;
    return GlassPageScaffold(
      navigationBar: GlassNavigationBar(largeTitle: Text(brand.tabs[2].$2)),
      child: ListView(
        children: [
          const SafeArea(
            top: false,
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 6, 20, 0),
              child: Column(
                spacing: 12,
                children: [
                  GlassTextField(labelText: 'Name', placeholder: 'Ada Marsh'),
                  GlassTextField(
                    labelText: 'Mail',
                    placeholder: 'ada@example.com',
                    errorText: 'This address has no @',
                  ),
                ],
              ),
            ),
          ),
          GlassListSection(
            layout: brand.layout,
            header: const Text('How it runs'),
            footer: const Text('You can change this at any time.'),
            children: [
              _control(
                'Reminders',
                GlassSwitch(
                  value: _on,
                  semanticLabel: 'Reminders',
                  onChanged: (on) => setState(() => _on = on),
                ),
              ),
              _control(
                'Level',
                SizedBox(
                  width: 170,
                  child: GlassSlider(
                    value: _level,
                    semanticLabel: 'Level',
                    onChanged: (level) => setState(() => _level = level),
                  ),
                ),
              ),
              _control(
                'Amount, ${_count.round()}',
                GlassStepper(
                  value: _count,
                  max: 9,
                  semanticLabel: 'Amount',
                  onChanged: (count) => setState(() => _count = count),
                ),
              ),
              _control(
                'Starts',
                GlassCompactDatePicker(
                  value: _date,
                  onChanged: (date) => setState(() => _date = date),
                ),
              ),
              _control(
                'Repeat',
                GlassPopUpButton<int>(
                  value: _choice,
                  onChanged: (choice) => setState(() => _choice = choice),
                  menuChildren: [
                    for (final (i, span) in brand.spans.indexed)
                      GlassPopUpItem(value: i, title: span),
                  ],
                ),
              ),
              const GlassListRow(
                title: Text('Chosen'),
                accessories: [GlassListAccessory.checkmark()],
              ),
              const GlassListRow(title: Text('Disabled'), enabled: false),
            ],
          ),
          const SafeArea(
            top: false,
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: GlassProgressView(value: 0.4, semanticLabel: 'Done'),
            ),
          ),
        ],
      ),
    );
  }
}
