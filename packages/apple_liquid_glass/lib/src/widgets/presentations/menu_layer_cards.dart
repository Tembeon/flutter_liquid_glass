import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_motion.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor_look.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_content.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_entries.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_layer_highlight.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_layer_scope.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_layer_scroll.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_parts.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_rows.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_style.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_submenu_header.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The trees of an open menu's cards: the root list in its scroll view and
/// each submenu card on its glass, with their rows, highlight and header,
/// following the motion's frames without a rebuild.
@internal
class MenuLayerCards(
  final MenuLayerScope _layer, {

  /// The cards' scrolling.
  required final MenuLayerScroll scroll,

  /// The highlight the cards' rows show.
  required final MenuLayerHighlight highlight,
}) {
  /// Creates the cards of the layer it is given, which scroll with [scroll]
  /// and whose rows show [highlight].
  this;

  final Map<MenuLayout, (Set<int>, MenuCardHighlight, Widget)> _rows =
      Map.identity();
  GlassMenuStyle? _rowsStyle;

  MenuMotion get _motion => _layer.motion;

  // Of the card on top alone: those under it and those that leave lie in the
  // menu's content, which is blurred as one.
  late final _topBlur = MotionSelection<double>(() {
    final motion = _layer.frames.value;
    return GlassFrame.visibleBlur(
      motion.cardBlur / (motion.contentScale * motion.cards.last.scale),
    );
  }, clock: _layer.frames.clock);

  double get _width => _motion.menuWidth;

  // The rows of [card], or of one that leaves beside the open one, null.
  Widget _rowsOf(
    int? card,
    MenuLayout layout,
    GlassMenuStyle style,
    Set<int> hidden,
  ) {
    if (style != _rowsStyle) {
      _rows.clear();
      _rowsStyle = style;
    }
    final lit = highlight.cardOf(card);
    final cached = _rows[layout];
    if (cached case (final was, final heard, final rows)
        when setEquals(was, hidden) && identical(heard, lit)) {
      return rows;
    }
    final rows = RepaintBoundary(
      child: DefaultTextStyle(
        style: GlassTextScale.of(
          _layer.context,
          role: MenuLook.titleRole,
        ).resolve(style.textStyle!),
        child: MenuRows(
          layout: layout,
          style: style,
          hidden: hidden,
          highlight: lit,
          content: _layer.content,
        ),
      ),
    );
    _rows[layout] = (hidden, lit, rows);
    return rows;
  }

  Widget _root(
    MenuLayout layout,
    GlassMenuStyle style, {
    required bool locked,
  }) {
    final content = SizedBox(
      key: _RowsKey(_motion.cardIdentity(0)),
      width: _width,
      height: layout.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          highlight.of(layout, style, 0),
          _rowsOf(0, layout, style, _layer.built.hidden[0]),
        ],
      ),
    );
    final body = _layer.built.scrolls[0]
        ? scroll.body(0, content, style)
        : OverflowBox(
            alignment: Alignment.topLeft,
            minHeight: layout.height,
            maxHeight: layout.height,
            child: content,
          );
    return ClipRSuperellipse(
      borderRadius: BorderRadius.circular(
        locked ? _motion.cornerRadius : 0,
      ),
      child: IgnorePointer(
        ignoring: locked,
        child: _driven(
          (motion) => Transform.translate(offset: Offset(0, -motion.rootShift)),
          child: body,
        ),
      ),
    );
  }

  /// Card [index], laid out as [layout] in [style], following the
  /// motion's frames: the root list, or a submenu card on its glass.
  Widget card(int index, MenuLayout layout, GlassMenuStyle style) {
    final width = _width;
    if (index == 0) {
      final built = _layer.built;
      final locked = built.layouts.length > 1 || built.leaving.isNotEmpty;
      return _driven(
        key: const ValueKey<int>(0),
        (motion) {
          final root = motion.cards[0];
          final s = root.scale;
          return menuPlacement(
            Rect.fromLTWH(
              width / 2 * (1 - s),
              0,
              width,
              motion.visibleRootHeight,
            ),
            Transform(
              alignment: Alignment.topLeft,
              transform: Matrix4.diagonal3Values(s, s, 1),
              child: Opacity(opacity: root.shownRowOpacity),
            ),
          );
        },
        child: _root(layout, style, locked: locked),
      );
    }
    // The rows of a card taller than the menu scroll under its header.
    final scrolls = _layer.built.scrolls[index];
    return _submenu(
      layout,
      style,
      index: index,
      identity: _motion.cardIdentity(index),
      hidden: _layer.built.hidden[index],
      blur: index == _layer.built.layouts.length - 1 ? _topBlur : null,
      height: scrolls ? _motion.cardHeight(index) : layout.height,
      now: () {
        final cards = _motion.cards;
        return index < cards.length
            ? (card: cards[index], parent: cards[index - 1])
            : null;
      },
      flex: () => _motion.cardFlex(index),
      glow: () => _motion.cardGlow(index),
      rowsIn: scrolls
          ? (top, rows) => _scrolled(index, layout, style, top, rows)
          : null,
    );
  }

  /// [leaving], which goes back into its row under the card that opened beside
  /// it: as it was, but for its touches.
  Widget leaving(MenuLeavingCard leaving, GlassMenuStyle style) {
    final (:identity, :layout, :hidden) = leaving;
    final scroll = _motion.scrollOf(identity);
    return _submenu(
      layout,
      style,
      index: null,
      identity: identity,
      hidden: hidden,
      blur: null,
      height: layout.height,
      now: () => _motion.leavingCard(identity),
      flex: () => _motion.leavingFlex(identity),
      glow: () => null,
      rowsIn: scroll == 0
          ? null
          : (top, rows) => Padding(
              padding: EdgeInsets.only(top: top),
              child: ClipRect(
                child: Transform.translate(
                  offset: Offset(0, -top - scroll),
                  child: rows,
                ),
              ),
            ),
    );
  }

  // A submenu card on its glass, where [now] has it and the card it grew out
  // of, null once it has gone. The rows of one that is scrolled stand in
  // [rowsIn], from the bottom of its header on.
  Widget _submenu(
    MenuLayout layout,
    GlassMenuStyle style, {
    required int? index,
    required Object identity,
    required Set<int> hidden,
    required ValueListenable<double>? blur,
    required double height,
    required ({MenuCard card, MenuCard parent})? Function() now,
    required ValueGetter<MenuFlexShape> flex,
    required ValueGetter<GlassTouchGlow?> glow,
    required Widget Function(double top, Widget rows)? rowsIn,
  }) {
    final width = _width;
    // A card that has just gone keeps its last frame until the layer
    // builds without it: the render objects hear the tick first.
    var last = now()!;
    ({MenuCard card, MenuCard parent}) shown() => last = now() ?? last;
    MenuCard card() => shown().card;

    MenuPlaced? header;
    for (final element in layout.elements) {
      if (element.kind == MenuPlacedKind.cardHeader) header = element;
    }
    double radius() => math.min(_motion.cornerRadius, card().rect.height / 2);
    final top = header?.rect.bottom ?? 0;
    final rows = Stack(
      key: _RowsKey(identity),
      clipBehavior: Clip.none,
      children: [
        highlight.of(layout, style, index),
        _rowsOf(index, layout, style, hidden),
      ],
    );
    // A card moves in the layer's tree as another covers or uncovers it, and
    // takes its scroll and what its free-form rows hold along.
    return _driven(
      key: GlobalObjectKey(identity),
      (motion) {
        final at = card();
        final frame = _menuCardShown(at, width);
        final MenuFlexShape(:shift, width: wider, height: taller) = flex();
        final center = frame.center + shift;
        final size = at.rect.size;
        final s = at.scale;
        return menuPlacement(
          Offset(
                center.dx - (frame.width + wider) / 2,
                center.dy - (frame.height + taller) / 2,
              ) &
              size,
          Transform(
            alignment: Alignment.topLeft,
            transform: Matrix4.diagonal3Values(
              s + wider / size.width,
              s + taller / size.height,
              1,
            ),
          ),
        );
      },
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          MenuBackground(
            live: _layer.frames,
            frameOf: () => GlassFrame(
              shape: LiquidRoundedRectangle(radius: radius()),
              glow: glow(),
              opacity: card().platterOpacity * _motion.cardMaterialOpacity,
            ),
            builder: (context, frame) =>
                style.background(context, frame, isSubmenu: true),
          ),
          MotionTransition(
            blur: blur,
            child: _driven(
              (_) => ClipRRect(
                clipper: MenuClip(
                  RRect.fromRectAndRadius(
                    Offset.zero & card().rect.size,
                    Radius.circular(radius()),
                  ),
                ),
              ),
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: width,
                maxWidth: width,
                minHeight: height,
                maxHeight: height,
                child: _driven(
                  (_) => Transform.translate(
                    offset: Offset(-card().rect.left, card().contentTop),
                  ),
                  child: SizedBox(
                    width: width,
                    height: height,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _driven(
                          (_) => Opacity(opacity: card().shownRowsOpacity),
                          child: rowsIn?.call(top, rows) ?? rows,
                        ),
                        if (header != null)
                          _driven(
                            (_) => Opacity(opacity: card().shownHeaderOpacity),
                            child: DefaultTextStyle(
                              style: GlassTextScale.of(
                                _layer.context,
                                role: MenuLook.titleRole,
                              ).resolve(style.textStyle!),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  _MenuCardHeader(
                                    header: header,
                                    row: _menuCardRow(shown()) ?? header,
                                    frame: MotionSelection(() {
                                      _layer.frames.value;
                                      return _menuCardHeaderAt(
                                        shown(),
                                        header!,
                                      );
                                    }, clock: _layer.frames.clock),
                                    style: style,
                                    content: _layer.content,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // [rows] of card [index] in a scroll view from [top] on, the bottom of the
  // header over them.
  Widget _scrolled(
    int index,
    MenuLayout layout,
    GlassMenuStyle style,
    double top,
    Widget rows,
  ) => IgnorePointer(
    ignoring: index < _layer.built.layouts.length - 1,
    child: Padding(
      padding: EdgeInsets.only(top: top),
      child: scroll.body(
        index,
        SizedBox(
          width: layout.width,
          height: layout.height - top,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                top: -top,
                width: layout.width,
                height: layout.height,
                child: rows,
              ),
            ],
          ),
        ),
        style,
      ),
    ),
  );

  MotionDriven _driven(
    SingleChildRenderObjectWidget Function(MenuMotion motion) template, {
    Widget? child,
    Key? key,
  }) => menuDriven(_layer.frames, template, child: child, key: key);
}

/// The rows of the card of an identity. They go into a scroll view while the
/// card has no room for them all, as one that grows under rows that came in,
/// and out of it again, and take what the free-form ones hold along.
class const _RowsKey(super.value) extends GlobalObjectKey;

/// The frame [card] shows at in the menu's content, scale included, in a menu
/// [width] wide.
Rect _menuCardShown(MenuCard card, double width) {
  final MenuCard(scale: s, :rect) = card;
  return Rect.fromLTWH(
    width / 2 + (rect.left - width / 2) * s,
    rect.top * s,
    rect.width * s,
    rect.height * s,
  );
}

/// The row the card [shown] grew out of, null once its list has none there.
MenuPlaced? _menuCardRow(({MenuCard card, MenuCard parent}) shown) {
  final MenuLayout(:targets, :elements) = shown.parent.layout;
  final source = shown.card.source;
  if (source == null || source >= targets.length) return null;
  final element = targets[source].element;
  return element < 0 ? null : elements[element];
}

/// The header of a submenu's card in its place: [style]'s builder, or the
/// default one.
class const _MenuCardHeader({
  required final MenuPlaced header,
  required final MenuPlaced row,
  required final MotionSelection<GlassMenuSubmenuHeaderFrame> frame,
  required final GlassMenuStyle style,
  required final MenuContent content,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final details = GlassMenuSubmenuHeaderDetails(
      entry: header.entry! as GlassSubmenu,
      element: header,
      row: row,
      frame: frame,
      metrics: content.metrics,
      textDirection: content.rtl ? TextDirection.rtl : TextDirection.ltr,
      style: style,
    );
    return Positioned.fromRect(
      rect: header.rect,
      // The header is the back target, described by its zone.
      child: ExcludeSemantics(
        child:
            style.submenuHeaderBuilder?.call(context, details) ??
            GlassMenuSubmenuHeader(details: details),
      ),
    );
  }
}

/// The [header] of a card now: its columns move from those of the row it grew
/// out of, scaled by the parent's scale, to its own.
GlassMenuSubmenuHeaderFrame _menuCardHeaderAt(
  ({MenuCard card, MenuCard parent}) shown,
  MenuPlaced header,
) {
  final (:card, :parent) = shown;
  final row = _menuCardRow(shown);
  final ratio = parent.scale / card.scale;
  final center = card.layout.width / 2;
  final q = card.progress.clamp(0.0, 1.0);
  double column(double source) {
    final from = center + (source - center) * ratio;
    return from + (source - from) * q;
  }

  final image = row?.imageCenter;
  return GlassMenuSubmenuHeaderFrame(
    titleStart: row == null ? header.titleStart : column(row.titleStart),
    imageCenter: image == null || header.imageCenter == null
        ? header.imageCenter
        : column(image),
    boldness: card.shownHeaderBold,
    chevronTurn: card.shownChevronTurn,
    separatorOpacity: card.shownPlatterOpacity,
  );
}
