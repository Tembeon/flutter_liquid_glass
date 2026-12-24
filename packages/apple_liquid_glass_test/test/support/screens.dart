import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

/// What the screens under test read back to the user: a form that saves, a
/// mailbox, and the app of tabs around them.
///
/// They are written as an app writes them, and the tests on them take
/// nothing but the kit's actions and what the screens show.
class const SettingsPage({super.key}) extends StatefulWidget {
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState() extends State<SettingsPage> {
  var _wifi = false;
  var _volume = 0.2;
  var _copies = 1.0;
  var _look = 'light';
  var _language = 'English';
  var _reminder = DateTime(2026, 10, 14);
  var _size = 1;
  var _name = '';
  var _saved = '';

  Future<void> _reset() async {
    final choice = await showGlassAlert(
      context: context,
      title: const Text('Reset the settings?'),
      actions: const [
        GlassAlertAction.cancel(child: Text('Cancel')),
        GlassAlertAction.destructive(child: Text('Reset')),
      ],
    );
    if (!mounted || !(choice?.isDestructive ?? false)) return;
    setState(() {
      _wifi = false;
      _name = '';
      _saved = 'Reset';
    });
  }

  void _save() {
    setState(
      () => _saved = [
        if (_wifi) 'wifi',
        'volume ${_volume.toStringAsFixed(1)}',
        'copies ${_copies.round()}',
        _look,
        _language,
        '${_reminder.month}/${_reminder.day}',
        const ['Small', 'Medium', 'Large', 'Huge'][_size],
        _name,
      ].join(', '),
    );
    showGlassToast(
      context: context,
      builder: (context, toast) => const GlassToast(title: Text('Saved')),
    );
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      largeTitle: const Text('Settings'),
      trailing: [
        GlassBarButton(
          key: const ValueKey('save'),
          label: const Text('Save'),
          onPressed: _save,
        ),
      ],
    ),
    child: GlassContentScroll(
      child: ListView(
        key: const Key('settings'),
        children: [
          GlassListSection(
            header: const Text('Account'),
            children: [
              GlassTextFieldRow(
                field: GlassTextField(
                  placeholder: 'Name',
                  onSubmitted: (name) => setState(() => _name = name),
                ),
              ),
              GlassListRow(
                title: const Text('Wi-Fi'),
                accessories: [
                  GlassListAccessory.custom(
                    GlassSwitch(
                      value: _wifi,
                      semanticLabel: 'Wi-Fi',
                      onChanged: (on) => setState(() => _wifi = on),
                    ),
                  ),
                ],
              ),
              GlassListRow(
                title: const Text('Language'),
                accessories: [
                  GlassListAccessory.custom(
                    GlassPopUpButton<String>(
                      value: _language,
                      menuChildren: const [
                        GlassPopUpItem(value: 'English', title: 'English'),
                        GlassPopUpItem(value: 'Deutsch', title: 'Deutsch'),
                      ],
                      onChanged: (value) => setState(() => _language = value),
                    ),
                  ),
                ],
              ),
            ],
          ),
          GlassListSection(
            header: const Text('Sound'),
            children: [
              GlassListRow(
                title: GlassSlider(
                  value: _volume,
                  semanticLabel: 'Volume',
                  onChanged: (value) => setState(() => _volume = value),
                ),
              ),
              GlassListRow(
                title: const Text('Copies'),
                accessories: [
                  GlassListAccessory.custom(
                    GlassStepper(
                      value: _copies,
                      min: 1,
                      max: 9,
                      onChanged: (value) => setState(() => _copies = value),
                    ),
                  ),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: GlassSegmentedControl<String>(
              groupValue: _look,
              segments: const [
                GlassSegment(value: 'light', label: Text('Light')),
                GlassSegment(value: 'dark', label: Text('Dark')),
              ],
              onChanged: (value) => setState(() => _look = value),
            ),
          ),
          GlassListSection(
            children: [
              GlassListRow(
                title: const Text('Remind me'),
                accessories: [
                  GlassListAccessory.custom(
                    GlassCompactDatePicker(
                      value: _reminder,
                      onChanged: (value) => setState(() => _reminder = value),
                    ),
                  ),
                ],
              ),
            ],
          ),
          GlassPicker(
            columns: [
              GlassPickerColumn(
                titles: const ['Small', 'Medium', 'Large', 'Huge'],
                value: _size,
                semanticLabel: 'Size',
                onChanged: (value) => setState(() => _size = value),
              ),
            ],
          ),
          GlassListSection(
            footer: Text(_saved, key: const Key('saved')),
            children: [
              GlassListRow(title: const Text('Reset'), onPressed: _reset),
            ],
          ),
        ],
      ),
    ),
  );
}

/// A mailbox: rows that swipe, a context menu, a stacked search, a sort menu,
/// a refresh and a page for each mail.
class const MailPage({super.key}) extends StatefulWidget {
  @override
  State<MailPage> createState() => _MailPageState();
}

class _MailPageState() extends State<MailPage> {
  final _mails = ['Invoice', 'Lunch', 'Trip', 'Photos', 'Newsletter'];
  final _pinned = <String>{};
  final _search = GlassSearchController();
  var _sorted = false;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await Future<void>.delayed(const Duration(seconds: 1));
    if (mounted) setState(() => _mails.insert(0, 'News'));
  }

  Future<bool> _confirm(String mail) async {
    final choice = await showGlassActionSheet(
      context: context,
      title: Text('Delete $mail?'),
      actions: const [
        GlassAlertAction.destructive(child: Text('Delete')),
        GlassAlertAction.cancel(child: Text('Cancel')),
      ],
    );
    return choice?.isDestructive ?? false;
  }

  void _archive(String mail) {
    setState(() => _mails.remove(mail));
    showGlassToast(
      context: context,
      builder: (context, toast) => GlassToast(
        title: Text('$mail archived'),
        action: GlassButton.plain(
          onPressed: () {
            toast.dismiss();
            setState(() => _mails.insert(0, mail));
          },
          child: const Text('Undo'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.toLowerCase();
    final shown = [
      for (final mail in _mails)
        if (mail.toLowerCase().contains(query)) mail,
    ];
    if (_sorted) shown.sort();
    return GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        largeTitle: const Text('Mail'),
        searchField: GlassSearchField(controller: _search),
        trailing: [
          GlassBarButton(
            key: const ValueKey('sort'),
            label: const Text('Sort'),
            menuChildren: [
              GlassSubmenu(
                title: 'Order by',
                children: [
                  GlassMenuItem(
                    title: 'Name',
                    onPressed: () => setState(() => _sorted = true),
                  ),
                  GlassMenuItem(
                    title: 'Date',
                    onPressed: () => setState(() => _sorted = false),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      child: GlassContentScroll(
        child: CustomScrollView(
          key: const Key('mails'),
          physics: const AlwaysScrollableScrollPhysics(
            parent: GlassPageScrollPhysics(),
          ),
          slivers: [
            GlassSliverRefreshControl(onRefresh: _refresh),
            GlassSliverListSection(
              ids: shown,
              itemCount: shown.length,
              itemBuilder: (context, i) => _row(shown[i]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String mail) => GlassSwipeActions(
    leading: [
      GlassSwipeAction(
        title: 'Pin',
        icon: const SizedBox.square(dimension: 20),
        showsTitle: false,
        onPressed: () => setState(() => _pinned.add(mail)),
      ),
    ],
    trailing: [
      GlassSwipeAction(
        title: 'Delete',
        destructive: true,
        confirm: () => _confirm(mail),
        onPressed: () => setState(() => _mails.remove(mail)),
      ),
      GlassSwipeAction(title: 'Archive', onPressed: () => _archive(mail)),
    ],
    child: GlassContextMenu(
      menuChildren: [
        GlassMenuItem(
          title: 'Archive',
          onPressed: () => _archive(mail),
        ),
      ],
      child: GlassListRow(
        title: Text(mail),
        subtitle: _pinned.contains(mail) ? const Text('Pinned') : null,
        onPressed: () => Navigator.of(context).push(
          GlassPageRoute<void>(builder: (context) => MailView(mail)),
        ),
      ),
    ),
  );
}

/// A mail, with a sheet to share it from and a full screen for its picture.
class const MailView(final String mail, {super.key}) extends StatefulWidget {
  @override
  State<MailView> createState() => _MailViewState();
}

class _MailViewState() extends State<MailView> {
  var _shared = '';

  Future<void> _share() async {
    final to = await showGlassSheet<String>(
      context: context,
      detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
      builder: (context) => const _ShareSheet(),
    );
    if (to != null && mounted) setState(() => _shared = 'Shared with $to');
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    hidesTabBar: true,
    navigationBar: GlassNavigationBar(title: Text(widget.mail)),
    toolbar: GlassToolbar(
      items: [
        GlassBarButton(
          key: const ValueKey('share'),
          label: const Text('Share'),
          onPressed: _share,
        ),
        GlassBarButton(
          key: const ValueKey('picture'),
          label: const Text('Picture'),
          onPressed: () => unawaited(
            showGlassFullScreen<void>(
              context: context,
              builder: (context) => const Center(child: Text('A picture')),
            ),
          ),
        ),
      ],
    ),
    child: Center(child: Text(_shared)),
  );
}

class const _ShareSheet() extends StatefulWidget {
  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState() extends State<_ShareSheet> {
  var _to = 'Ada';

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Padding(
        padding: EdgeInsets.only(top: 40),
        child: Text('Share with'),
      ),
      GlassPopUpButton<String>(
        value: _to,
        menuChildren: const [
          GlassPopUpItem(value: 'Ada', title: 'Ada'),
          GlassPopUpItem(value: 'Bo', title: 'Bo'),
        ],
        onChanged: (value) => setState(() => _to = value),
      ),
      GlassButton(
        onPressed: () => Navigator.pop(context, _to),
        child: const Text('Send'),
      ),
    ],
  );
}

/// The app of tabs around the two screens, as an app builds its shell; the
/// test gives it its scope's child alone.
class const ScreensHome({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTabScaffold(
    tabs: [
      GlassTab(
        id: 'mail',
        icon: const SizedBox.square(dimension: 24),
        label: const Text('Mail'),
        builder: (context) => const MailPage(),
      ),
      GlassTab(
        id: 'settings',
        icon: const SizedBox.square(dimension: 24),
        label: const Text('Settings'),
        builder: (context) => const SettingsPage(),
      ),
    ],
  );
}
