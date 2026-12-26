import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// The widgets that built what [creator] made ([RenderObject.debugCreator]),
/// from the innermost out, for a message to name glass by.
///
/// The dozen names a creator prints are the glass's own, below the widget the
/// app wrote. So only widgets that build others are named, and of those not
/// what is private or an everyday part of Flutter's.
@internal
String debugBuiltBy(Object creator) {
  if (creator is! DebugCreator) return '$creator';
  final own = '${creator.element.widget.runtimeType}';
  final names = [if (!own.startsWith('_')) own];
  creator.element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is StatelessWidget || widget is StatefulWidget) {
      final name = '${widget.runtimeType}';
      if (!name.startsWith('_') &&
          !name.contains('<') &&
          !_everyday.contains(name)) {
        names.add(name);
      }
    }
    return names.length < 8;
  });
  return names.isEmpty ? '$creator' : names.join(' ← ');
}

const _everyday = {
  'Actions',
  'Builder',
  'Focus',
  'FocusScope',
  'KeyedSubtree',
  'LayoutBuilder',
  'ListenableBuilder',
  'NotificationListener',
  'RawGlassLayer',
  'Shortcuts',
  'StatefulBuilder',
};
