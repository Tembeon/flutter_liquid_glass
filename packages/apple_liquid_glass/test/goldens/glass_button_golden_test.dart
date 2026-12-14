@Tags(['golden'])
library;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'golden_grid.dart';

typedef _Preset = GlassButton Function({
  required VoidCallback? onPressed,
  required Widget child,
  WidgetStatesController? statesController,
  bool autofocus,
});

const _presets = <String, _Preset>{
  'regular': GlassButton.new,
  'prominent': GlassButton.prominent,
  'clear': GlassButton.clear,
  'prominentClear': GlassButton.prominentClear,
  'plain': GlassButton.plain,
  'gray': GlassButton.gray,
  'tinted': GlassButton.tinted,
  'filled': GlassButton.filled,
};

enum _State() {
  rest,
  pressed,
  disabled,
  focused,
}

const _cellSize = Size(120, 64);

GoldenCell _cell(
  _Preset preset,
  _State state, {
  required Brightness brightness,
  GlassRenderer renderer = const LiquidGlassRenderer(),
}) {
  final states = WidgetStatesController();
  addTearDown(states.dispose);
  return GoldenCell(
    brightness: brightness,
    renderer: renderer,
    child: preset(
      onPressed: state == _State.disabled ? null : () {},
      statesController: states,
      autofocus: state == _State.focused,
      child: const Text('Button'),
    ),
    act: switch (state) {
      _State.pressed => (tester) => holdDown(tester, find.text('Button')),
      _State.focused => showKeyboardFocus,
      _State.rest || _State.disabled => null,
    },
    verify: () => expect(states.value, switch (state) {
      _State.rest => isEmpty,
      _State.pressed => {WidgetState.pressed},
      _State.disabled => {WidgetState.disabled},
      _State.focused => {WidgetState.focused},
    }),
  );
}

void main() {
  setUpAll(loadGoldenFont);

  testWidgets(
    "each preset's states in light and dark, on liquid glass",
    (tester) async {
      const columns = [
        (Brightness.light, _State.rest),
        (Brightness.light, _State.pressed),
        (Brightness.light, _State.disabled),
        (Brightness.light, _State.focused),
        (Brightness.dark, _State.rest),
        (Brightness.dark, _State.pressed),
        (Brightness.dark, _State.disabled),
        (Brightness.dark, _State.focused),
      ];
      await expectGoldenGrid(
        tester,
        'goldens/glass_button_states.png',
        cellSize: _cellSize,
        columns: [
          for (final (brightness, state) in columns)
            '${brightness.name} ${state.name}',
        ],
        rows: {
          for (final MapEntry(key: name, value: preset) in _presets.entries)
            name: [
              for (final (brightness, state) in columns)
                _cell(preset, state, brightness: brightness),
            ],
        },
      );
    },
    skip: skipGlassGoldens,
  );

  testWidgets(
    'each preset at rest and pressed on fake and flat glass',
    (tester) async {
      const columns = [
        ('fake', FakeGlassRenderer(), Brightness.light),
        ('fake', FakeGlassRenderer(), Brightness.dark),
        ('flat', FlatGlassRenderer(), Brightness.light),
        ('flat', FlatGlassRenderer(), Brightness.dark),
      ];
      const states = [_State.rest, _State.pressed];
      await expectGoldenGrid(
        tester,
        'goldens/glass_button_renderers.png',
        cellSize: _cellSize,
        columns: [
          for (final (name, _, brightness) in columns)
            for (final state in states)
              '$name ${brightness.name} ${state.name}',
        ],
        rows: {
          for (final MapEntry(key: name, value: preset) in _presets.entries)
            name: [
              for (final (_, renderer, brightness) in columns)
                for (final state in states)
                  _cell(
                    preset,
                    state,
                    brightness: brightness,
                    renderer: renderer,
                  ),
            ],
        },
      );
    },
    skip: skipGlassGoldens,
  );
}
