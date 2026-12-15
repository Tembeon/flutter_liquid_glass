import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/backdrop.dart';
import 'package:apple_liquid_glass_example/components/component_page.dart';
import 'package:apple_liquid_glass_example/components/controls.dart';
import 'package:apple_liquid_glass_example/widgets.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

enum _AlertKind() {
  two,
  destructive,
  three,
  field,
  sheet,
  inPage,
}

enum _Sides() {
  any,
  aboveOrBelow,
  beside,
}

class const AlertPage({super.key}) extends StatefulWidget {
  @override
  State<AlertPage> createState() => _AlertPageState();
}

class _AlertPageState() extends State<AlertPage> {
  var _kind = _AlertKind.two;
  var _message = true;
  var _brand = Brand.system;
  var _answer = 'Nothing answered yet';
  final _name = TextEditingController(text: 'Fern');
  final _named = ValueNotifier(true);

  @override
  void initState() {
    super.initState();
    _name.addListener(() => _named.value = _name.text.trim().isNotEmpty);
  }

  @override
  void dispose() {
    _name.dispose();
    _named.dispose();
    super.dispose();
  }

  Future<void> _show() async {
    final keep = GlassAlertAction(
      isDefaultAction: true,
      child: const Text('Keep'),
      onPressed: () => setState(() => _answer = 'Kept'),
    );
    final compost = GlassAlertAction.destructive(
      child: const Text('Compost'),
      onPressed: () => setState(() => _answer = 'Composted'),
    );
    final give = GlassAlertAction(
      child: const Text('Give away'),
      onPressed: () => setState(() => _answer = 'Given away'),
    );
    final cancel = GlassAlertAction.cancel(
      child: const Text('Cancel'),
      onPressed: () => setState(() => _answer = 'Cancelled'),
    );
    const title = Text('The fern has dried out');
    final message = _message
        ? const Text('It has had no water for three weeks.')
        : null;
    if (_kind == _AlertKind.field) {
      await showGlassAlert(
        context: context,
        title: const Text('Rename the plant'),
        message: _message ? const Text('The name shows on its pot.') : null,
        textFields: [
          GlassAlertTextField(controller: _name, placeholder: 'Name'),
        ],
        actions: [
          cancel,
          GlassAlertAction(
            isDefaultAction: true,
            enabledListenable: _named,
            child: const Text('Save'),
            onPressed: () =>
                setState(() => _answer = 'Renamed ${_name.text.trim()}'),
          ),
        ],
      );
      return;
    }
    if (_kind == _AlertKind.sheet) {
      await showGlassActionSheet(
        context: context,
        title: title,
        message: message,
        actions: [keep, give, compost, cancel],
      );
      return;
    }
    await showGlassAlert(
      context: context,
      title: title,
      message: message,
      style: _brand.color == null
          ? null
          : GlassAlertStyle(
              actionColor: _brand.color,
              defaultActionFillColor: _brand.color,
            ),
      actions: switch (_kind) {
        _AlertKind.two => [cancel, keep],
        _AlertKind.destructive => [cancel, compost],
        _ => [keep, give, compost],
      },
    );
  }

  @override
  Widget build(BuildContext context) => ComponentPage(
    name: 'showGlassAlert',
    summary:
        'A panel of glass in the middle of the screen that asks one '
        'question; showGlassActionSheet raises the same actions from the '
        'bottom edge.',
    backdrop: Wallpaper.bloom,
    stageHeight: _kind == _AlertKind.inPage ? 220 : 150,
    stage: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_kind == _AlertKind.inPage)
          GlassAlert(
            title: const Text('The fern has dried out'),
            message: _message
                ? const Text('It has had no water for three weeks.')
                : null,
            style: _brand.color == null
                ? null
                : GlassAlertStyle(
                    actionColor: _brand.color,
                    defaultActionFillColor: _brand.color,
                  ),
            actions: const [
              GlassAlertAction.cancel(child: Text('Cancel')),
              GlassAlertAction(isDefaultAction: true, child: Text('Keep')),
            ],
            onChosen: (action) => setState(
              () => _answer = action.isCancel ? 'Cancelled' : 'Kept',
            ),
          )
        else
          GlassButton.prominent(
            onPressed: () => unawaited(_show()),
            child: const Text('Ask'),
          ),
        const SizedBox(height: 12),
        PhotoText(_answer),
      ],
    ),
    knobs: [
      ChoiceKnob<_AlertKind>(
        'Kind',
        value: _kind,
        options: const {
          _AlertKind.two: 'Two',
          _AlertKind.destructive: 'Destructive',
          _AlertKind.three: 'Three',
          _AlertKind.field: 'Field',
          _AlertKind.sheet: 'Sheet',
          _AlertKind.inPage: 'In page',
        },
        onChanged: (kind) => setState(() => _kind = kind),
      ),
      ToggleKnob(
        'Message',
        value: _message,
        onChanged: (on) => setState(() => _message = on),
      ),
      ChoiceKnob<Brand>(
        "The alert's colors",
        value: _brand,
        options: Brand.names,
        onChanged: (brand) => setState(() => _brand = brand),
      ),
    ],
  );
}

enum _Detents() {
  bar,
  medium,
  both,
  fitted,
}

class const SheetPage({super.key}) extends StatefulWidget {
  @override
  State<SheetPage> createState() => _SheetPageState();
}

class _SheetPageState() extends State<SheetPage> {
  var _detents = _Detents.both;
  var _handle = true;
  var _undimmed = true;
  var _dismissible = true;
  var _tinted = false;
  var _corners = false;
  var _search = false;
  var _scales = true;
  var _open = false;
  final _sheet = GlassSheetController();
  final _plantSearch = GlassSearchController();
  final _greenhouse = MotionSource();
  final _conservatory = MotionSource();
  final _watering = MotionSource();

  @override
  void dispose() {
    _sheet.dispose();
    _plantSearch.dispose();
    super.dispose();
  }

  Future<void> _show() async {
    if (_open) return;
    setState(() => _open = true);
    await _present();
    if (mounted) setState(() => _open = false);
  }

  Future<void> _present() => showGlassSheet<void>(
    context: context,
    controller: _sheet,
    detents: switch (_detents) {
      _Detents.bar => const [
        GlassSheetDetent.height(70),
        GlassSheetDetent.medium,
        GlassSheetDetent.large,
      ],
      _Detents.medium => const [GlassSheetDetent.medium],
      _Detents.both => const [GlassSheetDetent.medium, GlassSheetDetent.large],
      _Detents.fitted => const [GlassSheetDetent.fitted],
    },
    largestUndimmedDetent: _undimmed && _detents != _Detents.fitted
        ? GlassSheetDetent.medium
        : null,
    showDragHandle: _handle,
    isDismissible: _dismissible,
    scalesOnTouch: _scales,
    style: GlassSheetStyle(
      backgroundColor: _tinted
          ? const GlassDynamicColor.withBrightness(
              color: Color(0xFFE8F6EF),
              darkColor: Color(0xFF12342A),
            )
          : null,
      dragHandleColor: _tinted ? const Color(0xFF1FB58F) : null,
      cornerRadius: _corners ? 20 : null,
    ),
    builder: (context) => switch ((_detents, _search)) {
      (_Detents.fitted, _) => const _Note(),
      (_, true) => GlassPageScaffold(
        toolbar: GlassToolbar(
          items: [
            GlassBarItem.search(
              controller: _plantSearch,
              field: GlassSearchField(
                controller: _plantSearch,
                placeholder: 'Search plants',
              ),
            ),
          ],
        ),
        child: const _Plants(),
      ),
      _ => const _Plants(),
    },
  );

  @override
  Widget build(BuildContext context) => ComponentPage(
    name: 'showGlassSheet',
    summary:
        'A sheet that rests at detents, follows the finger between them, '
        'and hands a scroll over to its list once it stands at the top '
        'one.',
    backdrop: Wallpaper.coast,
    stageHeight: 130,
    stage: ListenableBuilder(
      listenable: _sheet,
      builder: (context, _) {
        final atMedium =
            !_sheet.isAttached || _sheet.detent == GlassSheetDetent.medium;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlassButton.prominent(
              onPressed: () => unawaited(_show()),
              child: const Text('Open the sheet'),
            ),
            if (_open && _undimmed && _detents == _Detents.both && atMedium)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: GlassButton(
                  onPressed: () => _sheet.animateTo(GlassSheetDetent.large),
                  child: const Text('Raise it from here'),
                ),
              ),
          ],
        );
      },
    ),
    knobs: [
      ChoiceKnob<_Detents>(
        'Detents',
        value: _detents,
        options: const {
          _Detents.bar: 'Bar',
          _Detents.medium: 'Medium',
          _Detents.both: 'Medium, large',
          _Detents.fitted: 'Fitted',
        },
        onChanged: (detents) => setState(() => _detents = detents),
      ),
      ToggleKnob(
        'Drag handle',
        value: _handle,
        onChanged: (on) => setState(() => _handle = on),
      ),
      ToggleKnob(
        'Page stays live at medium',
        value: _undimmed,
        onChanged: (on) => setState(() => _undimmed = on),
      ),
      ToggleKnob(
        'A swipe down dismisses it',
        value: _dismissible,
        onChanged: (on) => setState(() => _dismissible = on),
      ),
      ToggleKnob(
        'Search at the bottom',
        value: _search,
        onChanged: (on) => setState(() => _search = on),
      ),
      ToggleKnob(
        'Swells under a finger',
        value: _scales,
        onChanged: (on) => setState(() => _scales = on),
      ),
      ToggleKnob(
        'Corners of 20 points',
        value: _corners,
        onChanged: (on) => setState(() => _corners = on),
      ),
      ToggleKnob(
        'Its own colors',
        value: _tinted,
        onChanged: (on) => setState(() => _tinted = on),
      ),
    ],
    ideas: [
      Idea(
        'Over the whole screen',
        'showGlassFullScreen slides a page up over everything, bars and '
            'tabs included; no swipe sends it back, its own button does.',
        child: Stage(
          height: 110,
          child: Center(
            child: GlassButton(
              onPressed: () => unawaited(
                showGlassFullScreen<void>(
                  context: context,
                  builder: (context) => GlassPageScaffold(
                    navigationBar: GlassNavigationBar(
                      title: const Text('Greenhouse'),
                      trailing: [
                        GlassBarItem(
                          icon: const Icon(CupertinoIcons.xmark),
                          semanticLabel: 'Close',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    child: const _Plants(inSheet: false),
                  ),
                ),
              ),
              child: const Text('Cover the screen'),
            ),
          ),
        ),
      ),
      Idea(
        'Out of what was tapped',
        'Given a source, the sheet grows out of the card it was opened from '
            'and shrinks back into it, as a zoom transition does.',
        child: Stage(
          height: 150,
          child: Center(
            child: Semantics(
              button: true,
              label: 'Open the greenhouse',
              child: GestureDetector(
                onTap: () => unawaited(
                  showGlassSheet<void>(
                    context: context,
                    source: _greenhouse,
                    detents: const [
                      GlassSheetDetent.medium,
                      GlassSheetDetent.large,
                    ],
                    showDragHandle: true,
                    builder: (context) => const _Plants(),
                  ),
                ),
                child: GlassZoomSource(
                  source: _greenhouse,
                  borderRadius: BorderRadius.circular(16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      width: 160,
                      height: 110,
                      child: Image(
                        image: Wallpaper.bloom.image,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      Idea(
        "Out of a button's glass",
        "Given a glass button as its source, the sheet's glass grows out of "
            "the button's, the two fused into one body while the button's "
            'glass drifts into the sheet, and flows back into the button.',
        child: Stage(
          height: 110,
          child: Center(
            child: GlassZoomSource(
              source: _watering,
              child: GlassButton(
                semanticLabel: 'Watering',
                onPressed: () => unawaited(
                  showGlassSheet<void>(
                    context: context,
                    source: _watering,
                    detents: const [
                      GlassSheetDetent.medium,
                      GlassSheetDetent.large,
                    ],
                    builder: (context) => const _Plants(),
                  ),
                ),
                child: const Icon(CupertinoIcons.drop_fill),
              ),
            ),
          ),
        ),
      ),
      Idea(
        'A whole screen out of what was tapped',
        'Given a source, the full-screen page grows out of the card and '
            'zooms back into it; a drag down, a pan from the leading edge or '
            'a pinch shrinks it and lets it go into the card.',
        child: Stage(
          height: 150,
          child: Center(
            child: Semantics(
              button: true,
              label: 'Open the conservatory',
              child: GestureDetector(
                onTap: () => unawaited(
                  showGlassFullScreen<void>(
                    context: context,
                    source: _conservatory,
                    builder: (context) => GlassPageScaffold(
                      navigationBar: GlassNavigationBar(
                        title: const Text('Conservatory'),
                        trailing: [
                          GlassBarItem(
                            icon: const Icon(CupertinoIcons.xmark),
                            semanticLabel: 'Close',
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                      child: const _Plants(inSheet: false),
                    ),
                  ),
                ),
                child: GlassZoomSource(
                  source: _conservatory,
                  borderRadius: BorderRadius.circular(16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      width: 160,
                      height: 110,
                      child: Image(
                        image: Wallpaper.coast.image,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class const _Plants({final bool inSheet = true}) extends StatelessWidget {
  static const _plants = [
    ('Monstera', 'Living room', CupertinoIcons.tree),
    ('Jade plant', 'Study', CupertinoIcons.circle_fill),
    ('Peace lily', 'Bedroom', CupertinoIcons.drop_fill),
    ('Boston fern', 'Bathroom', CupertinoIcons.cloud_fog_fill),
    ('Pothos', 'Kitchen', CupertinoIcons.tree),
    ('Snake plant', 'Hall', CupertinoIcons.arrow_up),
    ('Calathea', 'Living room', CupertinoIcons.tree),
    ('Fiddle-leaf fig', 'Study', CupertinoIcons.tree),
    ('String of pearls', 'Kitchen', CupertinoIcons.circle_grid_3x3_fill),
    ('Aloe', 'Balcony', CupertinoIcons.sun_max_fill),
    ('Rubber plant', 'Hall', CupertinoIcons.tree),
  ];

  @override
  Widget build(BuildContext context) => ListView(
    controller: inSheet ? GlassSheet.scrollControllerOf(context) : null,
    primary: inSheet ? null : true,
    padding: const EdgeInsets.only(top: 24, bottom: 40),
    children: [
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: GlassDefaultTextStyle(
          role: GlassTextRole.title2,
          child: Text('Plants', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
      ),
      GlassListSection(
        children: [
          for (final (name, room, icon) in _plants)
            GlassListRow(
              leading: SettingsIcon(icon: icon, color: GlassColors.systemGreen),
              title: Text(name),
              subtitle: Text(room),
              accessories: const [GlassListAccessory.disclosureIndicator()],
              onPressed: () {},
            ),
        ],
      ),
      if (inSheet && Navigator.of(context).canPop())
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: GlassButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ),
    ],
  );
}

class const _Note() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const GlassDefaultTextStyle(
          role: GlassTextRole.title2,
          child: Text(
            'Watering day',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Four plants are thirsty today. The sheet is as tall as these '
          'lines and no taller.',
        ),
        const SizedBox(height: 18),
        GlassButton.prominent(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}

class const PopoverPage({super.key}) extends StatefulWidget {
  @override
  State<PopoverPage> createState() => _PopoverPageState();
}

class _PopoverPageState() extends State<PopoverPage> {
  var _adapts = false;
  var _tinted = false;
  var _live = false;
  var _sides = _Sides.any;

  Future<void> _show(BuildContext anchor) => showGlassPopover<void>(
    context: context,
    anchor: GlassAnchor.context(anchor),
    adaptation: _adapts
        ? const GlassPopoverAdaptation()
        : GlassPopoverAdaptation.none,
    modal: !_live,
    style: GlassPopoverStyle(
      backgroundColor: _tinted
          ? GlassDynamicColor.resolve(
              GlassColors.systemGreen,
              context,
            ).withValues(alpha: 0.3)
          : null,
      margin: _live ? const EdgeInsets.symmetric(horizontal: 24) : null,
    ),
    permittedArrowDirections: switch (_sides) {
      _Sides.any => GlassPopoverArrowDirection.any,
      _Sides.aboveOrBelow => const {
        GlassPopoverArrowDirection.up,
        GlassPopoverArrowDirection.down,
      },
      _Sides.beside => const {
        GlassPopoverArrowDirection.left,
        GlassPopoverArrowDirection.right,
      },
    },
    // A popover squeezed into the room beside its source keeps the height
    // its content asked for, as UIKit's does, so the content scrolls there.
    builder: (context) => SizedBox(
      width: 270,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(20),
        children: [
          const GlassDefaultTextStyle(
            role: GlassTextRole.headline,
            child: Text('Light'),
          ),
          const SizedBox(height: 6),
          const Text(
            'Bright, but out of the noon sun. It grew out of the button '
            'and goes back into it.',
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: GlassButton.prominent(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ComponentPage(
    name: 'showGlassPopover',
    summary:
        'A bubble of glass that grows out of what it is about, points at '
        'it and fits its arrow to the room there is.',
    backdrop: Wallpaper.alpine,
    stageHeight: 170,
    stage: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final name in const ['From here', 'Or here'])
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Builder(
                    builder: (anchor) => GlassButton(
                      onPressed: () => unawaited(_show(anchor)),
                      child: Text(name),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 22),
        Builder(
          builder: (anchor) => GlassButton(
            onPressed: () => unawaited(_show(anchor)),
            semanticLabel: 'From the middle',
            child: const Icon(CupertinoIcons.info),
          ),
        ),
      ],
    ),
    knobs: [
      ToggleKnob(
        'Becomes a sheet on a phone',
        value: _adapts,
        onChanged: (on) => setState(() => _adapts = on),
      ),
      ToggleKnob(
        'Tinted glass',
        value: _tinted,
        onChanged: (on) => setState(() => _tinted = on),
      ),
      ToggleKnob(
        'Page stays live, 24 in from the sides',
        value: _live,
        onChanged: (on) => setState(() => _live = on),
      ),
      ChoiceKnob<_Sides>(
        'Arrow on',
        value: _sides,
        options: const {
          _Sides.any: 'Any side',
          _Sides.aboveOrBelow: 'Above or below',
          _Sides.beside: 'Beside',
        },
        onChanged: (sides) => setState(() => _sides = sides),
      ),
    ],
  );
}

class const ToastPage({super.key}) extends StatefulWidget {
  @override
  State<ToastPage> createState() => _ToastPageState();
}

class _ToastPageState() extends State<ToastPage> {
  var _stays = false;
  var _archived = 0;
  GlassToastEntry? _retry;

  Duration? get _duration => _stays ? null : GlassToaster.duration;

  void _notice() => showGlassToast(
    context: context,
    duration: _duration,
    builder: (context, toast) => const GlassToast(
      icon: Icon(CupertinoIcons.doc_on_clipboard),
      title: Text('Link copied'),
    ),
  );

  void _failure() => showGlassToast(
    context: context,
    duration: _duration,
    builder: (context, toast) => GlassToast(
      icon: Icon(
        CupertinoIcons.exclamationmark_circle_fill,
        color: GlassDynamicColor.resolve(GlassColors.systemRed, context),
      ),
      title: const Text('Could not send the letter'),
    ),
  );

  void _undo() {
    setState(() => _archived++);
    showGlassToast(
      context: context,
      duration: _duration,
      builder: (context, toast) => GlassToast(
        title: const Text('Moved to Archive'),
        action: GlassButton.plain(
          onPressed: () {
            toast.dismiss();
            setState(() => _archived--);
          },
          child: const Text('Undo'),
        ),
      ),
    );
  }

  void _offline() {
    _retry?.dismiss();
    _retry = showGlassToast(
      context: context,
      duration: null,
      builder: (context, toast) => GlassToast(
        icon: const Icon(CupertinoIcons.wifi_slash),
        title: const Text('Could not refresh'),
        subtitle: const Text('What is on screen is from an hour ago.'),
        action: GlassButton.plain(
          onPressed: toast.dismiss,
          child: const Text('Retry'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ComponentPage(
    name: 'showGlassToast',
    summary:
        'A short word of glass at the top that leaves on its own: a '
        'notice, a failure, or what was done with a way back.',
    backdrop: Wallpaper.dunes,
    stageHeight: 150,
    stage: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            GlassButton(onPressed: _notice, child: const Text('Notice')),
            GlassButton(onPressed: _failure, child: const Text('Failure')),
            GlassButton(onPressed: _undo, child: const Text('Archive')),
          ],
        ),
        const SizedBox(height: 14),
        Text('Archived: $_archived'),
      ],
    ),
    knobs: [
      ToggleKnob(
        'Stays until dismissed',
        value: _stays,
        onChanged: (on) => setState(() => _stays = on),
      ),
    ],
    ideas: [
      Idea(
        'A failure that waits for a retry',
        'With no duration it stays until its action or a swipe up '
            'dismisses it; showing it again replaces the old one.',
        child: Stage(
          height: 110,
          child: Center(
            child: GlassButton(
              onPressed: _offline,
              child: const Text('Refresh'),
            ),
          ),
        ),
      ),
    ],
  );
}

class const TooltipPage({super.key}) extends StatefulWidget {
  @override
  State<TooltipPage> createState() => _TooltipPageState();
}

class _TooltipPageState() extends State<TooltipPage> {
  var _shortcut = true;
  var _enabled = true;

  @override
  Widget build(BuildContext context) => ComponentPage(
    name: 'GlassTooltip',
    summary:
        'A hint on a small glass panel under a control, once a mouse has '
        'rested on it half a second; screen readers read it as the name of '
        'a glyph button. A touch shows nothing.',
    backdrop: Wallpaper.alpine,
    stageHeight: 150,
    stage: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (icon, message, keys) in const [
          (CupertinoIcons.square_pencil, 'New note', 'Cmd N'),
          (CupertinoIcons.share, 'Share', 'Cmd Shift S'),
          (CupertinoIcons.trash, 'Delete', 'Cmd Delete'),
        ]) ...[
          GlassTooltip(
            message: message,
            enabled: _enabled,
            shortcut: _shortcut ? Text(keys) : null,
            child: GlassButton(onPressed: () {}, child: Icon(icon)),
          ),
          const SizedBox(width: 12),
        ],
        GlassTooltip(
          message: 'Text style',
          enabled: _enabled,
          configurationAt: (position) {
            const names = ['Bold', 'Italic', 'Underline'];
            final column = (position.dx ~/ 44).clamp(0, 2);
            final rtl = Directionality.of(context) == TextDirection.rtl;
            return GlassTooltipConfiguration(
              names[rtl ? 2 - column : column],
              rect: Rect.fromLTWH(column * 44.0, 0, 44, 44),
            );
          },
          child: SizedBox(
            width: 132,
            height: 44,
            child: Row(
              children: [
                for (final glyph in const [
                  CupertinoIcons.bold,
                  CupertinoIcons.italic,
                  CupertinoIcons.underline,
                ])
                  Expanded(child: Icon(glyph)),
              ],
            ),
          ),
        ),
      ],
    ),
    knobs: [
      ToggleKnob(
        'Shortcut after the message',
        value: _shortcut,
        onChanged: (on) => setState(() => _shortcut = on),
      ),
      ToggleKnob(
        'Shows under a resting mouse',
        value: _enabled,
        onChanged: (on) => setState(() => _enabled = on),
      ),
    ],
  );
}
