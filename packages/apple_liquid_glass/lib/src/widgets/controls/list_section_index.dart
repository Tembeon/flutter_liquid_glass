import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/input.dart';
import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:flutter/widgets.dart';

/// A strip of section titles along a list's trailing edge that a finger
/// taps or slides along to jump between sections.
///
/// UIKit: a table's `sectionIndexTitles(for:)`, a collection view list's
/// `indexTitles(for:)`. SwiftUI: none. Flutter: none.
///
/// ```dart
/// GlassSectionIndex(
///   titles: letters,
///   onSelected: (index) => Scrollable.ensureVisible(
///     headers[index].currentContext!,
///   ),
///   child: list,
/// )
/// ```
///
/// The strip stands over [child] at its trailing edge, 15 points wide,
/// from the top to the bottom of the safe area, its titles 11 point
/// semibold in [color] (the theme's primary color by default), 13.79
/// points apart around its middle, with no background. A touch picks the
/// title under it at once and a slide picks every title it passes, each
/// with the selection haptic: [onSelected] hears the title's index, and the
/// app moves its list there, at once, as UIKit puts the section's header at
/// the top. Above the first title the finger keeps the first, below the
/// last the last; past the strip's ends it picks nothing until it comes
/// back, and lifting picks nothing more.
///
/// Fidelity. Measured on the iOS 27.2 simulator: the strip, its glyphs and the
/// titles 13.79 apart (list API passport, "Index glyphs and scrubbing"). Fitted
/// to the iOS 27.2 simulator's touches: the letters picked 13.56 apart around
/// the same middle (list API passport, "Index glyphs and scrubbing"). UIKit's
/// cards of an inset grouped table narrow beside it; here [child] keeps its
/// width.
///
/// See also:
///
///  * `GlassListSection` and `GlassSliverListSection`, the sections it jumps
///    between.
///  * `Scrollbar`, Flutter's way to scroll a long list.
class GlassSectionIndex extends StatefulWidget {
  /// Shows [titles] beside [child].
  const GlassSectionIndex({
    required this.titles,
    required this.onSelected,
    required this.child,
    this.color,
    super.key,
  });

  /// The titles, one per section, in the list's order.
  final List<String> titles;

  /// Called with the index of the title a touch picks.
  final ValueChanged<int> onSelected;

  /// The list.
  final Widget child;

  /// The titles' color, or null for the theme's primary color.
  final Color? color;

  /// The strip's width.
  static const double width = 15;

  /// The distance between two titles' centers.
  static const double titlePitch = 13.79;

  /// The distance between two titles' touch bands.
  static const double touchPitch = 13.56;

  @override
  State<GlassSectionIndex> createState() => _GlassSectionIndexState();
}

class _GlassSectionIndexState extends State<GlassSectionIndex> {
  late final _input = _IndexInput(this);
  late final List<Interaction> _interactions = [_input];
  double _height = 0;

  // The title a touch at [y] in the strip picks, or null past its ends.
  int? _titleAt(double y) {
    final count = widget.titles.length;
    if (count == 0 || y < 0 || y > _height) return null;
    final first = _height / 2 - count * GlassSectionIndex.touchPitch / 2;
    final index = ((y - first) / GlassSectionIndex.touchPitch).floor();
    return index.clamp(0, count - 1);
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final scale = GlassTextScale.fixed(context);
    final style = scale.resolve(
      TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: GlassTheme.tintOf(context, widget.color),
      ),
    );
    return Stack(
      children: [
        widget.child,
        PositionedDirectional(
          end: 0,
          top: padding.top,
          bottom: padding.bottom,
          width: GlassSectionIndex.width,
          child: LayoutBuilder(
            builder: (context, constraints) {
              _height = constraints.maxHeight;
              return InputRegion(
                interactions: _interactions,
                child: ExcludeSemantics(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final title in widget.titles)
                        SizedBox(
                          height: GlassSectionIndex.titlePitch,
                          child: Center(
                            child: Text(
                              title,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.visible,
                              textScaler: scale.scaler,
                              style: style,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// The strip's touch: a press picks at once and a slide picks on, held
/// against the list's scroll; each new title reaches the region as a
/// [ScrubChangeEvent], for its haptic.
final class _IndexInput extends Interaction {
  _IndexInput(this.state) : super(role: InteractionRole.control);

  final _GlassSectionIndexState state;
  bool _touching = false;
  int? _picked;

  @override
  bool get pressed => _touching;

  @override
  bool get dragged => _touching;

  @override
  Set<InputKind> get takes => const {InputKind.pointer};

  @override
  Set<Axis> get dragAxes => const {Axis.vertical};

  InteractionUpdate _pick(double time, double y, InteractionUpdate update) {
    final index = state._titleAt(y);
    if (index == _picked) return update;
    _picked = index;
    if (index == null) return update;
    state.widget.onSelected(index);
    return InteractionUpdate(
      verdict: update.verdict,
      events: [ScrubChangeEvent(time: time)],
    );
  }

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput() when accepts(input):
        _touching = true;
        _picked = null;
        return _pick(
          input.time,
          input.position.dy,
          const InteractionUpdate(verdict: .claimed),
        );
      case PointerMoveInput() when _touching:
        return _pick(input.time, input.position.dy, InteractionUpdate.none);
      case PointerUpInput() when _touching:
        _touching = false;
        _picked = null;
        return const InteractionUpdate(verdict: .recognized);
      case PointerCancelInput():
        _touching = false;
        _picked = null;
        return const InteractionUpdate(fails: true);
      default:
    }
    return InteractionUpdate.none;
  }
}
