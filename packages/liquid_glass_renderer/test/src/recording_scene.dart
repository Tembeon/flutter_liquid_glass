import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/composer/copy_read.dart';
import 'package:liquid_glass_renderer/src/composer/pinned_layer.dart';
import 'package:liquid_glass_renderer/src/plan/impeller.dart';

/// One call a [RecordingSceneBuilder] took, with those made inside it.
final class RecordedLayer {
  RecordedLayer(this.call, this.arguments, this.named);

  /// The method of the scene builder.
  final Symbol call;

  /// What it was given in place.
  final List<Object?> arguments;

  /// What it was given by name.
  final Map<Symbol, Object?> named;

  /// The calls between this push and its pop.
  final children = <RecordedLayer>[];

  static final _byEngine = Expando<RecordedLayer>();

  /// The pinned layers ([PinnedLayers]) this holds, each a filter and an
  /// offscreen target of its own, where the scene is drawn at [scale].
  Iterable<RecordedPass> passes([double scale = 1]) sync* {
    var inside = scale;
    if (call == #pushTransform) {
      final to = arguments.first! as Float64List;
      inside *= math.sqrt((to[0] * to[5] - to[1] * to[4]).abs());
    }
    if (_pinnedTo case final clip?) {
      yield RecordedPass(
        arguments.first! as ui.ImageFilter,
        (clip.arguments.first! as Rect).size,
        scale,
        content: clip._startsWithPass ? null : clip._contentClip,
      );
    }
    for (final child in children) {
      yield* child.passes(inside);
    }
  }

  /// Every call of [method] this holds.
  Iterable<RecordedLayer> all(Symbol method) sync* {
    if (call == method) yield this;
    for (final child in children) {
      yield* child.all(method);
    }
  }

  // The clip to its size a pinned layer holds after the picture that pins it,
  // or null for any other.
  RecordedLayer? get _pinnedTo => switch (children) {
    [
      RecordedLayer(call: #addPicture, arguments: [_, final ui.Picture pin]),
      final RecordedLayer clip,
      ...,
    ]
        when call == #pushImageFilter && PinnedLayers.isPin(pin) =>
      clip,
    _ => null,
  };

  // Whether the first thing drawn in it is a pinned layer.
  bool get _startsWithPass => switch (children.firstOrNull) {
    null || RecordedLayer(call: #addPicture) => false,
    final first => first._pinnedTo != null || first._startsWithPass,
  };

  // What the first clip in it keeps for a copy, or all this clip does.
  Size get _contentClip => switch (children.firstOrNull) {
    RecordedLayer(call: #pushClipRect, arguments: [final Rect rect]) =>
      rect.size,
    _ => Size.infinite,
  };
}

/// An offscreen target of a scene, by the pinned layer drawn into it.
final class RecordedPass {
  RecordedPass(this.filter, Size pinned, double scale, {required Size? content})
    : _size = _pixelsOf(pinned, scale),
      _content = content == null ? null : _pixelsOf(content, scale);

  /// What the target is drawn through into the one that holds it.
  final ui.ImageFilter filter;

  final Size _size;
  final Size? _content;

  // A pin reaches a hair past its layer.
  static Size _pixelsOf(Size size, double scale) {
    double side(double length) => length.isInfinite
        ? length
        : ((length - ImpellerLayers.pinPast) * scale - 1e-2).ceilToDouble();
    return Size(side(size.width), side(size.height));
  }

  /// The pixels its filter writes into the target that holds it.
  int get written => identical(filter, halvingFilter)
      ? (_size.width / 2).ceil() * (_size.height / 2).ceil()
      : (_size.width * _size.height).round();

  /// The pixels what a copy holds is drawn over in it, none where another pass
  /// fills it.
  int get content => switch (_content) {
    final content? =>
      (math.min(content.width, _size.width) *
              math.min(content.height, _size.height))
          .round(),
    null => 0,
  };
}

/// A scene builder that records what it is given, the layers it retains
/// included, and builds the scene all the same.
class RecordingSceneBuilder extends Fake implements ui.SceneBuilder {
  /// Records into [root], over [_delegate].
  RecordingSceneBuilder(this._delegate) {
    _open.add(root);
  }

  final ui.SceneBuilder _delegate;

  /// What it was given, from the first call on.
  final root = RecordedLayer(#build, const [], const {});

  final _open = <RecordedLayer>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = invocation.memberName;
    if (name == #build) return _delegate.build();
    if (name == #pop) {
      _open.removeLast();
      return _delegate.pop();
    }
    if (name == #addRetained) {
      final layer = invocation.positionalArguments.single as ui.EngineLayer;
      _open.last.children.add(RecordedLayer._byEngine[layer]!);
      return _delegate.addRetained(layer);
    }
    final method = switch (name) {
      #pushTransform => _delegate.pushTransform,
      #pushOffset => _delegate.pushOffset,
      #pushClipRect => _delegate.pushClipRect,
      #pushClipRRect => _delegate.pushClipRRect,
      #pushClipRSuperellipse => _delegate.pushClipRSuperellipse,
      #pushClipPath => _delegate.pushClipPath,
      #pushOpacity => _delegate.pushOpacity,
      #pushColorFilter => _delegate.pushColorFilter,
      #pushImageFilter => _delegate.pushImageFilter,
      #pushBackdropFilter => _delegate.pushBackdropFilter,
      #pushShaderMask => _delegate.pushShaderMask,
      #addPicture => _delegate.addPicture,
      #addTexture => _delegate.addTexture,
      _ => throw UnsupportedError('$name'),
    };
    final call = RecordedLayer(
      name,
      invocation.positionalArguments,
      invocation.namedArguments,
    );
    _open.last.children.add(call);
    final result = Function.apply(
      method,
      invocation.positionalArguments,
      invocation.namedArguments,
    );
    if (result is ui.EngineLayer) {
      RecordedLayer._byEngine[result] = call;
      _open.add(call);
    }
    return result;
  }
}

/// Keeps what the last frame's scenes were given.
class RecordingBinding extends AutomatedTestWidgetsFlutterBinding {
  /// The binding of this process: test files that share one share it.
  factory RecordingBinding() => _instance ??= RecordingBinding._();

  RecordingBinding._();

  static RecordingBinding? _instance;

  /// The scenes of the frame, one a view.
  final scenes = <RecordedLayer>[];

  @override
  ui.SceneBuilder createSceneBuilder() {
    final builder = RecordingSceneBuilder(super.createSceneBuilder());
    scenes.add(builder.root);
    return builder;
  }
}
