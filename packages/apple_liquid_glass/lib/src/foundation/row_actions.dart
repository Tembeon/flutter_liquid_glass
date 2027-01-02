import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

typedef _Offered = ({
  Map<CustomSemanticsAction, VoidCallback> actions,
  VoidCallback? onLongPress,
});

/// What a widget around a row, such as its swipe actions or a held menu,
/// offers screen readers: [actions] by name and the long press.
///
/// A screen reader offers the actions of the node it reads, and a row or a
/// control is a node of its own, so each under it that mixes in
/// [RowActionsClaim] takes them, with those of the widgets around this one.
/// While none does, they stay on the node this stands in; beside one that
/// does, they stay there only while that node reads something, such as the
/// text of a card with a button.
///
/// In what a control builds in one of its zones they are the zone's
/// ([ZoneActions]), which has the node, and a second build of it offers
/// nothing.
@internal
class const RowActions({
  /// The actions a screen reader lists, or null for none.
  required final Map<CustomSemanticsAction, VoidCallback>? actions,

  /// The row, or what holds it.
  required final Widget child,

  /// What a long press does, or null for nothing.
  final VoidCallback? onLongPress,
  super.key,
}) extends StatefulWidget {
  @override
  State<RowActions> createState() => _RowActionsState();
}

class _RowActionsState()
    extends State<RowActions>
    with RowActionsClaim<RowActions> {
  final _claims = ValueNotifier<int>(0);
  ZoneActions? _zone;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final zone = MotionCopy.of(context) ? null : ZoneActions.maybeOf(context);
    if (identical(zone, _zone)) return;
    _zone?._offer(this, null);
    _zone = zone;
  }

  @override
  void dispose() {
    _zone?._offer(this, null);
    _claims.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final offered = (
      actions: {...?rowActions, ...?widget.actions},
      onLongPress: widget.onLongPress ?? onRowLongPress,
    );
    _zone?._offer(this, offered);
    return _RowActionsScope(
      offered: offered,
      claims: _claims,
      child: _zone == null
          ? _Unclaimed(
              offered: offered,
              claims: _claims,
              child: widget.child,
            )
          : widget.child,
    );
  }
}

/// Takes what the [RowActions] around a row or a control offer, for it to put
/// [rowActions] and [onRowLongPress] on the node it is.
@internal
mixin RowActionsClaim<T extends StatefulWidget> on State<T> {
  ValueNotifier<int>? _claimed;
  _Offered? _offered;

  /// The actions around the row, or null for none.
  Map<CustomSemanticsAction, VoidCallback>? get rowActions =>
      switch (_offered?.actions) {
        final actions? when actions.isNotEmpty => actions,
        _ => null,
      };

  /// What a long press on the row does, or null for nothing.
  VoidCallback? get onRowLongPress => _offered?.onLongPress;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = context
        .dependOnInheritedWidgetOfExactType<_RowActionsScope>();
    _offered = scope?.offered;
    final claims = scope?.claims;
    if (identical(claims, _claimed)) return;
    _claimed?.value -= 1;
    _claimed = claims;
    claims?.value += 1;
  }

  // As it leaves the tree: what is told of a claim may be gone by the time
  // this is disposed of, where a menu shows its content past its own place.
  @override
  void deactivate() {
    _claimed?.value -= 1;
    _claimed = null;
    super.deactivate();
  }
}

/// What the [RowActions] in the content of a zone offer, for the zone of an
/// `InputZones` to have: it is the zone that has the focus and the node, and
/// what it stands for has neither.
///
/// It notifies as an action comes or goes, never in a build; what an action
/// does is asked as it runs.
@internal
class ZoneActions({
  /// Whether what shows of the content is the second build of it, as the lens
  /// of a selector draws the item in it; null where the zone builds its content
  /// once.
  final bool Function()? showsCopy,
}) extends ChangeNotifier {
  // By who offers them, the innermost last, whose offer holds those around it.
  final _offers = <Object, _Offered>{};
  Map<CustomSemanticsAction, VoidCallback> _actions = const {};
  bool _holds = false;
  final _shared = <Type, Object>{};
  bool _disposed = false;

  /// What both builds of the content have as one, made by the first that asks.
  T shared<T extends Object>(T Function() make) {
    return (_shared[T] ??= make()) as T;
  }

  /// The actions a screen reader lists for the zone.
  Map<CustomSemanticsAction, VoidCallback> get actions => _actions;

  /// What a long press on the zone does, as the context menu key does: it opens
  /// the menu around its content. Null for nothing.
  VoidCallback? get onLongPress => _holds ? _hold : null;

  /// The zone whose content [context] is in, or null outside one.
  static ZoneActions? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ZoneActionsScope>()?.zone;

  /// The context menu key, for the zone to hear while it has an [onLongPress].
  late final Interaction menuKey = CommandInteraction(
    onContextMenu: (_) => _hold(),
  );

  void _hold() => _offers.values.lastOrNull?.onLongPress?.call();

  void _offer(Object by, _Offered? offered) {
    offered == null ? _offers.remove(by) : _offers[by] = offered;
    final now = _offers.values.lastOrNull;
    final names = now?.actions.keys ?? const <CustomSemanticsAction>[];
    final holds = now?.onLongPress != null;
    if (holds == _holds && listEquals([...names], [..._actions.keys])) return;
    _holds = holds;
    _actions = {
      for (final name in names)
        name: () => _offers.values.lastOrNull?.actions[name]?.call(),
    };
    tellApp(() {
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The content of a zone, whose [RowActions] are [zone]'s.
@internal
class const ZoneActionsScope({
  required final ZoneActions zone,
  required super.child,
  super.key,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(ZoneActionsScope oldWidget) =>
      !identical(zone, oldWidget.zone);
}

/// The states of a menu around a row that shows the pointer over it itself.
@internal
class RowMenuStates() extends WidgetStatesController {
  @override
  set value(Set<WidgetState> states) {
    final shown = states.difference(const {WidgetState.hovered});
    if (!setEquals(shown, value)) super.value = shown;
  }
}

/// A text that is a node of its own under [RowActions], such as a bar's title:
/// it takes what they offer, as a control does.
@internal
class const RowActionsText({required final Widget child, super.key})
    extends StatefulWidget {
  @override
  State<RowActionsText> createState() => _RowActionsTextState();
}

class _RowActionsTextState()
    extends State<RowActionsText>
    with RowActionsClaim<RowActionsText> {
  @override
  Widget build(BuildContext context) => Semantics(
    customSemanticsActions: rowActions,
    onLongPress: onRowLongPress,
    child: widget.child,
  );
}

class const _RowActionsScope({
  required final _Offered offered,
  required final ValueNotifier<int> claims,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_RowActionsScope oldWidget) =>
      !mapEquals(offered.actions, oldWidget.offered.actions) ||
      offered.onLongPress != oldWidget.offered.onLongPress;
}

// Offers what no row below has taken on the node [child] stands in, and
// what one has beside what else that node reads.
class const _Unclaimed({
  required final _Offered offered,
  required final ValueNotifier<int> claims,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderUnclaimed createRenderObject(BuildContext context) =>
      _RenderUnclaimed(offered, claims);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderUnclaimed renderObject,
  ) => renderObject.offered = offered;
}

class _RenderUnclaimed(var _Offered _offered, final ValueNotifier<int> claims)
    extends RenderProxyBox {
  _Offered get offered => _offered;
  set offered(_Offered value) {
    if (value == _offered) return;
    _offered = value;
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    claims.addListener(markNeedsSemanticsUpdate);
  }

  @override
  void detach() {
    claims.removeListener(markNeedsSemanticsUpdate);
    super.detach();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (claims.value == 0) {
      _offer(config);
    } else {
      config.childConfigurationsDelegate = _beside;
    }
  }

  void _offer(
    SemanticsConfiguration config, {
    Set<SemanticsAction> without = const {},
  }) {
    final (:actions, :onLongPress) = _offered;
    if (actions.isNotEmpty && !without.contains(SemanticsAction.customAction)) {
      config.customSemanticsActions = actions;
    }
    if (onLongPress != null && !without.contains(SemanticsAction.longPress)) {
      config.onLongPress = onLongPress;
    }
  }

  // The rows below are nodes of their own and not among [children], which
  // join the node this stands in: it has one long press and one list of
  // actions, and those of what is nearer win. What a [RowActions] below has put
  // there holds these too.
  ChildSemanticsConfigurationsResult _beside(
    List<SemanticsConfiguration> children,
  ) {
    final result = ChildSemanticsConfigurationsResultBuilder();
    children.forEach(result.markAsMergeUp);
    if (children.any((child) => child.label.isNotEmpty)) {
      final has = {
        for (final action in const [
          SemanticsAction.customAction,
          SemanticsAction.longPress,
        ])
          if (children.any((child) => child.getActionHandler(action) != null))
            action,
      };
      final offer = SemanticsConfiguration();
      _offer(offer, without: has);
      result.markAsMergeUp(offer);
    }
    return result.build();
  }
}
