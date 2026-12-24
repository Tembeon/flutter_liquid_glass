import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/src/foundation/android.g.dart';
import 'package:apple_liquid_glass/src/foundation/edit_menu.dart';
import 'package:flutter/widgets.dart' hide View;
import 'package:jni/jni.dart';
import 'package:jni_flutter/jni_flutter.dart';

/// Android's floating text toolbar, as a TextView shows it.
///
/// The toolbar starts from a view of its own laid over the selection inside
/// the FlutterView, a transparent one that takes no touch and that
/// accessibility skips: the window gives a plain `ActionMode.Callback` the
/// bounds of the view that started it as the content the toolbar stands by,
/// so it stands by the selection, as a TextView's `Callback2` places it.
final class AndroidEditMenu() implements SystemEditMenu {
  /// The toolbar of the activity the app's view lies in.
  this;

  // Flutter runs Dart on Android's main thread unless the app turned that
  // off; the toolbar's views and its callbacks live on that thread.
  late final bool _onMainThread = Looper.mainLooper?.isCurrentThread ?? false;

  // jni_flutter knows the activity of an engine its plugin is registered with,
  // and throws for any other: an app may start an engine with no plugins.
  late final bool _registered = () {
    final engine = PlatformDispatcher.instance.engineId;
    if (engine == null) return false;
    try {
      androidActivity(engine)?.release();
      return true;
    } on JThrowable catch (error) {
      error.release();
      return false;
    }
  }();

  // Android shows one floating toolbar a window: starting one finishes the
  // one before, which must not read as the system closing it.
  _ToolbarSession? _shown;

  @override
  bool get canShow => _onMainThread && _registered;

  @override
  SystemEditMenuSession? show({
    required Rect rect,
    required Offset anchor,
    required double devicePixelRatio,
    required List<SystemEditMenuItem> items,
    required VoidCallback onClosed,
  }) {
    if (!canShow) return null;
    _shown?.close();
    return _inFlutterView(
      (activity, flutterView) => _shown = _ToolbarSession.start(
        this,
        context: activity.as(Context.type),
        flutterView: flutterView,
        rect: rect,
        devicePixelRatio: devicePixelRatio,
        items: items,
        onClosed: onClosed,
      ),
    );
  }

  /// Ends the toolbar the app showed when a hot restart started Dart over: a
  /// tap on it asks Dart that is gone, and Android ends the app for want of an
  /// answer.
  void endLeftBehind() {
    if (!canShow) return;
    _inFlutterView((_, flutterView) {
      final helper = flutterView
          .as(View.type)
          .findViewById<View>(_ToolbarSession._helperId);
      if (helper != null) {
        _ToolbarSession._endFloatingFrom(helper);
        flutterView.removeView(helper);
        helper.release();
      }
      flutterView.release();
    });
  }

  // Calls [use] with the activity and the FlutterView in it, which [use]
  // releases; null where the app shows in none.
  static T? _inFlutterView<T>(
    T? Function(Activity activity, ViewGroup flutterView) use,
  ) {
    final engine = PlatformDispatcher.instance.engineId;
    if (engine == null) return null;
    final activity = androidActivity(engine)?.as(
      Activity.type,
      releaseOriginal: true,
    );
    if (activity == null) return null;
    try {
      final window = activity.window;
      final flutterView = _flutterViewUnder(window?.decorView);
      window?.release();
      return flutterView == null ? null : use(activity, flutterView);
    } finally {
      activity.release();
    }
  }

  static final _flutterViewClass = JClass.forName(
    'io/flutter/embedding/android/FlutterView',
  );

  // The first FlutterView in [root]'s tree, depth first; the views passed
  // over are released.
  static ViewGroup? _flutterViewUnder(View? root) {
    if (root == null) return null;
    if (root.isInstanceOf(_flutterViewClass)) {
      return root.as(ViewGroup.type, releaseOriginal: true);
    }
    if (root.isA(ViewGroup.type)) {
      final group = root.as(ViewGroup.type, releaseOriginal: true);
      try {
        for (var i = 0; i < group.childCount; i++) {
          if (_flutterViewUnder(group.getChildAt(i)) case final found?) {
            return found;
          }
        }
      } finally {
        group.release();
      }
      return null;
    }
    root.release();
    return null;
  }
}

final class _ToolbarSession._(
  final AndroidEditMenu _owner,
  final ViewGroup _flutterView,
  final View _helper,
  var List<SystemEditMenuItem> _items,
) implements SystemEditMenuSession {
  // Marks the helper view for [AndroidEditMenu.endLeftBehind], outside the
  // ids of resources and of View.generateViewId.
  static const _helperId = 0x676c6173;

  // Android ends the floating toolbar that is up before it asks the callback
  // of the next one, which here wants none.
  static void _endFloatingFrom(View view) {
    final callback = ActionMode$Callback.implement(
      $ActionMode$Callback(
        onCreateActionMode: (mode, menu) {
          mode?.release();
          menu?.release();
          return false;
        },
        onPrepareActionMode: (_, _) => false,
        onActionItemClicked: (_, _) => false,
        onDestroyActionMode: (_) {},
      ),
    );
    view.startActionMode$1(callback, ActionMode.TYPE_FLOATING)?.release();
    callback.release();
  }

  static _ToolbarSession? start(
    AndroidEditMenu owner, {
    required Context context,
    required ViewGroup flutterView,
    required Rect rect,
    required double devicePixelRatio,
    required List<SystemEditMenuItem> items,
    required VoidCallback onClosed,
  }) {
    final helper = View(context);
    context.release();
    helper.id = _helperId;
    helper.importantForAccessibility =
        View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS;
    final session = _ToolbarSession._(owner, flutterView, helper, items);
    // From the left whatever way the app's activity reads: with no gravity a
    // FrameLayout lays its children out from the right in a right-to-left one.
    final layout = FrameLayout$LayoutParams.new$5(
      1,
      1,
      Gravity.LEFT | Gravity.TOP,
    ).as(ViewGroup$LayoutParams.type, releaseOriginal: true);
    flutterView.addView$1(helper, layout);
    layout.release();
    session._place(rect, devicePixelRatio);
    // Android calls these on the app's main thread, where an error Dart throws
    // back into Java ends the app: the item's go to the zone, as an error in
    // any other callback does.
    session._callback = ActionMode$Callback.implement(
      $ActionMode$Callback(
        onCreateActionMode: (mode, menu) {
          mode?.release();
          menu?.release();
          return true;
        },
        onPrepareActionMode: (mode, menu) {
          mode?.release();
          if (menu == null) return false;
          session._fill(menu);
          menu.release();
          return true;
        },
        onActionItemClicked: (mode, item) {
          mode?.release();
          if (item == null) return false;
          final index = item.getItemId();
          item.release();
          if (index < 0 || index >= session._items.length) return false;
          Zone.current.runGuarded(session._items[index].onPressed);
          return true;
        },
        onDestroyActionMode: (mode) {
          mode?.release();
          session._mode?.release();
          session._mode = null;
          if (!session._closed) Zone.current.runGuarded(onClosed);
        },
      ),
    );
    session._mode = helper.startActionMode$1(
      session._callback,
      ActionMode.TYPE_FLOATING,
    );
    if (session._mode != null) return session;
    session.close();
    return null;
  }

  ActionMode$Callback? _callback;
  ActionMode? _mode;
  bool _closed = false;

  // Lays the helper view over [rect], in the FlutterView's pixels, at once
  // and for the FlutterView's next layout.
  void _place(Rect rect, double devicePixelRatio) {
    final left = (rect.left * devicePixelRatio).floor();
    final top = (rect.top * devicePixelRatio).floor();
    final width = math.max(1, (rect.right * devicePixelRatio).ceil() - left);
    final height = math.max(1, (rect.bottom * devicePixelRatio).ceil() - top);
    if (_helper.layoutParams case final layout?) {
      layout.width = width;
      layout.height = height;
      _helper.layoutParams = layout;
      layout.release();
    }
    _helper.layout(0, 0, width, height);
    _helper.x = left.toDouble();
    _helper.y = top.toDouble();
  }

  void _fill(Menu menu) {
    menu.clear();
    for (final (index, item) in _items.indexed) {
      final added = switch (_titleOf(item.type)) {
        final title? => menu.add$1(Menu.NONE, index, index, title),
        null => menu.add$2(
          Menu.NONE,
          index,
          index,
          item.label.toJString().as(CharSequence.type, releaseOriginal: true),
        ),
      };
      added?.release();
    }
  }

  static int? _titleOf(ContextMenuButtonType type) => switch (type) {
    ContextMenuButtonType.cut => R$string.cut,
    ContextMenuButtonType.copy => R$string.copy,
    ContextMenuButtonType.paste => R$string.paste,
    ContextMenuButtonType.selectAll => R$string.selectAll,
    _ => null,
  };

  @override
  void update({
    required Rect rect,
    required Offset anchor,
    required double devicePixelRatio,
    required List<SystemEditMenuItem> items,
  }) {
    if (_closed) return;
    final changed =
        items.length != _items.length ||
        [
          for (final (i, item) in items.indexed)
            item.type != _items[i].type || item.label != _items[i].label,
        ].any((differs) => differs);
    _items = items;
    _place(rect, devicePixelRatio);
    final mode = _mode;
    if (mode == null) return;
    if (changed) mode.invalidate();
    mode.invalidateContentRect();
  }

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    if (identical(_owner._shown, this)) _owner._shown = null;
    // Java holds the callback, and with it this session, until it collects it.
    _items = const [];
    _mode?.finish();
    _mode?.release();
    _mode = null;
    _flutterView.removeView(_helper);
    _helper.release();
    _flutterView.release();
    _callback?.release();
  }
}
