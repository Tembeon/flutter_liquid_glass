# apple_liquid_glass_lints

Three rules about `apple_liquid_glass` for the analyzer, in the editor and in
`dart analyze`. A prototype: it is not published and no app needs it.

| Rule | Names | Fix |
| --- | --- | --- |
| `glass_icon_without_label` | a `GlassButton` or a bar item that shows only an `Icon` and has no label for a screen reader | adds a `semanticLabel` to fill in |
| `glass_unresolved_color` | a color of `GlassColors` given to Flutter's own `Text`, `Icon`, `ColoredBox` or `Container`, which throw as they paint it | wraps it in `GlassDynamicColor.resolve` |
| `glass_made_in_build` | a controller, a `MotionSource` or a `MotionValue` made in a `build`, lost with the next one | none |

To try it in an app:

```yaml title="analysis_options.yaml"
plugins:
  apple_liquid_glass_lints:
    path: ../flutter_liquid_glass/packages/apple_liquid_glass_lints
```

`analysis_server_plugin` pins one exact `analyzer` in every release, so the
package has to move with each Dart release.
