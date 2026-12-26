// A GTK menu outlives the engine that opened it in a hot restart, and Dart
// ends the process when a signal calls a listener of an isolate that is gone:
// a menu still open must leave no handler behind.
//
// Needs GTK 3 and a display (`xvfb-run flutter test ...`), and skips without.
@TestOn('linux')
library;

import 'dart:ffi';
import 'dart:isolate';

import 'package:apple_liquid_glass/src/foundation/edit_menu.dart';
import 'package:apple_liquid_glass/src/foundation/edit_menu_linux.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final DynamicLibrary _gtk = DynamicLibrary.open('libgtk-3.so.0');

final _acquire = _gtk
    .lookupFunction<Int Function(Pointer<Void>), int Function(Pointer<Void>)>(
      'g_main_context_acquire',
    );
final _release = _gtk
    .lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>(
      'g_main_context_release',
    );
final _newWindow = _gtk
    .lookupFunction<Pointer<Void> Function(Int), Pointer<Void> Function(int)>(
      'gtk_window_new',
    );
final _show = _gtk
    .lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>(
      'gtk_widget_show',
    );
final _menusOf = _gtk
    .lookupFunction<
      Pointer<Pointer<Void>> Function(Pointer<Void>),
      Pointer<Pointer<Void>> Function(Pointer<Void>)
    >('gtk_menu_get_for_attach_widget');
final _destroy = _gtk
    .lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>(
      'gtk_widget_destroy',
    );
final _childrenOf = _gtk
    .lookupFunction<
      Pointer<Pointer<Void>> Function(Pointer<Void>),
      Pointer<Pointer<Void>> Function(Pointer<Void>)
    >('gtk_container_get_children');
final _activate = _gtk
    .lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>(
      'gtk_menu_item_activate',
    );

bool _startGtk() {
  try {
    return _gtk.lookupFunction<
          Int Function(Pointer<Void>, Pointer<Void>),
          int Function(Pointer<Void>, Pointer<Void>)
        >('gtk_init_check')(nullptr, nullptr) !=
        0;
    // How dart:ffi says that a library is missing.
    // ignore: avoid_catching_errors
  } on ArgumentError {
    return false;
  }
}

// Opens a menu over a window of its own and tells the window, or 0 where no
// menu opened.
void _openAndEnd(SendPort opened) {
  _acquire(nullptr);
  final window = _newWindow(0);
  _show(window);
  final session = LinuxEditMenu().show(
    rect: Rect.zero,
    anchor: Offset.zero,
    devicePixelRatio: 1,
    items: [
      SystemEditMenuItem(
        type: ContextMenuButtonType.copy,
        label: 'Copy',
        onPressed: () {},
      ),
    ],
    onClosed: () {},
  );
  _release(nullptr);
  opened.send(session == null ? 0 : window.address);
}

void main() {
  test(
    'a menu still open when its isolate ends calls nothing of it',
    () async {
      final opened = ReceivePort();
      final ended = ReceivePort();
      final isolate = await Isolate.spawn(
        _openAndEnd,
        opened.sendPort,
        onExit: ended.sendPort,
      );
      final window = Pointer<Void>.fromAddress(await opened.first as int);
      expect(window, isNot(nullptr), reason: 'no menu opened');
      isolate.kill();
      await ended.first;

      final menu = _menusOf(window).value;
      expect(menu, isNot(nullptr));
      // Either signal ended the process before.
      _activate(_childrenOf(menu).value);
      _destroy(window);
    },
    skip: _startGtk() ? false : 'no GTK 3 or no display',
  );
}
