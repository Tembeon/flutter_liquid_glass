import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// A screen reader on what [tester] shows, by the rules the engine follows on
/// iOS: it stays on its element while that is read, goes to the first of the
/// screen where it is not, and to the one the framework names
/// ([FocusSemanticEvent]). It tells the framework where it is.
///
/// [settle] draws the frames; the engine hears each before the reader moves.
final class ScreenReader(final WidgetTester tester) {
  this {
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      (message) async {
        if (message case {'type': 'focus', 'nodeId': final int id}) {
          _look();
          if (_nodes.any((node) => node.id == id)) _goTo(id);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            SystemChannels.accessibility,
            null,
          ),
    );
  }

  final SemanticsHandle _handle = tester.ensureSemantics();
  int? _focus;

  /// Turns the reader off, before the test ends.
  void dispose() => _handle.dispose();

  /// What the reader finds, in its order, by label; the value where there is
  /// none.
  List<String> get reads => [
    for (final node in _nodes)
      if (_isElement(node)) _nameOf(node),
  ];

  /// What the reader is on.
  String? get focus =>
      _nodes.where((node) => node.id == _focus).map(_nameOf).firstOrNull;

  /// Goes to the element [name].
  void goTo(String name) => _goTo(_named(name).id);

  /// Goes to the element [name] and has it do [action].
  void perform(String name, [SemanticsAction action = SemanticsAction.tap]) {
    goTo(name);
    _owner!.performAction(_focus!, action);
  }

  /// Draws frames until nothing moves, [onFrame] after each.
  Future<void> settle([void Function()? onFrame]) async {
    for (var frame = 0; frame < 600; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      _look();
      onFrame?.call();
      if (frame > 60 && !tester.binding.hasScheduledFrame) return;
    }
    fail('Something still moves after 600 frames.');
  }

  SemanticsOwner? get _owner =>
      tester.binding.renderViews.first.owner!.semanticsOwner;

  List<SemanticsNode> get _nodes {
    final nodes = <SemanticsNode>[];
    void visit(SemanticsNode node) {
      if (node.isMergedIntoParent) return;
      nodes.add(node);
      node
          .debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)
          .forEach(visit);
    }

    if (_owner?.rootSemanticsNode case final root?) visit(root);
    return nodes;
  }

  SemanticsNode _named(String name) => _nodes.firstWhere(
    (node) => _isElement(node) && _nameOf(node) == name,
    orElse: () => fail('No "$name" is read, but $reads.'),
  );

  static String _nameOf(SemanticsNode node) {
    final data = node.getSemanticsData();
    return data.label.isEmpty ? data.value : data.label;
  }

  static bool _isElement(SemanticsNode node) {
    final flags = node.getSemanticsData().flagsCollection;
    return _nameOf(node).isNotEmpty &&
        !flags.scopesRoute &&
        !flags.isAccessibilityFocusBlocked;
  }

  void _look() {
    if (_focus == null || _nodes.any((node) => node.id == _focus)) return;
    if (_nodes.where(_isElement).firstOrNull case final first?) _goTo(first.id);
  }

  void _goTo(int id) {
    if (id == _focus) return;
    _focus = id;
    tester.binding.defaultBinaryMessenger
        .handlePlatformMessage(
          SystemChannels.accessibility.name,
          SystemChannels.accessibility.codec.encodeMessage({
            'type': 'didGainFocus',
            'nodeId': id,
          }),
          (_) {},
        )
        .ignore();
  }
}
