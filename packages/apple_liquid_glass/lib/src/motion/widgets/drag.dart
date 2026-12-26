import 'package:apple_liquid_glass/src/motion/widgets/announce.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// What a drag does with the things it carries.
///
/// UIKit: `UIDropOperation`. SwiftUI: `DropOperation`.
enum MotionDragOperation() {
  /// They leave where they were: the place they were lifted from is empty
  /// while they are carried.
  move,

  /// They stay where they were, and what is carried is another of each.
  copy,
}

/// How a place that takes drops stands to the drag that runs.
///
/// See also:
///
///  * `MotionDropTarget`, which shows it.
enum MotionDropPhase() {
  /// Nothing is carried that the place would take.
  idle,

  /// Something the place would take is carried, elsewhere.
  offered,

  /// It is held over the place, which takes it on release.
  over,
}

/// What was dropped, and where: what an app changes its data by, once, as the
/// finger lets go.
///
/// ```dart
/// onDrop: (drop) => setState(() {
///   for (final other in columns) {
///     other.cards = drop.outOf(other.cards);
///   }
///   column.cards = drop.into(column.cards);
/// }),
/// ```
///
/// See also:
///
///  * `MotionDropTarget`, `SliverMotionDragList` and `MotionDragLayout`, which
///    tell of it.
@immutable
final class const MotionDrop<T extends Object>({
  /// The things dropped, in the order they were carried in.
  required final List<T> items,

  /// Where they go among the items of a list or a layout, counted without
  /// [items] themselves: take them out of the list first, then insert them
  /// here. Zero on a `MotionDropTarget`, which has no items.
  final int index = 0,

  /// Whether they move or are copied.
  final MotionDragOperation operation = MotionDragOperation.move,
}) {
  /// Describes a drop of [items] at [index].
  this;

  /// [list] after the drop: [items] taken out of it where they were in it, and
  /// put in at [index].
  ///
  /// ```dart
  /// onDrop: (drop) => setState(() => tags = drop.into(tags)),
  /// ```
  List<T> into(List<T> list) => _without(list)..insertAll(index, items);

  /// [list] without [items]: what is left where they came from.
  ///
  /// The list a copy was made from keeps them.
  List<T> outOf(List<T> list) =>
      operation == MotionDragOperation.copy ? list : _without(list);

  List<T> _without(List<T> list) {
    final gone = items.toSet();
    return [
      for (final item in list)
        if (!gone.contains(item)) item,
    ];
  }

  @override
  String toString() => 'MotionDrop($items at $index, ${operation.name})';
}

/// What a drag has just done, for [MotionDragLook.tell].
enum MotionDragNews() {
  /// The things were picked up.
  lifted,

  /// They are held over a place, or over another gap of one.
  over,

  /// They were dropped there.
  dropped,

  /// They go back where they came from.
  returned,
}

/// A thing in the hand, as [MotionDragLook.carried] draws it.
@immutable
final class const MotionCarried({
  /// How far it is lifted: 0 where it lay, 1 in the hand, and back to 0 as it
  /// lands.
  ///
  /// It moves without a build.
  required final ValueListenable<double> lift,

  /// How many things are carried, on the one on top; 1 on those under it.
  required final int count,

  /// What the drag does.
  required final MotionDragOperation operation,

  /// Its corners, or null where the app does not say them.
  required final BorderRadius? borderRadius,
}) {
  /// Describes a carried thing.
  this;
}

/// How a drag looks and what it is called: the lifted thing, the places that
/// take it, and the words a screen reader offers.
///
/// This one draws nothing of its own and speaks English. `GlassScope` gives
/// its subtree one with a shadow, a count and a highlight. An app that wants
/// another extends either and gives it to a [MotionDragScope].
///
/// UIKit: `UIDragPreviewParameters` and the badge of a drag. Flutter:
/// `Draggable.feedback`.
base class const MotionDragLook() {
  /// Creates the look that adds nothing.
  this;

  /// How much larger a lifted thing is drawn than where it lay.
  double get scale => 1;

  /// Draws what lies around a [carried] thing, such as its shadow and the
  /// count of a stack, around [child], the thing itself.
  Widget carried(BuildContext context, MotionCarried carried, Widget child) =>
      child;

  /// Draws a place [child] that takes drops in its [phase].
  Widget target(
    BuildContext context,
    MotionDropPhase phase,
    BorderRadius borderRadius,
    Widget child,
  ) => child;

  /// Draws a thing [child] that can be lifted while the keyboard has it
  /// [focused], and offers [actions] to screen readers on it.
  Widget source(
    BuildContext context, {
    required Map<CustomSemanticsAction, VoidCallback> actions,
    required bool focused,
    required BorderRadius borderRadius,
    required Widget child,
  }) => actions.isEmpty
      ? child
      : Semantics(
          container: true,
          customSemanticsActions: actions,
          child: child,
        );

  /// The action that moves a thing to [place], or copies it there.
  String sendTo(
    BuildContext context,
    String place,
    MotionDragOperation operation,
  ) => switch (operation) {
    .move => 'Move to $place',
    .copy => 'Copy to $place',
  };

  /// The action that moves a thing one place towards the start of its list.
  String moveUp(BuildContext context) => 'Move up';

  /// The action that moves a thing one place towards the end of its list.
  String moveDown(BuildContext context) => 'Move down';

  /// What a screen reader says as a drag has done [news], or null for nothing.
  ///
  /// The [place] is the name of where the things are now, null where it has
  /// none; in a list they stand [at] one of its [of] positions, counted from 1.
  String? tell(
    BuildContext context,
    MotionDragNews news, {
    required MotionDragOperation operation,
    String? place,
    int? at,
    int? of,
  }) {
    final position = at == null ? null : 'position $at of $of';
    return switch (news) {
      .lifted => 'Picked up',
      .over => _told([place, position]),
      .dropped => _told([
        switch (operation) {
          .move => place == null ? 'Moved' : 'Moved to $place',
          .copy => place == null ? 'Copied' : 'Copied to $place',
        },
        position,
      ]),
      .returned => 'Put back',
    };
  }

  static String? _told(List<String?> parts) =>
      parts.nonNulls.isEmpty ? null : parts.nonNulls.join(', ');

  @override
  String toString() => '${objectRuntimeType(this, 'MotionDragLook')}()';
}

/// Gives the drags below it a [look].
///
/// See also:
///
///  * [MotionDragLook], what it gives.
class const MotionDragScope({
  /// The look of the drags below.
  required final MotionDragLook look,
  required super.child,

  /// Whether each thing below is a Tab stop, from which the keyboard picks it
  /// up; false below a list that takes the keys for its rows, as a
  /// `GlassListSelection` does, which passes a [MotionPickUpIntent] on to the
  /// one it stands on.
  final bool takesFocus = true,
  super.key,
}) extends InheritedTheme {
  /// Gives [look] to the drags in [child].
  this;

  /// The look at [context], one that draws nothing of its own outside any
  /// scope.
  static MotionDragLook of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MotionDragScope>()?.look ??
      const MotionDragLook();

  /// Tells a screen reader that a thing of a list at [context] now stands at
  /// the index [to] of [of], in the words of [MotionDragLook.tell]: for one
  /// that an action of the reader moves with no drag, as that named
  /// [MotionDragLook.moveUp] does.
  static void tellMoved(
    BuildContext context, {
    required int to,
    required int of,
  }) {
    if (!SemanticsBinding.instance.semanticsEnabled) return;
    final text = MotionDragScopeInternal.lookOf(context).tell(
      context,
      .dropped,
      operation: .move,
      at: to + 1,
      of: of,
    );
    if (text == null) return;
    announce(
      context,
      text,
      clock: MotionClockScope.of(context),
      overlay: Overlay.maybeOf(context, rootOverlay: true),
    );
  }

  /// Whether a thing at [context] is a Tab stop ([takesFocus]).
  static bool takesFocusAt(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<MotionDragScope>()
          ?.takesFocus ??
      true;

  // What opens over the list stands outside it, where its keys do not reach.
  @override
  Widget wrap(BuildContext context, Widget child) =>
      MotionDragScope(look: look, child: child);

  @override
  bool updateShouldNotify(MotionDragScope oldWidget) =>
      look != oldWidget.look || takesFocus != oldWidget.takesFocus;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<MotionDragLook>('look', look))
      ..add(
        FlagProperty('takesFocus', value: takesFocus, ifFalse: 'no Tab stops'),
      );
  }
}

/// Package-internal members of [MotionDragScope].
@internal
extension MotionDragScopeInternal on MotionDragScope {
  /// The look at [context], for something that asks it once.
  static MotionDragLook lookOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<MotionDragScope>()?.look ??
      const MotionDragLook();
}

/// Asks the thing that has the focus to be picked up by the keyboard.
///
/// See also:
///
///  * `MotionDragSource`, which answers it.
class const MotionPickUpIntent({
  /// Whether a part inside the thing may have the focus, such as its button.
  final bool fromWithin = false,
}) extends Intent {
  /// Creates the intent.
  this;

  /// The keys that ask for it: Space on the thing itself, and Shift+Space on
  /// the thing or any control in it, which keeps Space for itself.
  static const Map<ShortcutActivator, Intent> defaultShortcuts = {
    SingleActivator(LogicalKeyboardKey.space, includeRepeats: false):
        MotionPickUpIntent(),
    SingleActivator(
      LogicalKeyboardKey.space,
      shift: true,
      includeRepeats: false,
    ): MotionPickUpIntent(
      fromWithin: true,
    ),
  };
}
