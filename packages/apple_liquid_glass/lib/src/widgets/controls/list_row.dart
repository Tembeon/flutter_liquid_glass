part of 'list.dart';

/// A row of an inset grouped list: a title with an optional subtitle,
/// symbol, value, control and accessory.
///
/// UIKit: a `UITableViewCell` with a `UIListContentConfiguration` (cell,
/// subtitle cell, value cell). SwiftUI: a row of a `List`. Flutter:
/// `CupertinoListTile`.
///
/// Pass a [title], or a [child] that fills the text area instead. Add a
/// [subtitle], a [leading] symbol, a [detail] value, and [accessories]: a
/// control such as a `GlassSwitch`, the disclosure chevron, the edit
/// controls. With [onPressed] the row is a button; [enabled] false turns it
/// off. Put rows in a [GlassListSection], which draws the card and the
/// separators.
///
/// ```dart
/// GlassListRow(
///   leading: const Icon(CupertinoIcons.bell),
///   title: const Text('Notifications'),
///   subtitle: const Text('Sounds, badges'),
///   accessories: const [GlassListAccessory.disclosureIndicator()],
///   onPressed: () => debugPrint('open notifications'),
/// )
/// ```
///
/// It draws no glass on any renderer: a row looks the same under the
/// liquid, fake and flat renderers and with no `GlassScope` above.
///
/// The [title] reads 17 points in the label color with an optional 15 point
/// [subtitle] below it; a [detail] in the secondary color sits at the trailing
/// edge when the title and the detail fit side by side on one line each, and 4
/// points under the text, from its start, when they do not and at the
/// accessibility text sizes, as UIKit's value cell stacks them. A subtitle
/// counts as the title does: one too long for a line beside the detail has the
/// detail under it, and [GlassListAccessory.label] is the text that stays at
/// the trailing edge whatever the others say. A [leading]
/// symbol takes a 24 point slot where the text would start and moves the text
/// and the separator 40 points further in; a leading image wider than the
/// slot widens it and moves the text and separator along. A custom
/// accessory (`GlassListAccessory.custom`), a label and the chevron end 20
/// points from the card's edge, a 19 x 17.33 checkmark 22.5 and a 25.67 info
/// button 19.17, centered in the row as UIKit centers an accessory view. The
/// accessories take their room first and the text the rest, as UIKit's
/// content view ends where the first accessory begins; where they would
/// leave the text less than half the row, the text keeps its longest word,
/// up to half the row, and an app's accessory narrows to what is left, as a
/// compact date picker shows its numeric date: no accessory runs past the
/// row.
/// A single-line row is 53 points tall, and each line of
/// text is as tall as UIKit makes a label: its line height rounded up to
/// the device pixel. The text styles of [GlassListStyle] and its
/// [GlassListStyle.minRowHeight] change these sizes for an app's own type.
///
/// A pressable row fills with its overlay color while a finger is down on
/// it, with UIKit's timing: inside a scroll view after its 0.15 s touch
/// delay, gone at once when a scroll takes the touch, faded out over 0.5 s
/// after a tap. Space and Enter press it. [onLongPress] is called when a
/// finger holds the row still for 0.5 s; the fill then goes at once and the
/// release presses nothing. A row with [onLongPress] alone does not fill. In
/// [GlassListLayout.sidebar] a finger fills nothing and dims what the row holds
/// by the same timing, where no overlay color of the app's is given for it. A
/// row with [isSelected] keeps that fill
/// whatever touches do, pressable or not, and a screen reader reads it as
/// selected; when it stops being selected the fill fades out as after a tap.
/// Its text keeps the label color. Focused from the keyboard it
/// draws Flutter's Cupertino focus ring inside its edge, where the card
/// clips, and a mouse over it fills it with half its overlay color; its
/// info button does the same around its circle. A row that is not
/// [enabled] ignores touches and dims its text and leading symbol as
/// UIKit's content configuration does: the title and the symbol take the
/// tertiary label of [GlassTheme.colorsOf], the subtitle and detail its
/// quaternary label, where the style gives its text no color of the app's
/// ([GlassListSection.styleFrom]); its control, accessory and fill keep their
/// look. A row without [onPressed] is not disabled and keeps its colors. Inside
/// a section the row draws the separator below itself, except on the section's
/// last row (a plain section's last row draws one unless a footer follows).
/// Right-to-left text mirrors the row and the chevron.
///
/// Below a [GlassListEditing] that is editing, a row listing
/// [GlassListAccessory.delete] or [GlassListAccessory.insert] or, where the
/// editing selects, with an [id] shows its edit control and moves its text
/// to 60 points; see [GlassListEditing]. In a section whose rows reorder it
/// also shows the reorder control at its trailing edge
/// ([GlassListAccessory.reorder]).
///
/// Fidelity. Measured on iOS 27: the sizes and insets (lists passport, "Spec -
/// geometry" and "Recheck"). Measured on the iOS 27.2 simulator: the selected
/// fill (inset grouped: a full-bleed rectangle in the overlay color, light,
/// dark and Increase Contrast; lists passport, "Colors"), the disabled colors
/// in light mode (dark takes the same label colors; states passport, "Disabled
/// recheck") and the stacked detail at the third accessibility text size (its
/// leading edge not measured; lists passport, "Traits"). Measured: the touch
/// delay and the fade of the press (lists passport, "Not reproduced / open").
/// Measured on the iOS 27.3 simulator: when a detail leaves the side of a title
/// and a subtitle (`prefersSideBySideTextAndSecondaryText`), and where it then
/// stands, and how a sidebar's row answers a finger that stays. NEAR: how it
/// does once the finger lifts. Not measured: the place of a leading image wider
/// than 24 points, the room the text keeps beside accessories that want the
/// whole row, the disabled accessories, and the focus ring and hover response,
/// which are approximations of the platform.
///
/// See also:
///
///  * [RawGlassListRow], the core it is built on, in `raw.dart`.
///  * [GlassListStyle], its look.
///  * [GlassListSection], the card it stands on.
///  * [GlassSwipeActions], which gives it swipe actions.
///  * `CupertinoListTile`, Flutter's iOS row.
class const GlassListRow({
  /// The primary text, usually a [Text], or a text field where the row shows
  /// a [detail], a [subtitle] or [accessories] with it.
  ///
  /// A field alone goes into a [GlassTextFieldRow].
  final Widget? title,

  /// The secondary line below [title].
  final Widget? subtitle,

  /// The value in the secondary color: at the trailing edge, or under the
  /// text when the two do not fit side by side, each text on one line.
  ///
  /// [GlassListAccessory.label] stays at the trailing edge.
  final Widget? detail,

  /// The symbol or image before the text, usually an [Icon]; 22 points in the
  /// icon color unless it sets its own.
  ///
  /// It keeps its own size.
  final Widget? leading,

  /// The row's accessories: its trailing glyphs and the app's own widgets
  /// in the order it lists them, and the edit controls it shows while its
  /// list edits. A row in a list that reorders shows the reorder grip, and a
  /// row with an [id] in a list that edits and selects the selection
  /// circle, unless it lists that accessory itself; at most one info button
  /// or outline chevron, and not a delete and an insert control together.
  final List<GlassListAccessory> accessories = const [],

  /// Content that fills the text area instead of [title] and [subtitle].
  final Widget? child,

  /// Called when the row is pressed; null, with [onLongPress] null too,
  /// makes the row inert.
  final VoidCallback? onPressed,

  /// Called when a finger holds the row for 0.5 s, as a
  /// `UILongPressGestureRecognizer` on a cell sees it.
  ///
  /// Measured: the recognizer's default of 0.5 s.
  final VoidCallback? onLongPress,

  /// Whether the row takes presses.
  final bool enabled = true,

  /// Whether the row does what cannot be undone, such as signing out or
  /// deleting an account: its title and symbol take
  /// [GlassListStyle.destructiveColor], as those of a `GlassMenuItem` do
  /// (SwiftUI: a `Button` with the `.destructive` role in a `List`).
  ///
  /// It only colors the row: ask first with `showGlassAlert`.
  final bool destructive = false,

  /// Whether the row is the selected one, such as the page a sidebar shows
  /// now (UIKit `isSelected` in a table that keeps its selection): it keeps
  /// its overlay fill until this turns false.
  final bool isSelected = false,

  /// Whether a separator stands below the row, or null for its section's
  /// choice ([GlassListSection.showsSeparators]); the last row of a section
  /// has none, but in a plain section without a footer.
  final bool? showsSeparator,

  /// The look, over the section's and the theme's.
  final GlassListStyle? style,

  /// Where the row writes its states, or null for its own.
  final WidgetStatesController? statesController,

  /// The row's focus node, or null for its own.
  final FocusNode? focusNode,

  /// Whether the row takes focus when it first appears.
  final bool autofocus = false,

  /// What identifies the row in a [GlassListEditing.selection] and to a
  /// [GlassListContextMenu]; null for the id the row has in its section's
  /// `ids`, which an id given here must equal. In editing that selects, a
  /// row with an id shows a ring at its leading side, filled with a check
  /// while selected, and a tap on the row selects or deselects it.
  final Object? id,

  /// Whether an outline row shows its children: its
  /// [GlassListAccessory.outlineDisclosure] chevron points down, turning there
  /// and back on the critically damped 0.25 s spring of UIKit's collection view
  /// lists.
  ///
  /// The child rows themselves come and go on that spring too, where the
  /// section's `rowAnimation` is automatic.
  ///
  /// Measured (list API passport, "Collection view lists animate on a faster
  /// spring").
  final bool expanded = false,

  /// How deep in an outline the row stands: each level moves its content and
  /// separator 10 points in, and an indented row's content inset drops from 20
  /// to 16 points, as UIKit's `indentationLevel` does. The edit control keeps
  /// its place at every level; whether UIKit's moves with them is not
  /// measured.
  ///
  /// Null for the level its section's `outlineLevelOf` gives the row's id,
  /// which a level given here must equal; 0 outside an outline.
  ///
  /// Measured on the iOS 27.2 simulator (lists passport, "headerMode
  /// .firstItemInSection and outline rows").
  final int? indentationLevel,

  /// Whether the row heads its section, as the first item of a UIKit list whose
  /// `headerMode` is `.firstItemInSection` does, usually with a
  /// [GlassListAccessory.outlineDisclosure] over the rows it holds: at least
  /// 40.33 points tall, its title 17 point semibold in the secondary color 10
  /// points from its top and bottom.
  ///
  /// It does not count as an outline level: its children stand at level 0.
  ///
  /// Measured on the iOS 27.2 simulator (lists passport, "headerMode
  /// .firstItemInSection and outline rows").
  final bool header = false,
  super.key,
}) extends StatefulWidget {
  /// Creates a row.
  this
    : assert(
        indentationLevel == null || indentationLevel >= 0,
        'GlassListRow.indentationLevel is 0 or more, not '
        '$indentationLevel.',
      ),
      assert(
        title != null || child != null,
        'A GlassListRow needs a title, or a child in place of its texts.',
      );

  @override
  State<GlassListRow> createState() => _GlassListRowState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        IterableProperty<GlassListAccessory>(
          'accessories',
          accessories,
          defaultValue: const <GlassListAccessory>[],
        ),
      )
      ..add(ObjectFlagProperty<VoidCallback>.has('onPressed', onPressed))
      ..add(ObjectFlagProperty<VoidCallback>.has('onLongPress', onLongPress))
      ..add(DiagnosticsProperty<bool>('enabled', enabled, defaultValue: true))
      ..add(
        DiagnosticsProperty<bool>(
          'destructive',
          destructive,
          defaultValue: false,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'isSelected',
          isSelected,
          defaultValue: false,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'showsSeparator',
          showsSeparator,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassListStyle>('style', style, defaultValue: null),
      )
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'statesController',
          statesController,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<FocusNode>(
          'focusNode',
          focusNode,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>('autofocus', autofocus, defaultValue: false),
      )
      ..add(DiagnosticsProperty<Object>('id', id, defaultValue: null))
      ..add(
        DiagnosticsProperty<bool>('expanded', expanded, defaultValue: false),
      )
      ..add(
        IntProperty('indentationLevel', indentationLevel, defaultValue: null),
      )
      ..add(DiagnosticsProperty<bool>('header', header, defaultValue: false));
  }
}

// The control a row in editing shows at its leading side.
enum _EditKind() {
  delete,
  insert,
  select,
}

class _GlassListRowState() extends State<GlassListRow> {
  // The row keeps its state as its swipe to delete comes and goes around it.
  final _held = GlobalKey();

  final _swipe = GlassSwipeActionsController();

  // The width of the leading slot, which moves the separator's start.
  final _leadingWidth = ValueNotifier<double>(
    _Metrics.leadingWidth + _Metrics.leadingGap,
  );

  // The change into and out of editing, made the first time the row goes
  // into editing, and the controls it shows while it runs, kept until the
  // row rests out of editing.
  ListEditMotion? _editMotion;
  MotionSelection<double>? _editProgress;
  MotionSelection<bool>? _editGone;
  bool? _editing;
  _EditKind? _shownEdit;
  bool _shownGrip = false;

  ListEditMotion get _edit {
    if (_editMotion case final motion?) return motion;
    final motion = _editMotion = ListEditMotion(
      clock: MotionClockScope.of(context),
    );
    _editProgress = motion.select(
      (m) => m.progress.clamp(0.0, 1.0),
    );
    _editGone = motion.select((m) => m.restsOut)..addListener(_editEnded);
    return motion;
  }

  // The turn of an outline row's chevron, made the first time the row
  // shows one, following [GlassListRow.expanded] from then on.
  OutlineDisclosureMotion? _outline;
  MotionSelection<double>? _outlineTurnValue;

  ValueListenable<double> get _outlineTurn {
    final motion = _outline ??= OutlineDisclosureMotion(
      expanded: widget.expanded,
      clock: MotionClockScope.of(context),
    );
    motion.expand(motion.clock.now, expanded: widget.expanded);
    return _outlineTurnValue ??= motion.select(
      (m) => m.turn,
    );
  }

  // The selection around the row, while the row selects in it, and what the row
  // showed of it last.
  _GlassListSelectionState<Object>? _selection;
  Object? _pickedId;
  _RowPick? _pick;
  GlassMenuController? _pickMenu;
  RowMenuStates? _menuStates;

  // The list takes the keys: the row and its menu are no Tab stops there.
  FocusNode? _rowFocus;
  FocusNode? _menuFocus;

  _RowPick? _pickFrom(
    _GlassListSelectionState<Object>? selection,
    Object? id, {
    required bool menu,
  }) {
    if (selection != _selection) {
      _selection?._rows.remove(this);
      _selection = selection;
      selection?._rows.add(this);
    }
    _pickedId = selection == null ? null : id;
    return _pick = selection?.pickOf(id, menu: menu);
  }

  void _selectionChanged(_GlassListSelectionState<Object> selection) {
    final next = selection.pickOf(
      _pickedId,
      menu: _MenuScope.standsOver(context),
    );
    if (next != _pick) setState(() {});
  }

  @override
  void deactivate() {
    _selection?._rows.remove(this);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _selection?._rows.add(this);
  }

  // How far into editing the row is: 0 for a row never edited.
  ValueListenable<double> get _progress =>
      _editProgress ?? const AlwaysStoppedAnimation<double>(0);

  @override
  void dispose() {
    _editGone?.removeListener(_editEnded);
    _rowFocus?.dispose();
    _menuFocus?.dispose();
    _menuStates?.dispose();
    _swipe.dispose();
    _leadingWidth.dispose();
    super.dispose();
  }

  void _editEnded() {
    if (!mounted || !(_editGone?.value ?? false) || (_editing ?? false)) {
      return;
    }
    if (_shownEdit == null && !_shownGrip) return;
    setState(() {
      _shownEdit = null;
      _shownGrip = false;
    });
  }

  // Into or out of editing: at once at the first build, on the table
  // spring after.
  void _syncEdit({required _EditKind? edit, required bool grip}) {
    final editing = edit != null || grip;
    if (edit != null) _shownEdit = edit;
    if (grip) _shownGrip = true;
    if (_editing == editing) return;
    final first = _editing == null;
    _editing = editing;
    if (first && !editing) return;
    final motion = _edit;
    motion.edit(motion.clock.now, editing: editing, animated: !first);
  }

  void _measureLeading(double t, Size size) => _leadingWidth.value = size.width;

  GlassListAccessory? _listed(_AccessoryKind kind) => widget.accessories
      .where((accessory) => accessory._kind == kind)
      .firstOrNull;

  // How far the trailing glyphs [after] one and the end inset of the [last]
  // one stand from the row's end: UIKit's end inset of the glyph that ends
  // the row, and the gaps and widths of those after.
  static double _trailingInset(
    List<GlassListAccessory> after, {
    required GlassListAccessory last,
    required ({Size chevron, Size checkmark}) glyphs,
    required bool accessibility,
  }) {
    final end = switch (last._kind) {
      _AccessoryKind.outlineDisclosure => _Metrics.outlineEndInset,
      _AccessoryKind.checkmark =>
        accessibility ? _Metrics.accessoryInset : _Metrics.checkmarkInset,
      _AccessoryKind.detail => _Metrics.infoInset,
      _ => _Metrics.accessoryInset,
    };
    var inset = end;
    for (final accessory in after) {
      inset +=
          _Metrics.gap +
          switch (accessory._kind) {
            _AccessoryKind.checkmark => glyphs.checkmark.width,
            _AccessoryKind.detail => _Metrics.infoSize,
            _AccessoryKind.outlineDisclosure => _Metrics.outlineSize,
            _AccessoryKind.label || _AccessoryKind.custom => 0,
            _ => glyphs.chevron.width,
          };
    }
    return inset;
  }

  // The row's id: its list's, or its own.
  Object? _idIn(BuildContext context) {
    final listed = RawGlassList.maybeIdOf(context);
    assert(
      widget.id == null || listed == null || widget.id == listed,
      'The row of id ${widget.id} stands at the id $listed in its section.',
    );
    return listed ?? widget.id;
  }

  // How deep the row indents: its own level, or its list's.
  int _levelIn(BuildContext context) {
    final listed = RawGlassList.levelOf(context);
    final own = widget.indentationLevel;
    final level = listed == null ? 0 : math.max(listed, 0);
    assert(
      own == null || listed == null || own == level,
      'The row of indentationLevel $own stands at the level $listed in its '
      "section's outline.",
    );
    return own ?? level;
  }

  @override
  Widget build(BuildContext context) {
    final place = _RowPlace.maybeOf(context);
    final section = place?.look ?? _sectionLook(context, null);
    final look = widget.style?.merge(section) ?? section;
    final editing = GlassListEditing.maybeOf(context);
    final id = _idIn(context);
    bool shows(_AccessoryKind kind) => !(_listed(kind)?.hidden ?? false);
    final delete = _listed(_AccessoryKind.delete);
    final insert = _listed(_AccessoryKind.insert);
    assert(
      delete == null || insert == null,
      'A GlassListRow has GlassListAccessory.delete and '
      'GlassListAccessory.insert at once: keep one.',
    );
    final edit = editing == null || !editing.editing
        ? null
        : editing.selects && id != null && shows(_AccessoryKind.multiselect)
        ? _EditKind.select
        : delete != null && !delete.hidden
        ? _EditKind.delete
        : insert != null && !insert.hidden
        ? _EditKind.insert
        : null;
    assert(
      edit != _EditKind.select || editing!.accepts(id),
      'The row of id $id (${widget.title ?? widget.child}) has an id its '
      "GlassListEditing's selection does not hold.",
    );
    final picked = edit == _EditKind.select && editing!.isSelected(id);
    final grip =
        editing != null &&
        editing.editing &&
        shows(_AccessoryKind.reorder) &&
        RawGlassList.reordersOf(context);
    final edits = edit != null || grip;
    final shown = [
      for (final accessory in widget.accessories)
        if (!accessory._kind.edits && accessory._showsWhile(edits: edits))
          accessory,
    ];
    final buttons = shown.where(
      (a) =>
          a._kind == _AccessoryKind.detail ||
          a._kind == _AccessoryKind.outlineDisclosure,
    );
    assert(
      buttons.length <= 1,
      'A GlassListRow shows one info button or outline chevron, and its '
      'accessories have ${buttons.length}.',
    );
    final button = buttons.firstOrNull;
    assert(
      button == null ||
          !shown
              .skip(shown.indexOf(button))
              .any(
                (a) =>
                    a._kind == _AccessoryKind.label ||
                    a._kind == _AccessoryKind.custom,
              ),
      'A GlassListAccessory of your own or a label stands before the info '
      'button or the outline chevron: put it earlier in accessories.',
    );
    final outline = button?._kind == _AccessoryKind.outlineDisclosure;
    final check = shown.any((a) => a._kind == _AccessoryKind.checkmark);
    final glyphs = _Metrics.marksAt(
      GlassTextRole.body.sizeFor(GlassTextScale.of(context).scaler),
    );
    final strings = GlassLocalizations.of(context);
    final turn = outline ? _outlineTurn : null;
    _syncEdit(edit: edit, grip: grip);
    final menus = id == null ? null : _MenuScope.maybeOf(context)?.menu;
    assert(
      menus == null || menus._accepts(id),
      'The row of id $id (${widget.title ?? widget.child}) has an id of '
      'type ${id.runtimeType}, not the ${menus._idType} its '
      'GlassListContextMenu takes.',
    );
    final around = edits || id == null
        ? null
        : _SelectionScope.maybeOf(context);
    final selection = around != null && around.takes(id) ? around : null;
    assert(() {
      if (edits || widget.onPressed != null || !widget.enabled) return true;
      final around = _SelectionScope.maybeOf(context);
      if (around == null || around.widget.ids.isEmpty) return true;
      if (id == null || !around.canHave(id)) {
        debugTellNotSelectable(
          around,
          id: id,
          type: around.idType,
          row: widget.title ?? widget.child,
        );
      }
      return true;
    }(), 'says what is wrong');
    final pick = _pickFrom(selection, id, menu: menus != null);
    final primary = menus == null || !menus._acts ? null : menus._act;
    final onPressed = edit == _EditKind.select
        ? () => editing!.toggle(id)
        : edits
        ? null
        : selection != null
        ? () => selection.tapped(id!, MotionClockScope.of(context).now)
        : widget.onPressed ??
              (primary == null || (editing?.editing ?? false)
                  ? null
                  : () => primary({id}));
    final row = RawGlassListRow(
      key: menus == null ? _held : null,
      onPressed: onPressed,
      onLongPress: edits ? null : widget.onLongPress,
      enabled: widget.enabled,
      isSelected: edit == _EditKind.select
          ? picked
          : !edits && (pick?.selected ?? widget.isSelected || check),
      isHighlighted: edit == _EditKind.select
          ? picked
          : pick?.selected ?? widget.isSelected,
      isFocused: pick?.ringed,
      statesController: widget.statesController,
      focusNode: selection == null
          ? widget.focusNode
          : _rowFocus ??= FocusNode(
              debugLabel: 'GlassListRow',
              skipTraversal: true,
            ),
      autofocus: widget.autofocus,
      onInfoPressed: button?.onPressed,
      infoStatesController: button?.statesController,
      infoFocusNode: button?.focusNode,
      infoSemanticLabel:
          button?.semanticLabel ??
          _named(
            !outline
                ? strings.moreInfoLabel
                : widget.expanded
                ? strings.collapseLabel
                : strings.expandLabel,
          ),
      infoCenterInset: button == null
          ? 0
          : _trailingInset(
                  shown.sublist(shown.indexOf(button) + 1),
                  last: shown.last,
                  glyphs: glyphs,
                  accessibility: GlassTextScale.of(
                    context,
                  ).isAccessibilitySize,
                ) +
                (outline ? _Metrics.outlineSize : _Metrics.infoSize) / 2 +
                switch (place?.sides) {
                  null => 0,
                  final sides =>
                    context.isRightToLeft ? sides.left : sides.right,
                },
      infoBuilder: turn != null
          ? (context, details) => GlassHighlightPaint(
              statesListenable: details.statesListenable,
              focusColor: look.focusColor,
              hoverColor: _hover(look, details.states, context),
              shape: const LiquidOval(),
              child: GlassListRowMark.outlineDisclosure(
                turn: turn,
                color: StateColors(context, details.states)(
                  look.secondaryColor,
                ),
              ),
            )
          : button != null
          ? (context, details) => GlassHighlightPaint(
              statesListenable: details.statesListenable,
              focusColor: look.focusColor,
              hoverColor: _hover(look, details.states, context),
              shape: const LiquidOval(),
              child: _Glyph.info(
                look.iconColor!.resolve(_enabledLook(details.states))!,
              ),
            )
          : null,
      builder: (context, details) => _row(
        context,
        details,
        look: look,
        place: place,
        shown: shown,
        edit: edit,
        grip: grip,
        picked: picked,
        acts: onPressed != null,
      ),
    );
    var held = menus == null
        ? row
        : _withMenu(
            context,
            menus,
            row,
            editing: editing,
            id: id,
            pick: pick,
            hovers: onPressed != null && widget.enabled,
          );
    if (selection != null && selection.opens && widget.enabled) {
      held = RowActions(
        actions: {
          CustomSemanticsAction(label: strings.openLabel): _openFromReader,
        },
        child: held,
      );
    }
    if (delete == null) return held;
    return GlassSwipeActions(
      trailingFullSwipe: false,
      controller: _swipe,
      trailing: [
        if (edit == _EditKind.delete)
          GlassSwipeAction(
            title: strings.deleteLabel,
            destructive: true,
            onPressed: delete.onPressed!,
            confirm: delete.confirm,
          ),
      ],
      child: held,
    );
  }

  // A reader who moves from control to control does not hear which row each
  // one stands in.
  String _named(String control) => GlassLocalizations.of(context)
      .rowControlLabel(control, glassLabelTextOf(widget.title ?? widget.child));

  void _openFromReader() {
    if (_pickedId case final id?) _selection?.opened(id);
  }

  // A held row acts on the selection it is in, or on itself.
  Widget _withMenu(
    BuildContext context,
    GlassListContextMenu<Object?> menus,
    Widget row, {
    required GlassListEditingDetails? editing,
    required Object? id,
    required _RowPick? pick,
    required bool hovers,
  }) {
    final selected =
        editing != null && editing.editing && editing.isSelected(id);
    final entries = menus._entries(
      context,
      selected ? editing.selection : pick?.chosen ?? {id},
    );
    final selection = _selection;
    assert(
      selection == null ||
          _MenuScope.standsOver(selection.context) ||
          menuShortcuts(entries).isEmpty,
      'The menu of the row of id $id shows keys that its GlassListSelection, '
      'which has the focus, does not know of: put the GlassListContextMenu '
      'around the GlassListSelection, not inside it.',
    );
    return GlassContextMenu(
      controller: selection == null
          ? null
          : _pickMenu ??= GlassMenuController(),
      focusNode: selection == null
          ? null
          : _menuFocus ??= FocusNode(
              debugLabel: 'GlassListRow.menu',
              skipTraversal: true,
            ),
      statesController: hovers ? _menuStates ??= RowMenuStates() : null,
      onOpen: selection == null ? null : () => selection.menuOpened(id!),
      key: _held,
      menuChildren: entries,
      enabled: entries.isNotEmpty,
      style: menus.style,
      child: row,
    );
  }

  static Set<WidgetState> _enabledLook(Set<WidgetState> states) =>
      states.difference(const {WidgetState.disabled});

  static Color _hover(
    GlassListStyle look,
    Set<WidgetState> states,
    BuildContext context,
  ) =>
      look.hoverColor ??
      GlassHighlights.hoverFillOf(_overlay(look, states, context));

  // What [look] fills a row with in [states]: in a sidebar, where a touch fills
  // nothing, what a selection does.
  static Color _overlay(
    GlassListStyle look,
    Set<WidgetState> states,
    BuildContext context,
  ) =>
      StateColors(context, states).maybe(look.overlayColor) ??
      StateColors(context, {...states, .selected})(look.overlayColor);

  Widget _row(
    BuildContext context,
    GlassListRowDetails details, {
    required GlassListStyle look,
    required _RowPlace? place,
    required List<GlassListAccessory> shown,
    required _EditKind? edit,
    required bool grip,
    required bool picked,
    required bool acts,
  }) {
    final states = details.states;
    final strings = GlassLocalizations.of(context);
    final edits = switch (edit) {
      _EditKind.delete => _listed(_AccessoryKind.delete),
      _EditKind.insert => _listed(_AccessoryKind.insert),
      _EditKind.select || null => null,
    };
    final color = StateColors(context, states);
    final secondary = color(look.secondaryColor);
    final destructive =
        widget.destructive && !states.contains(WidgetState.disabled)
        ? GlassDynamicColor.resolve(look.destructiveColor!, context)
        : null;
    final scale = GlassTextScale.of(context);
    final body = GlassTextRole.body.sizeFor(scale.scaler);
    final glyphs = _Metrics.marksAt(body);
    final layout = place?.layout ?? GlassListLayout.insetGrouped;
    final titleRole = widget.header ? _Metrics.header : _Metrics.body;
    final titleScale = scale.forRole(titleRole);
    final titleStyle = titleScale.resolve(
      GlassTheme.textStyleOf(context, titleRole)
          .merge(widget.header ? layout.headerTextStyle : null)
          .merge(look.titleTextStyle)
          .copyWith(
            color:
                destructive ??
                (widget.header ? secondary : color(look.foregroundColor)),
          ),
    );
    Widget label(Widget child, GlassTextRole role, TextStyle? own) {
      final scaled = scale.forRole(role);
      return DefaultTextStyle(
        style: scaled.resolve(
          GlassTheme.textStyleOf(
            context,
            role,
          ).merge(own).copyWith(color: secondary),
        ),
        child: scaled.apply(_LabelHeight(child: child)),
      );
    }

    final inset = layout.contentInset;
    final sides = place?.sides ?? EdgeInsets.zero;
    final (startSide, endSide) = context.isRightToLeft
        ? (sides.right, sides.left)
        : (sides.left, sides.right);
    final padding = look.contentPadding?.resolve(Directionality.of(context));
    final level = _levelIn(context);
    final indent = _Metrics.indentationWidth * level;
    final start =
        indent +
        switch (padding) {
          null when level > 0 => _Metrics.indentedInset,
          null => inset,
          final padding =>
            Directionality.of(context) == TextDirection.ltr
                ? padding.left
                : padding.right,
        };
    final end = switch (padding) {
      null => inset,
      final padding =>
        Directionality.of(context) == TextDirection.ltr
            ? padding.right
            : padding.left,
    };
    final leading = widget.leading;
    final subtitle = widget.subtitle;
    final detail = switch (widget.detail) {
      null => null,
      final detail => label(detail, _Metrics.body, look.detailTextStyle),
    };
    final restEnd = shown.isEmpty
        ? end
        : _trailingInset(
            const [],
            last: shown.last,
            glyphs: glyphs,
            accessibility: scale.isAccessibilitySize,
          );
    final editStart = _shownEdit != null
        ? _Metrics.editingInset + indent
        : start;
    final editEnd = _shownGrip
        ? _Metrics.gripEndInset + _Metrics.gripWidth + _Metrics.gripGap
        : restEnd;
    // A row that highlights has more than the card's color under its control,
    // and one that has just gone out of the list still fades.
    final highlights =
        acts ||
        states.contains(WidgetState.focused) ||
        widget.onPressed != null ||
        widget.isSelected ||
        details.highlight.value > 0;
    final card = place != null && !highlights
        ? StateColors(context, const {})(place.look.backgroundColor)
        : null;
    final titles = DefaultTextStyle(
      style: titleStyle,
      child:
          widget.child ??
          _Titles(
            spacing: layout.subtitleGap,
            children: [
              if (widget.title case final title?)
                titleScale.apply(_LabelHeight(child: title)),
              if (subtitle != null)
                label(subtitle, layout.subtitleRole, look.subtitleTextStyle),
            ],
          ),
    );
    final vertical = widget.header
        ? layout.headerRowPadding
        : layout.rowPadding;
    final text = Padding(
      padding: EdgeInsets.only(
        top: padding?.top ?? vertical,
        bottom: padding?.bottom ?? vertical,
      ),
      child: Row(
        children: [
          if (leading != null) ...[
            MotionMeasure(
              onSize: _measureLeading,
              child: _LeadingSlot(
                width: layout.leadingWidthAt(body),
                gap: layout.leadingGap,
                child: _LeadingIcons(
                  size: _Metrics.leadingIconSizeAt(body),
                  color: destructive ?? look.iconColor!.resolve(states)!,
                  child: leading,
                ),
              ),
            ),
          ],
          Expanded(
            child: KeptChild(
              around: (titles) => switch (detail) {
                null => titles,
                final detail => _ValueRow(
                  stacked: scale.isAccessibilitySize,
                  text: titles,
                  detail: detail,
                ),
              },
              child: titles,
            ),
          ),
        ],
      ),
    );
    final row = _AccessoryRow(
      minHeight: widget.header
          ? layout.headerRowHeight
          : look.minRowHeight ??
                _Metrics.minRowHeightFor(scale, layout.minRowHeight),
      insets: _EditInsets(
        progress: _progress,
        editing: _editing ?? false,
        start: startSide + start,
        end: endSide + restEnd,
        editStart: startSide + editStart,
        editEnd: endSide + editEnd,
      ),
      leading: leading == null
          ? 0
          : layout.leadingWidthAt(body) + layout.leadingGap,
      textSize: body,
      children: [
        text,
        for (final accessory in shown)
          switch (accessory._kind) {
            _AccessoryKind.label => label(
              accessory.child!,
              _Metrics.body,
              look.detailTextStyle,
            ),
            _AccessoryKind.custom => GlassSolidBackdrop(
              color: card,
              child: accessory.child!,
            ),
            _AccessoryKind.checkmark => _Glyph.checkmark(
              look.iconColor!.resolve(_enabledLook(states))!,
              size: glyphs.checkmark,
            ),
            _AccessoryKind.detail => const SizedBox.square(
              dimension: _Metrics.infoSize,
            ),
            _AccessoryKind.outlineDisclosure => const SizedBox.square(
              dimension: _Metrics.outlineSize,
            ),
            _ => _Chevron(
              color: color(look.disclosureColor),
              size: glyphs.chevron,
            ),
          },
      ],
    );
    final lift = HeldLift.maybeOf(context) ?? MotionDragSource.liftOf(context);
    final separated =
        place != null &&
        (!place.last || place.endSeparator) &&
        (widget.showsSeparator ?? place.separators);
    // The row of a section keeps its place in the tree as its separator comes
    // and goes, with a row added after the last one or a footer.
    final surface = place == null
        ? row
        : _RowSeparator(
            color: separated ? color(look.separatorColor) : null,
            textStart: start,
            editTextStart: editStart,
            edit: separated ? _progress : null,
            indent: look.separatorIndent,
            endIndent: look.separatorEndIndent ?? inset,
            sides: sides,
            leadingWidth: !separated || leading == null ? null : _leadingWidth,
            line: separated ? SwipeLine.maybeOf(context) : null,
            lift: separated && !identical(lift, place.around) ? lift : null,
            direction: Directionality.of(context),
            child: row,
          );
    final shownEdit = _shownEdit;
    final rtl = context.isRightToLeft;
    final slide = _Metrics.editingInset - start;
    final marked = _RowStack(
      children: [
        surface,
        if (shownEdit != null)
          PositionedDirectional(
            start: startSide,
            width: _Metrics.editingInset,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              ignoring: edit == null,
              child: MotionTransition(
                offset: _edit.select(
                  (m) => Offset(
                    (rtl ? 1 : -1) * slide * (1 - m.progress.clamp(0.0, 1.0)),
                    0,
                  ),
                ),
                opacity: _editProgress,
                child: _EditMark(
                  kind: shownEdit,
                  picked: picked,
                  label: switch (shownEdit) {
                    _EditKind.delete => _named(strings.deleteLabel),
                    _EditKind.insert => _named(strings.insertLabel),
                    _EditKind.select => null,
                  },
                  focusColor: look.focusColor,
                  onPressed: switch (edit) {
                    _EditKind.delete => _swipe.open,
                    _EditKind.insert => edits?.onPressed,
                    _EditKind.select || null => null,
                  },
                  statesController: edits?.statesController,
                  focusNode: edits?.focusNode,
                ),
              ),
            ),
          ),
        if (_shownGrip)
          PositionedDirectional(
            end: endSide,
            width: _Metrics.gripWidth + _Metrics.gripEndInset,
            top: 0,
            bottom: 0,
            child: MotionTransition(
              opacity: _editProgress,
              child: _Grip(
                enabled: grip,
                semanticLabel: _named(strings.reorderLabel),
                color: GlassTheme.colorsOf(context).tertiaryLabel,
                focusColor: look.focusColor,
              ),
            ),
          ),
      ],
    );
    final builder = look.builder;
    return (builder ?? _body)(
      context,
      GlassListRowBodyDetails(
        states: details.states,
        statesListenable: details.statesListenable,
        highlight: details.highlight,
        pressed: details.pressed,
        highlights: highlights,
        onCard: place != null && !place.layout.isSidebar,
        style: builder == null ? look : _tinted(context, look),
        content: marked,
      ),
    );
  }

  // [look] with the tint of its icons as it is at [context], for a builder of
  // the app's, which may hand the color to a widget that resolves none.
  static GlassListStyle _tinted(BuildContext context, GlassListStyle look) {
    final tint = GlassTheme.tintOf(context);
    final icon = look.iconColor!;
    return look.copyWith(
      iconColor: WidgetStateProperty.resolveWith(
        (states) => switch (icon.resolve(states)) {
          final GlassDynamicColor color when color.isTintOfPlace => tint,
          final color => color,
        },
      ),
    );
  }

  static Widget _body(BuildContext context, GlassListRowBodyDetails details) =>
      GlassListRowBody(details: details);
}

/// A glass list row's default body, the part of its look a
/// [GlassListStyle.builder] may keep: the row's content under its focus
/// ring and fill, hover wash and press, the press in the style's overlay
/// color, or the content dimmed where the style has none for it, as in
/// [GlassListLayout.sidebar]. Focused from the keyboard, the row fills with its
/// tint at 0.12 under the ring, as a UIKit list cell does; the ring and the
/// fills follow the corners the card gives the row.
///
/// On a section's card on glass the press shifts the card's glass the rest
/// of the way to a selected cell instead of laying a fill over it.
///
/// Measured on the iOS 27.2 simulator (lists passport, "Spec - colors").
class const GlassListRowBody({
  /// The row's body details.
  required final GlassListRowBodyDetails details,
  super.key,
}) extends StatefulWidget {
  /// Creates a row's default body.
  this;

  @override
  State<GlassListRowBody> createState() => _GlassListRowBodyState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty('highlights', details.highlights))
      ..add(DiagnosticsProperty('onCard', details.onCard));
  }
}

class _GlassListRowBodyState() extends State<GlassListRowBody> {
  // The content keeps its state as the row comes to highlight, or no longer
  // does.
  final _content = GlobalKey();

  late _Selection _selection = _Selection(widget.details);

  @override
  void didUpdateWidget(GlassListRowBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    final GlassListRowBodyDetails(:highlight, :pressed) = widget.details;
    if (!identical(highlight, _selection._highlight) ||
        !identical(pressed, _selection._pressed)) {
      _selection = _Selection(widget.details);
    }
  }

  @override
  Widget build(BuildContext context) {
    final details = widget.details;
    final content = KeyedSubtree(key: _content, child: details.content);
    if (!details.highlights) return content;
    final look = details.style;
    final press = _GlassListRowState._overlay(look, details.states, context);
    // A row whose style fills nothing under a finger, as a sidebar's, dims its
    // content instead.
    final dims =
        look.overlayColor?.resolve({...details.states, .pressed}) == null;
    // A press on a stock card on glass shifts the card's glass the rest of
    // the way to a selected cell, reading it only while it shows; a row on
    // no card keeps the plain press.
    final vibrant = details.onCard && GlassMaterialContext.of(context).isGlass;
    final corners = HeldGround.cornersOf(context);
    final focuses = (look.focusColor?.a ?? 1) > 0;
    return GlassHighlightPaint(
      statesListenable: details.statesListenable,
      focusColor: look.focusColor,
      focusFillColor: focuses
          ? GlassDynamicColorInternal.tintOfPlace(
              GlassTheme.primaryColorOf(context) ?? GlassColors.systemBlue,
              alpha: _Metrics.focusFill,
            )
          : null,
      hoverColor:
          look.hoverColor ??
          (vibrant ? GlassHighlights.hoverFillOf(press) : null),
      pressColor: vibrant ? null : press,
      pressed: dims ? _selection : details.highlight,
      shape: LiquidRoundedSuperellipse.vertical(
        top: corners.topLeft.x,
        bottom: corners.bottomLeft.x,
      ),
      inside: true,
      child: vibrant
          ? GlassVibrantFill(
              color: press,
              vibrancy: _Metrics.pressVibrancy,
              strength: details.highlight,
              child: content,
            )
          : dims
          ? PressDim(
              dims: true,
              statesListenable: details.statesListenable,
              pressed: details.pressed,
              child: content,
            )
          : content,
    );
  }
}

// How strongly a row shows as the selected one: its highlight where no touch
// has it.
final class _Selection._(
  final ValueListenable<double> _highlight,
  final ValueListenable<double> _pressed,
) extends HeardThrough implements ValueListenable<double> {
  new(GlassListRowBodyDetails details)
    : this._(details.highlight, details.pressed);

  @override
  double get value => _pressed.value > 0 ? 0 : _highlight.value;

  @override
  Iterable<Listenable> get sources => [_highlight, _pressed];
}

class const _RowPlace({
  required final bool last,
  required final bool separators,
  required final GlassListLayout layout,
  // How far in from its sides the row keeps what it holds.
  required final EdgeInsets sides,
  // Whether the last row draws a separator too.
  required final bool endSeparator,
  required final GlassListStyle look,
  // The lift of what a drag takes with the whole section in it.
  required final ValueListenable<double>? around,
  required super.child,
}) extends InheritedWidget {
  static _RowPlace? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_RowPlace>();

  @override
  bool updateShouldNotify(_RowPlace oldWidget) =>
      last != oldWidget.last ||
      separators != oldWidget.separators ||
      layout != oldWidget.layout ||
      sides != oldWidget.sides ||
      endSeparator != oldWidget.endSeparator ||
      !identical(around, oldWidget.around) ||
      look != oldWidget.look;
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel.header({
    required this.look,
    required this.layout,
    required this.sides,
    required this.label,
    this.afterGap = false,
  }) : _header = true;

  const _SectionLabel.footer({
    required this.look,
    required this.layout,
    required this.sides,
    required this.label,
  }) : _header = false,
       afterGap = false;

  final GlassListStyle look;
  final GlassListLayout layout;
  final EdgeInsets sides;
  final Widget? label;
  final bool _header;

  // Whether a header's gap above it stands apart, as a pinned header's
  // does, so the header is its own height.
  final bool afterGap;

  @override
  Widget build(BuildContext context) {
    final label = this.label;
    if (label == null) {
      final empty = _header ? layout.noHeaderTop : layout.noFooterBottom;
      final spacing = look.sectionSpacing;
      return SizedBox(
        height: spacing == null || empty == 0
            ? empty
            : spacing * empty / (layout.noHeaderTop + layout.noFooterBottom),
      );
    }
    final role = _header ? _Metrics.header : _Metrics.footer;
    final scale = GlassTextScale.of(context, role: role);
    final style = scale.resolve(
      GlassTheme.textStyleOf(context, role)
          .merge(_header ? layout.headerTextStyle : null)
          .merge(_header ? look.headerTextStyle : look.footerTextStyle)
          .copyWith(
            color: StateColors(context, const {})(look.secondaryColor),
          ),
    );
    final text = Padding(
      padding:
          sides +
          EdgeInsets.fromLTRB(
            layout.contentInset,
            _header
                ? layout.headerTop - (afterGap ? layout.headerGap : 0)
                : layout.footerTop,
            layout.contentInset,
            _header ? layout.headerBottom : layout.footerBottom,
          ),
      // A node of its own, or the footer would read with the header, as one
      // heading above the rows.
      child: Semantics(
        container: true,
        header: _header,
        child: GlassTextOfRole(
          style: style,
          child: scale.apply(_LabelHeight(child: label)),
        ),
      ),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: _header ? layout.minHeaderHeight : 0,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [text],
      ),
    );
  }
}
