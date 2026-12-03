// Every law that answers Reduce Motion, run under both traits and sampled
// every frame, against the trajectories in
// test/fixtures/reduced_motion_laws.json. The fixture pins what the laws
// draw, so a change in how they reach their reduced springs keeps it; it is
// written again with UPDATE_REDUCED_LAWS=1 when a change in motion is meant.
// Its samples hold to 1e-9 anywhere; the hash of every frame's bits holds on
// the platform that wrote it, whose math library it depends on.
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';
import 'dart:typed_data';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/kinesis/testing.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

final _update = Platform.environment['UPDATE_REDUCED_LAWS'] == '1';
final _host = Abi.current().toString();
const _path = 'test/fixtures/reduced_motion_laws.json';
const _frame = 1 / 120;

/// Samples [read] every frame from [from] to [to], running [events] (keyed
/// by their time) as the clock passes them.
List<List<double>> _sample(
  Motion motion,
  List<double> Function() read, {
  required double to,
  Map<double, void Function(double t)> events = const {},
  double from = 0,
}) {
  final pending = events.keys.toList()..sort();
  final out = <List<double>>[];
  for (var i = 0; from + i * _frame <= to + 1e-9; i++) {
    final t = from + i * _frame;
    while (pending.isNotEmpty && pending.first <= t + 1e-9) {
      final at = pending.removeAt(0);
      events[at]!(at);
    }
    motion.advance(t);
    out.add(read());
  }
  return out;
}

List<double> _rect(Rect r) => [r.left, r.top, r.width, r.height];

const List<LensSlot> _slots = [
  (center: 50, width: 90),
  (center: 140, width: 90),
  (center: 230, width: 90),
  (center: 320, width: 90),
];

List<double> _lens(LensMotion m) => [
  m.travelCenter,
  m.center,
  m.size.width,
  m.size.height,
  m.scaleX,
  m.scaleY,
  m.lift,
  m.selected.toDouble(),
];

Map<double, void Function(double t)> _scrub(
  LensMotion m, {
  required double start,
  required double from,
  required double to,
}) => {
  start: (t) => m.pointerDown(t, from),
  for (var i = 1; i <= 36; i++)
    start + i * _frame: (t) => m.pointerMove(t, from + (to - from) * i / 36),
  start + 0.4: (t) => m.pointerUp(t, to),
};

List<List<double>> _lensRun(LensMotion m) => _sample(
  m,
  () => _lens(m),
  to: 3,
  events: {
    0.1: (t) => m.pointerDown(t, 230),
    0.18: (t) => m.pointerUp(t, 230),
    ..._scrub(m, start: 1, from: 230, to: 320),
    ..._scrub(m, start: 2, from: 140, to: 50),
  },
);

final Map<String, List<List<double>> Function(MotionTraits traits)> _laws = {
  'lens tab bar': (traits) {
    final m = LensMotion.tabBar(
      slots: _slots,
      selected: 0,
      height: 54,
      clock: ManualMotionClock(),
    )..traits = traits;
    return _lensRun(m);
  },
  'lens segmented': (traits) {
    final m = LensMotion.segmented(
      slots: _slots,
      selected: 0,
      height: 32,
      clock: ManualMotionClock(),
    )..traits = traits;
    return _lensRun(m);
  },
  'search tab': (traits) {
    final m = SearchTabMotion(open: false, clock: ManualMotionClock())
      ..traits = traits;
    return _sample(
      m,
      () => [m.morph, if (m.activated) 1 else 0],
      to: 1.5,
      events: {
        0.05: (t) => m.turn(t, open: true),
        0.2: (t) => m.turn(t, open: false),
        0.3: (t) => m.turn(t, open: true),
        0.9: (t) => m.turn(t, open: false),
      },
    );
  },
  'tab minimize': (traits) {
    final m = TabBarMinimizeMotion(clock: ManualMotionClock())..traits = traits;
    return _sample(
      m,
      () => [m.morph, m.hint, m.press, m.accessoryX, m.accessoryY],
      to: 2,
      events: {
        0.05: (t) => m.setMinimized(t, minimized: true),
        0.15: (t) => m.setMinimized(t, minimized: false),
        0.3: (t) => m.setMinimized(t, minimized: true),
        1: (t) => m.pressDown(t, 40),
        1.1: m.pressUp,
      },
    );
  },
  'bar': (traits) {
    List<GlassBarCapsuleLayout> nav(
      List<GlassBarCapsuleSpec> leading,
      List<GlassBarCapsuleSpec> trailing,
    ) => layoutGlassBar(
      leading: leading,
      trailing: trailing,
      width: 402,
      top: 62,
      leadingInset: 16,
      trailingInset: 16,
      metrics: GlassBarMetrics.navigation,
    );
    GlassBarCapsuleSpec icons(List<String> ids) => GlassBarCapsuleSpec([
      for (final id in ids) GlassBarButtonSpec(id, 22, GlassBarButtonKind.icon),
    ]);
    const back = GlassBarCapsuleSpec([
      GlassBarButtonSpec('back', 0, GlassBarButtonKind.back),
    ]);
    const cancel = GlassBarCapsuleSpec([
      GlassBarButtonSpec('cancel', 54, GlassBarButtonKind.label),
    ]);
    final first = nav(
      [back],
      [
        icons(['share']),
      ],
    );
    final second = nav(
      [cancel],
      [
        icons(['share', 'plus']),
      ],
    );
    final third = nav([], [
      icons(['plus']),
    ]);
    final m = GlassBarMotion(clock: ManualMotionClock())..traits = traits;
    m.setLayout(0, first);
    return _sample(
      m,
      () => [
        for (final c in m.capsules) ...[..._rect(c.rect), c.opacity],
        for (final i in m.items) ...[
          i.center.dx,
          i.center.dy,
          i.size.width,
          i.size.height,
          i.scale,
          i.presence,
          i.blur,
        ],
      ],
      to: 2,
      events: {
        0.1: (t) => m.setLayout(t, second),
        0.35: (t) => m.setLayout(t, third),
        1.2: (t) => m.setLayout(t, first),
      },
    );
  },
  'presence': (traits) {
    final m = PartPresence.inlineTitle(shown: false, clock: ManualMotionClock())
      ..traits = traits;
    return _sample(
      m,
      () => [m.progress],
      to: 1.5,
      events: {
        0.05: m.open,
        0.2: m.leave,
        0.3: m.open,
        0.8: m.leave,
      },
    );
  },
  'tap menu': (traits) {
    final m = MenuMotion(
      source: MenuSource(const Rect.fromLTWH(151, 300, 100, 44)),
      bounds: const Size(402, 874),
      padding: const EdgeInsets.only(top: 62, bottom: 34),
      itemCount: 4,
      clock: ManualMotionClock(),
    )..traits = traits;
    return _menuRun(m, {
      0: m.open,
      1: m.close,
      1.1: m.open,
      1.6: m.close,
    });
  },
  'context menu, full open then close': (traits) =>
      _menuRun(_contextMenu(traits), null, closeAt: 1),
  'context menu, closed early': (traits) =>
      _menuRun(_contextMenu(traits), null, closeAt: 0.05),
  'context menu, reopened mid-close': (traits) {
    final m = _contextMenu(traits);
    return _menuRun(m, {
      0: m.open,
      1: m.close,
      1.08: m.open,
      1.7: m.close,
    });
  },
};

MenuMotion _contextMenu(MotionTraits traits) {
  final held = Rect.fromCenter(
    center: const Offset(201, 300),
    width: 282,
    height: 160,
  );
  final lift = GlassContextMenuInternal.previewScale(held.size);
  return MenuMotion.context(
    source: MenuSource(held),
    bounds: const Size(402, 874),
    padding: const EdgeInsets.only(top: 62, bottom: 34),
    layout: ({required bool reversed}) =>
        MenuLayout.uniform(4, rowHeight: 42, inset: 10, reversed: reversed),
    attachment: MenuAttachment(
      held: held,
      preview: Rect.fromCenter(
        center: held.center,
        width: held.width * lift,
        height: held.height * lift,
      ),
    ),
    clock: ManualMotionClock(),
  )..traits = traits;
}

List<List<double>> _menuRun(
  MenuMotion m,
  Map<double, void Function(double t)>? events, {
  double closeAt = 1,
}) => _sample(
  m,
  () => [
    m.progress,
    ..._rect(m.menuBlob.rect),
    m.menuBlob.scale,
    m.menuBlob.radius,
    ..._rect(m.buttonBlob.rect),
    m.glassOpacity,
    m.contentOpacity,
    m.buttonLookOpacity,
    if (m.isPresented) 1 else 0,
  ],
  to: 3,
  events: events ?? {0: m.open, closeAt: m.close},
);

String _key(String law, MotionTraits traits) =>
    '$law, ${traits.reduceMotion ? 'reduced' : 'full'}';

/// One sample every [_spotEvery] frames is kept whole, to show where a run
/// parts from its recording; every frame counts in the hash.
const _spotEvery = 12;

/// The FNV-1a hash of every value's bits, in order.
String _hash(List<List<double>> frames) {
  final bytes = ByteData(8);
  var h = 0xcbf29ce4 << 32 | 0x84222325;
  for (final row in frames) {
    h = (h ^ row.length) * 0x100000001b3;
    for (final v in row) {
      bytes.setFloat64(0, v);
      for (var i = 0; i < 8; i++) {
        h = (h ^ bytes.getUint8(i)) * 0x100000001b3;
      }
    }
  }
  return h.toUnsigned(64).toRadixString(16);
}

Map<String, Object> _record(List<List<double>> frames) => {
  'frames': frames.length,
  'hash': _hash(frames),
  'spots': [
    for (var i = 0; i < frames.length; i += _spotEvery) frames[i],
  ],
};

void main() {
  const traits = [
    MotionTraits(reduceMotion: true),
    MotionTraits(),
  ];

  if (_update) {
    test('writes $_path', () {
      final out = {
        'host': _host,
        'laws': {
          for (final MapEntry(key: law, value: run) in _laws.entries)
            for (final t in traits) _key(law, t): _record(run(t)),
        },
      };
      File(_path).writeAsStringSync('${jsonEncode(out)}\n');
    });
    return;
  }

  final fixture =
      jsonDecode(File(_path).readAsStringSync()) as Map<String, Object?>;
  final recorded = fixture['laws']! as Map<String, Object?>;
  final sameHost = fixture['host'] == _host;

  for (final MapEntry(key: law, value: run) in _laws.entries) {
    for (final t in traits) {
      final key = _key(law, t);
      test('$key draws as recorded', () {
        final expected = recorded[key] as Map<String, Object?>?;
        expect(expected, isNotNull, reason: 'no recording of $key');
        final actual = run(t);
        expect(actual.length, expected!['frames'], reason: key);
        final spots = expected['spots']! as List<Object?>;
        for (var k = 0; k < spots.length; k++) {
          expect(
            actual[k * _spotEvery],
            pairwiseCompare<num, double>(
              [for (final v in spots[k]! as List<Object?>) v! as num],
              (expected, actual) => (actual - expected).abs() <= 1e-9,
              'within 1e-9 of',
            ),
            reason: '$key, frame ${k * _spotEvery}',
          );
        }
        if (sameHost) {
          expect(_hash(actual), expected['hash'], reason: '$key, every frame');
        }
      });
    }
  }
}
