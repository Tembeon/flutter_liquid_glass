part of 'package:apple_liquid_glass/src/motions/menu_motion.dart';

/// How a menu's content fades, scales and leads as the menu opens and
/// closes.
extension _MenuContentMotion on MenuMotion {
  double _contentOpacityAt(double t) {
    if (_fading) return _progress.valueAt(t).clamp(0.0, 1.0);
    if (_phase == _Phase.idle) {
      return Ramp.fraction(
        _progress.valueAt(t),
        _tuning.contentFadeStart,
        _tuning.contentFadeEnd,
      );
    }
    return _contentFade.at(_progress.valueAt(t + _tuning.fadeLead));
  }

  // A fresh opening fades from the measured start; a reversed close from
  // where the menu stands.
  void _fadeIn(double t, {required double from, required bool fresh}) {
    final p = _progress.valueAt(t + _tuning.fadeLead);
    _contentFade = Ramp(
      from: from,
      to: 1,
      start: fresh ? _tuning.contentFadeStart : p,
      end: _tuning.contentFadeEnd,
    );
  }

  void _fadeOut(double t, {required double from}) {
    final p = _progress.valueAt(t + _tuning.fadeLead);
    _contentFade = Ramp(
      from: from,
      to: 0,
      start: p,
      end: MenuMotion._closeEnd(p, _tuning.contentCloseFadeEnd),
    );
  }

  double _contentScale(MenuBlob menu) =>
      menu.scale + _tuning.contentKickScale * _relativeKick;

  Rect get _contentRectUnflexed {
    if (_cardContainerActive) {
      final frame = menuRect;
      final scale = contentScale;
      final at = _source.origin + (frame.topLeft - _source.origin) * scale;
      return Rect.fromLTWH(
        at.dx,
        at.dy,
        frame.width * scale,
        frame.height * scale,
      );
    }
    final menu = _frame.unflexedBlob;
    final frame = menuRect;
    final scale = _contentScale(menu);
    final width = frame.width * scale;
    final height = frame.height * scale;
    final shape = menu.rect;
    final card = _stack.focus;
    if (card != null && !_fading) {
      final f = ((1 - progress) / _tuning.cardCloseCenter).clamp(0.0, 1.0);
      final middle = frame.height / 2;
      final focus = card.top + math.min(card.layout.height, _cap) / 2;
      final anchor = middle + (focus - middle) * f;
      return Rect.fromLTWH(
        shape.center.dx - width / 2,
        shape.center.dy - anchor * scale,
        width,
        height,
      );
    }
    if (frame.height > frame.width) {
      return Rect.fromLTWH(
        shape.center.dx - width / 2,
        shape.top,
        width,
        height,
      );
    }
    return Rect.fromCenter(center: shape.center, width: width, height: height);
  }

  double get _leadingProgress => _phase == _Phase.idle
      ? progress
      : _progress.valueAt(now + _tuning.fadeLead);
}
