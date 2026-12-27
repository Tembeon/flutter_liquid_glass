import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/animation.dart' show PresenceStatus;

/// A presentation stacked on another, as the one below reads it: how far it
/// has come in, how it covers what lies under it.
///
/// UIKit stacks a sheet presented from inside a sheet on it: the lower one
/// recedes as the upper comes in docked, dims under it, and hides under a
/// floating one that has landed. A glass sheet publishes one of these to
/// the [GlassStackHost] of the presentation it was shown from, and an app's
/// own presentation can publish one to the host it reads with
/// `GlassPresentationBoundary.maybeStackHostOf`, to stack on a sheet the same
/// way.
///
/// The values are read in the frame's motion step. The presence notifies
/// its listeners once in each frame in which a value changed, and never
/// otherwise.
///
/// See also:
///
///  * [GlassStackHost], the presentation it stacks on.
abstract interface class GlassStackedPresence() implements Listenable {
  /// How far the presentation has come in, from 0 to 1.
  double get entry;

  /// How far it is docked, from 0 floating to 1 edge to edge at its
  /// largest: a docked presentation presses the one below back as it comes
  /// in.
  double get dock;

  /// How far it presses a docked presentation below it back, from 0 to 1:
  /// [entry] times [dock] for a presentation that only moves on its own.
  ///
  /// A sheet a finger holds presses back further than its way in, by
  /// UIKit's perspective law, and once let go moves the one below straight
  /// from there to where it comes to rest.
  double get recede;

  /// How strongly it dims what lies under it, from 0 to 1.
  double get dimming;

  /// Where it stands: a floating presentation below hides under it once it
  /// is [PresenceStatus.shown].
  PresenceStatus get presence;

  /// How strongly what is stacked on it dims it, from 0 to 1: it deepens
  /// the cover of the presentation below.
  double get stackedDimming;
}

/// A presentation that others stack on: it draws itself under the
/// [GlassStackedPresence] stacked on it.
///
/// A presentation places one for its content with
/// `GlassPresentationBoundary.stackHost`; a presentation shown from inside
/// it reads it with `GlassPresentationBoundary.maybeStackHostOf`, stacks its
/// presence as it comes in and unstacks it once it is gone. The next one may
/// come while the last one still leaves: a glass sheet draws under both, so
/// that nothing of it jumps.
///
/// A host draws what is stacked on it: it recedes and darkens under the
/// presence as a sheet does, so a presentation stacked on a host adds no
/// dimming over the page of its own. A glass sheet shown from inside a
/// host takes no page dim, and one shown from inside no host, or on a
/// navigator inside the host, dims the page as a first sheet.
///
/// See also:
///
///  * [GlassStackedPresence], what it draws under.
abstract interface class GlassStackHost() {
  /// Stacks [presence] on this presentation, over any stacked before it that
  /// is not gone yet.
  void stack(GlassStackedPresence presence);

  /// Takes [presence] off this presentation, if it is stacked on it.
  void unstack(GlassStackedPresence presence);

  /// How far the presentation is docked, from 0 floating to 1 edge to edge
  /// at its largest: a sheet stacked on a host docked at 1 rests a band
  /// below its top (UIKit's 10 points), as one stacked on a docked sheet
  /// does. A host that is no sheet answers 0.
  double get dock;
}

/// Marks where what a presentation shows begins, laid by its boundary
/// (`GlassPresentationBoundary`): what lies around the presentation says
/// nothing to what it shows where that asks with [ofSamePresentation].
@internal
class const PresentationEdge({required super.child, super.key})
    extends InheritedWidget {
  /// Begins the presentation [child].
  this;

  @override
  bool updateShouldNotify(PresentationEdge oldWidget) => false;
}

/// The nearest [T] around [context] where it lies in the same presentation, or
/// null: a container gives what it holds a button or a search field for its
/// bars, and a presentation shown from inside the container, and so built under
/// it, is no part of what it holds.
@internal
T? ofSamePresentation<T extends InheritedWidget>(BuildContext context) {
  final element = context.getElementForInheritedWidgetOfExactType<T>();
  if (element == null || !_inSamePresentation(context, element)) return null;
  return context.dependOnInheritedElement(element) as T;
}

/// Whether the nearest [T] around [context] lies in the same presentation.
@internal
bool isOfSamePresentation<T extends InheritedWidget>(BuildContext context) {
  final element = context.getElementForInheritedWidgetOfExactType<T>();
  return element != null && _inSamePresentation(context, element);
}

bool _inSamePresentation(BuildContext context, InheritedElement element) {
  final edge = context
      .getElementForInheritedWidgetOfExactType<PresentationEdge>();
  return edge == null || edge.depth < element.depth;
}
