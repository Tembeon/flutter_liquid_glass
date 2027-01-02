# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is a Flutter monorepo for implementing liquid glass/frosted glass effects in Flutter applications. The project uses Melos for managing multiple packages and requires Impeller (Flutter's new rendering engine) - Skia is not supported.

**Packages:**
- `liquid_glass_renderer`: Core package for rendering liquid glass effects with custom shaders
- `apple_liquid_glass`: iOS 27-style controls, bars and presentations drawn on the renderer
  (libraries foundation < motion_laws < surfaces < liquid < raw < widgets < app on its motion libraries, held by
  `test/layer_rules_test.dart`); without a `GlassScope` it draws flat glass, and so does the
  adaptive renderer where full glass is unavailable: fake glass costs the most of the three, so
  neither package draws it unless an app asks. Its `GlassPlatformScope` reads
  UIKit, AppKit and Win32 through FFI (ffigen bindings from `tool/ffigen.dart`, Objective-C in
  `src/` compiled by `hook/build.dart`, Windows' system libraries loaded by name): the window on
  iOS, and the accessibility settings Flutter does not report on iOS, macOS and Windows. Its edit
  menu is the system's (`foundation/edit_menu_*.dart`): UIKit's through Flutter's `SystemContextMenu`,
  or through FFI over text no input holds; an `NSMenu`, a Win32 menu and a `GtkMenu` through FFI;
  Android's floating toolbar through jni (jnigen bindings from `tool/jnigen.dart`).
  The motion libraries the widgets build on (springs, one clock, input regions,
  presentations) are its bottom namespace, part of the package and of no other:
  `package:apple_liquid_glass/motion.dart` and `motion/{animation,input,widgets,presentation,testing}.dart`,
  sources in `lib/src/motion/`, tests in `test/motion/` (their own `flutter_test_config`);
  the measured laws on them are
  `motion_laws.dart` (`lib/src/motion_laws/`, tests in `test/motion_laws/`). The layer rules
  keep the motion libraries on Flutter alone (animation < input < widgets < presentation,
  their own bans; below them two source-only libraries, `motion/app_calls` with the one door to an
  app's callbacks, `tellApp`: what ends out of turn is heard once the frame is over, and
  `motion/list_order` with where each row of a list stands; one more on `animation` alone,
  `motion/reader_focus`, which sends a screen reader back to what opened a presentation), and the
  glass libraries reach the motion ones only through their public library files, so the widgets
  build on the API an app's own controls do
- `apple_liquid_glass_test`: test helpers for apps on `apple_liquid_glass` (`WidgetTester` actions on its widgets, `settleMotion`, `GlassTestScope`); depends on `flutter_test`, which `apple_liquid_glass` itself never imports
- `apple_liquid_glass_lints`: rules about `apple_liquid_glass` for the analyzer, a prototype that is not published

**Platform Support:**
- Liquid glass: iOS, Android, macOS, Windows, Linux (Impeller and Flutter GPU)
- No liquid glass: Web, which draws flat glass, or fake glass where an app asks for it

## Common Commands

### Package Management
```bash
# Bootstrap the workspace (run after cloning)
melos bootstrap

# Get dependencies for all packages
melos clean && melos bootstrap
```

### Development
```bash
# Run code generation for all packages
melos run generate

# Run code generation for specific package
melos run generate:select

# Analyze all packages (concurrency=1 to avoid crashes on low-end machines)
melos run analyze

# Check the agent skills the packages ship (packages/*/skills, skills_lint.yaml)
melos run skills:check
```

### Testing
```bash
# Run all tests (requires --enable-impeller flag)
melos run test

# Run tests for specific packages
melos run test:select

# Run tests without golden tests (useful for PRs without golden label)
melos run test-without-goldens

# Run the renderer's tests with no composer installed
melos run test-without-composer

# Run what only Skia or a missing Flutter GPU shows, and the test kit as apps run it
melos run test-without-impeller

# Run what CI runs for this change: the packages changed since the branch's
# upstream (or CHANGED_BASE) and the packages that depend on them
melos run test:changed
melos run analyze:changed

# Run the goldens and the macOS pixel tests of some packages (macOS 27), or draw
# the goldens again (macOS 27.2.1 or 27.0.1, see Testing > Golden Tests)
MELOS_PACKAGES=apple_liquid_glass melos run goldens:select --no-select
melos run update-goldens

# Generate coverage for all packages
melos run coverage
```

### Versioning
```bash
# Version all packages (without git tags)
melos run version-all

# Standard melos versioning with git tags
melos version
```

### Running the Example App
```bash
cd packages/liquid_glass_renderer/example
# The short program (lib/main.dart)
flutter run --enable-impeller --enable-flutter-gpu
# The playground
flutter run -t lib/playground_main.dart --enable-impeller --enable-flutter-gpu
```

### Documentation Site
```bash
cd website
npm ci
npm run webgl && npm run api && npm run dev
# What CI holds: the API, every sample and demo compiled, a strict build, its links
npm run check
```

`website/` documents the three packages and is checked against them: every public name belongs to a
page of `src/nav.mjs`, a name in a page's text has to exist, and each Dart fence and demo compiles.
So a change to the public API fails `npm run check` until the pages follow it.
The pages also ship inside `apple_liquid_glass` (`doc/index.md`, `doc/pages/`, written by
`npm run package-docs`, never by hand), where `dart run apple_liquid_glass:docs` searches and shows
them to an app's developer or agent; the API it shows it reads from the installed sources
(`lib/src/docs/`, where `dart run apple_liquid_glass:doctor`, which checks an app's setup, is too).
`website/README.md`
says how a page is written, `website/demos/README.md` how a demo is.

## Architecture

### Rendering Pipeline

`liquid_glass_renderer` has six libraries, each a folder of `lib/src/`: `painting`
(values: shapes, settings, appearance, the look a glass wears and the recipe values it
draws) < `rendering` (render objects and layers, and
`GlassFrames`, which drives each view's glass and asks its `GlassPlanner` what every read
draws) < `plan` (what a frame's reads are: sites' asks, reads, copy layouts) < `composer`
(the planner that copies what lies under glass and shares reads, the copy side of each
glass and filter layer, the copies' files and warm-up, the frame's report); `ios27`
(the iOS 27 laws: the recipe a look draws at each size and setting, the looks, the lifted
lens's law, and `resolveGlass`) sits on `painting` alone; `widgets` sits on `painting`,
`rendering` and `ios27`, and is the one library that names a platform's law: rendering,
the plan and the composer draw whatever values a look gives them (the `ios27-law` ban).
`painting`, `rendering`, `composer` and `widgets` each sit behind one library file that
lists only its public API; `plan` and `ios27` have none. The
composer is opt-in: until an app or a widget library calls `installLiquidGlassComposer`
(`composer.dart`), each glass and backdrop filter layer reads its own backdrop
(`DirectReads`), as tests run with `--dart-define=WITHOUT_GLASS_COMPOSER=true
--exclude-tags composer` do; the renderer's tests, its example and `apple_liquid_glass`
install it, and once installed it stays. Rendering reaches the composer only through
`GlassPlanning` (the planner and warm-up `GlassFrames.install` takes), `FrameSite`,
`PlannerAttachment`, `SceneStandIn` and the `Composed*` extensions on its layers (the seam). `test/layer_rules_test.dart` holds the order; `liquid_glass_renderer.dart`
exports `painting` and `widgets`. The renderer animates
nothing (no tickers, no gestures): motion belongs to the widget libraries on top, which
drive glass through `LiquidGlass.live` frames.

One frame of glass:

1. **Widgets** (`lib/src/widgets/`): `LiquidGlassLayer` is one glass: its sealed
   `LiquidGlassSettings` (the iOS 27 kinds, the three lifted lenses, `custom`) resolve under
   the nearest `LiquidGlassTheme` (appearance, contrast, slider, Reduce Transparency, where
   full glass gives way, `LiquidGlassFallback`, and to what, `LiquidGlassStandIn`) into the internal values the render objects take
   (`resolveGlass`, `ios27/resolve_glass.dart`, into a `ResolvedGlass`: `GlassOptics`,
   `GlassAppearance`, `ShapeShadow`, and a lens's optics law, `GlassLensLaw` for the lifted
   lenses, worn at its short side once its shapes commit). `LiquidGlass` is a shape with a tint. Both build the internal `RawGlassLayer`
   and `RawGlass`, which the renderer's tests and the example's benchmark use directly.
   `LiquidGlassBlendGroup` fuses nearby shapes (at most 16 per draw,
   `geometryMaxShapesPerDraw`); flat glass is the same layer drawn as plain fills that read
   nothing, fake glass the same drawn from backdrop filters.
2. **Frames and composer** (`lib/src/rendering/glass_frames.dart`,
   `lib/src/composer/glass_composer.dart`): `GlassFrames` is a child `PipelineOwner` of the
   view's owner, flushed after the view's paint and before any scene is built, where it
   asks its planner to plan. The composer lowers the view's layers into a `GlassForm`
   (`glass_form*.dart`; `_nodeOf` lists the layer types it can copy past), asks every site
   (`SiteFacts`) what it needs, and compiles the plan. What glass that reads its backdrop asks
   of the layers around it (does one clip, fade, draw in a pass of its own, read the backdrop)
   is one row a type in `layerDraws` (`rendering/layer_draws.dart`), the types
   `LiquidGlassUnderlay.registerLayer` teaches included. A new layer type goes in both, and
   `test/src/plan/layer_draws_test.dart` holds them together; elsewhere the `layer-type` ban
   keeps code from asking a layer for its type.
3. **Plan** (`lib/src/plan/compile.dart`, beside its vocabulary in `lib/src/plan/`): `compilePlan`
   is a pure function of the sites' answers. It decides each read's source (`SceneRead`: the
   copy's layers replayed inside the read's filter; `ImageRead`: a held image;
   `BackdropRead`: the backdrop itself), which glass shares a read, the copy's size and blur
   (`read_layout.dart`), and how many passes that costs. `PlanPolicy` (`plan_policy.dart`)
   holds the trades as pixels and passes, signed once on a Pixel 6a. A picture cannot say
   that it is opaque, so what fills a page says it (`LiquidGlassGroundLayer`,
   `rendering/ground_layer.dart`; the widgets' `GlassGround`): glass over such a ground
   reads nothing below it, and where the page moves by whole device pixels its glass moves
   along as it was drawn, held images and finished glass alike (`GlassRead.movedBy`,
   `ReadSight`).
4. **Reads** (`lib/src/composer/read.dart`, `copy_*.dart`, `scene_out.dart`, and the
   plan sites `glass_plan_site.dart`, `filter_plan_site.dart`, `fake_glass_plan_site.dart`
   on `tracked_plan_site.dart`): carry the plan out. The pixels of a read are `ScenePixels`,
   `ImagePixels` or `BackdropPixels`, one per plan source. The backdrop glass shows is
   never a frame late.
5. **Geometry** (`lib/src/rendering/geometry_tiling*.dart`,
   `flutter_gpu_geometry_renderer*.dart`, `gpu/tile_*_fragment.glsl`): a Flutter GPU atlas.
   `Tiling` cuts a layer's buffer into 16 x 16 tiles and draws only the tiles near an
   edge, one RGBA16F texel per buffer pixel (R: distance to the edge, positive inside; GB:
   the direction the surface faces; A: half the shape's shorter side). Outside and deep
   tiles point at shared constant blocks through a table. Where fused shapes differ in
   look, the same pass writes their looks beside the atlas. Glass of one shape with no look
   of its own that does not lean (`geometryKindOf`) skips the atlas and works its shape
   out in the final shader (`shape_geometry.glsl`).
6. **Final shader** (`liquid_glass_final_render_core.glsl`): refraction, blur, lighting
   and color, compiled into the variants `FinalShaderVariant.all` lists (one
   `liquid_glass_final_render*.frag` stub of defines each). They are not in `pubspec.yaml`'s
   `flutter.shaders` (they can't compile to SkSL, which fails Skia/web builds):
   `hook/build.dart` compiles them to `build/shaderbundles/*.iplr` via impellerc.
   `test/shader_registers.txt` holds their Mali register counts. The recipe model's face,
   bleed, tint, highlight, ring and specular are `recipe_face.glsl` and its edges
   `recipe_edges.glsl`, included by the variants that shade recipes
   (`FinalShaderModels.recipe`); the direct model's rim is `rim_light.glsl`.

### Key Components

- **Shapes** (`lib/src/painting/liquid_shape.dart`): RoundedSuperellipse, Oval, RoundedRectangle, and `LiquidPathShape` for any path (`liquid_path_shape.dart`): its field is measured once a size (`PathShapeBody`), wide enough around the outline for its group's blend, and its row among the shapes' (`ShapeSet.fields`, `PathLane`) says how to read it, so it tiles (`_PathBounds`), fuses and wears its look as every other shape. Only the strips a path reaches take the pipeline that samples fields (`tile_paths_fragment.glsl`), from one texture that holds all of a layer's (`_PathTexture`); no final shader knows of it. A RoundedSuperellipse whose left corners differ from its right ones takes the same pipeline and texture: too many numbers for a row, its four quadrants lie there as sixteen texels (`SquircleCorners`, `getCornersSample`), and only fake glass draws it from a field
- **Settings** (`lib/src/painting/liquid_glass_settings.dart`): the glass of a layer, one value; the optics it resolves to are `GlassOptics` (`glass_optics.dart`, with the blur laws)
- **Theme** (`lib/src/widgets/liquid_glass_theme.dart`, `lib/src/painting/liquid_glass_theme_data.dart`): the system state, where full glass gives way and to what (`LiquidGlassStandIn`, flat unless an app asks for fake), the one owner of them all
- **Flat glass** (`lib/src/rendering/flat_glass_layer.dart`): the stand-in for full glass, bodies filled and stroked with the look's `flatFace`; its colors match `apple_liquid_glass`'s `FlatGlassRenderer`, and it fuses shapes by the same bodies fake glass does (`GlassBodies`)
- **After a failure** (`lib/src/rendering/backoff.dart`): full glass whose frames throw gives way to the stand-in, and the composer to direct reads, for 5 seconds; each is then on trial, and a failure there doubles the wait (`FullGlass.giveUp`, `GlassFrames`)
- **Fake glass** (`lib/src/rendering/consolidated_fake_glass_layer.dart`): backdrop filters instead of the glass shader. Each shape is worked out in the surface shader; where shapes of a blend group run together, and only there, they are one body, drawn from a field sampled in Dart by the geometry shader's law (`GlassJoins`, `ShapeDistances`)
- **LiquidGlassBackdropFilter** (`lib/src/widgets/liquid_glass_backdrop_filter.dart`, `lib/src/rendering/render_backdrop_filter.dart`): a `LiquidGlassFilterEffect` (frost, image filter or an app's shader, `LiquidGlassFilterEffect.shader`) in its bounds, drawn from copies where the composer is installed
- **LiquidGlassGlow** (`lib/src/painting/liquid_glass_glow.dart`): the touch glow a widget sets on its glass frame by frame
- **Color models** (`lib/src/painting/glass_color_model.dart`: the direct model and `GlassLook`, whose `recipeAt` gives what glass draws at its size; the iOS 27 looks in `lib/src/ios27/ios27_looks.dart`; the public faces of custom glass in `liquid_glass_color_model.dart`): the iOS 27 models follow the size of the glass that wears them: inside the package an appearance is worn at a shape's size (`WearAppearance.wear` and `WearColorModel.wornAt`, `lib/src/rendering/appearance.dart`; a drawn extension lives in rendering unless painting or plan reads it), which gives the model of the shape's shorter side, a control's up to 64 pt, a panel's from 160 pt. Each shape resolves its own look in real glass and in fake glass, so a shape's look never depends on the other shapes of its layer and does not jump when a fake glass shape fades into a filter of its own (`appearance_size_independence_test.dart`). Keep it that way: no layer-wide size response. The blur is the one exception: a layer reads one copy, blurred at its smallest shape's size (`wornShortSide`) and as its first shape's color model blurs and fills (the layer's `_blurModel`; the public API gives a layer one color model); fake glass blurs each shape by its own model. The other exception is a declared limit: a layer shades at most three iOS 27 looks, and glass past them draws with the nearest one (`colorModelSlots`).

### Performance Considerations

`gpu.Texture` cannot be disposed ([Flutter issue #138627](https://github.com/flutter/flutter/issues/138627)), so atlases placed between two flushes share a page, and a page is drawn over again only `FlutterGpuGeometryRenderer.reuseAfterFrames` frames after its last atlas was released.

**When working on performance:**
- Minimize LiquidGlassLayer and LiquidGlassBlendGroup pixel coverage
- Limit number of blended shapes (each adds computational load)
- Moving a shape of a LiquidGlassBlendGroup against the others redraws the group's atlas; the group moving as one only moves its mapping
- `LiquidGlassFrameReport` (`LiquidGlassFrameReports.addListener`, `debugPrintLiquidGlassFrameReports`, both from `composer.dart`) shows what a frame's glass took, by kind of pass the pixels written and texels read included (`work`)
- `apple_liquid_glass/example/test/bench/glass_work_host_test.dart` runs every step of the app bench on the Pixel 6a stand and holds that work in `glass_work.txt`: a change that costs the phone more shows there as a diff first (a million level reads cost the Pixel about 0.6 to 0.8 ms on average, though one step's rate runs from 0.2 to 2 ms; the steps' content and Flutter's own offscreen passes are not counted); rewrite it with `--dart-define=UPDATE_GLASS_WORK=true` after reading the diff

## Code Generation

The project uses `build_runner` for code generation. Always run `melos run generate` after modifying files that require codegen.

`apple_liquid_glass`'s styles (each `GlassStyle`, the nested `GlassBarItemStyle`, and the theme's
`GlassTextTheme` and `GlassColorScheme`) get their
`merge`, `copyWith`, `lerp`, `==`, `hashCode` and diagnostics from `tool/glass_style_generator`: a style mixes in `_$` and
its own name, and its library holds the generated `<library>.style.g.dart` part. Each field merges
and lerps by its type (the rules are the table in `tool/glass_style_generator/test/emit_test.dart`).
The controls' metrics (`GlassSliderMetrics` and the like) ask the same way for all of it but `merge`:
their fields are never null, so there is nothing to fill.
Regenerate after changing a style's fields (`dart run build_runner build` in the package); CI
regenerates and fails on a diff.

**Pre-commit hook**: The melos version command automatically runs `melos run generate` before committing.

## Testing

### Golden Tests
Golden tests verify visual output and are tagged with `golden` in `dart_test.yaml`. They only run:
- On main branch, and on beta with its night (full.yaml)
- On PRs labeled with "goldens"
- On macOS 27 only, against references rendered by `flutter test --update-goldens` on macOS 27.2.1 (26B131, arm64); the golden job's `xcode-27` image is macOS 27.0.1 (26A434), which draws the same pixels (see `.github/workflows/goldens.yaml`)

The tests tagged `macos_pixels` (the cost table, `cost_test.dart`, among them) run in the same job.

**Regenerating goldens:** GPU output differs between hosts, so regenerate references only on macOS 27.2.1 or 27.0.1. On such a machine run:

```bash
melos run update-goldens
```

On another macOS version, first capture the goldens with `--dart-define=GOLDEN_CAPTURE=<dir>` and compare their pixels with the references: if they differ, references rendered there fail on the `xcode-27` golden job.

All tests must use the `--enable-impeller` flag since Skia is not supported.

### Device Tests

`example/integration_test/*_test.dart` (all but `benchmark_test.dart`) run shared tests
on a Mac (Metal), where glass reads copies of what lies under it (`debugLiquidGlassReadsCopies`)
while flutter_tester reads backdrop filters, and check what flutter_tester cannot render
faithfully. `device_tests.dart` starts them as `test/flutter_test_config.dart` starts the
host's. Run them after changing how glass reads or composites its backdrop, one target at
a time:

```bash
cd packages/liquid_glass_renderer/example
bash ../../../tool/ci/device_tests.sh integration_test/visibility_frame_device_test.dart
```

The script runs `flutter drive` and reads its log too: the exit code of `flutter drive` alone
is 0 where a `setUpAll` or a plain `test` failed.

They run behind the apps in use: a build from `integration_test/` never comes to the front
and draws with its window unseen (`RUNS_UNSEEN` in `macos/Runner/Configs/AppInfo.xcconfig`),
so `Failed to foreground app` in their log is expected. The benchmark's window stays on the
screen.

### On a Mac someone works at

flutter_tester draws every frame on the processor, on a Mac too, so host tests and goldens take
cores and memory and no GPU; the device tests and the recorder of the demos take the GPU.
`flutter test` alone would start a process for every two cores. So, by hand:

- a plain `flutter test` runs one file at a time (`on_os` in the root `dart_test.yaml`, which each
  package's includes) and draws on four threads (`SwiftShader.ini` beside it);
- the melos scripts, `tool/ci/test.sh`, the device tests and the recorder go through
  `tool/ci/heavy.sh`: one at a time on the machine whatever clone asked, the rest in line, at a low
  priority, and only if the machine's own `~/.config/liquid_glass/before_heavy` agrees, where there
  is one. Start what is heavy through them;
- `GLASS_AT_ONCE=4` before one of them lets four, for a Mac nobody is at.

What a pull request needs of a Mac goes by what it changes; the rest is Linux's and GitHub's:

| Changed | By hand on a Mac |
| --- | --- |
| Tests, tools, docs, motion and behavior that no golden shows | nothing |
| What a widget or the glass draws, a shader, the work of a frame | `goldens:select` of the packages that draw it |
| How glass reads or composites its backdrop | that, and the device test of it |
| `src/` in Objective-C, UIKit or AppKit | a build, and the tests of what it reaches |
| A demo or its script | its recording, before the site is published |

### What CI runs, and what it leaves to this Mac

- Every package's host tests, the accessibility matrix and the motion libraries' tests (with their own
  `flutter_test_config.dart`) run in tier 2 when their package changed; goldens and
  `macos_pixels` tests in tier 4; the renderer without the composer in tiers 3 and 4.
- An `xcode-27` job that found no runner in 15 minutes is cancelled by GitHub: its pixels
  are unchecked, not wrong.
- `shader_registers_test.dart` skips without `malioc` (Arm Performance Studio): tier 3 downloads
  it and counts the Mali registers each night; run it here after a shader change, not to wait for that.
- The renderer's device tests above (Metal) run nightly in tier 3 on the `xcode-27`
  runner, and by hand here after a change to how glass reads its backdrop. Pixel and iPhone
  checks are never CI's.

### Test Structure
- Tests are in `packages/*/test/` directories
- Test config: `dart_test.yaml` at root and package level
- CI and `test:changed` run many test files in one process, which takes a third less
  (`TEST_TOGETHER`, `tool/ci/lib/src/bundles.dart`), so a file leaves no static state to the next: what
  a test needs it sets in `setUp`, not in `main()` while the tests are declared, and puts back. CI
  tests a file that failed there once more in a process of its own, and warns on the run's page where
  that passes; the night (tier 3) runs every file so. A file that has to have one always takes the tag
  `alone`
- Uses `alchemist` for golden testing
- Coverage reports generated with `whynotmake-it/dart-coverage-assistant`

## CI/CD Workflows

- **main.yaml** (tier 2, every push and PR): analysis on the pinned Flutter and on 3.47, formatting, dart fix data, the agent skills, generated code, the tests and web builds, for the packages a change touches and their dependents (`tool/ci/bin/plan.dart`, through **changes.yaml**), and an example's app alone where only it changed. The plan deals the test files to jobs that take about as long, by the seconds each took in the last push run (`tool/ci/lib/src/jobs.dart`): one file holds up a job for as long as it runs, so split a file that takes minutes (`TestPart` of `package:liquid_glass_test/test_part.dart`, `testRegistryFaults`). `test_job.sh` runs a job and its summary names the failures and the slowest files. `CI passed` is the one check that tells of all. A draft PR gets the title check and Analyze alone, the rest when it is marked ready for review: open one while you still push to it. Its header holds the table of tiers
- **full.yaml** (tier 3; nightly, weekly, by hand, `full-ci` label; for beta at the first push of its day): every package's tests on 3.47, latest stable and weekly the beta, coverage, the renderer without the composer, the shaders' Mali registers, the tests without Impeller, `apple_liquid_glass`'s random walks on seeds of the day (`tool/ci/walks.sh`), the OpenGL ES gallery tour, the renderer's macOS device tests, tier 4
- **goldens.yaml** (tier 4; push to main, `goldens` label): goldens and `macos_pixels` tests in one job on the `xcode-27` runner
- **docs.yaml**: `npm run check` of the documentation site and the demos played, for changes to the public packages or the site; run by hand with `deploy`, it publishes the site to GitHub Pages with the recordings of the release `docs-media` (`website/README.md`, "Publishing")
- **version.yaml**: Automated versioning with melos
- **tag-release.yaml**: Creates GitHub releases from tags
- **benchmark.yaml** (`performance` label, by hand): Performance benchmarking on Metal

## Debugging

Set `debugPaintLiquidGlassGeometry = true` (exported from `rendering.dart`) to visualize the geometry instead of the glass effect. Only works in debug mode.

## Shader Development

Shader source files are in `packages/liquid_glass_renderer/lib/assets/shaders/`:
- Main shader files: `*.frag`
- Shared utilities: `*.glsl` (`render.glsl`, `liquid_glass_final_render_core.glsl`, `shape_sdf.glsl`, the shapes' distances for real glass and fake glass alike; Flutter GPU includes in `gpu/`: `sdf.glsl`, `geometry_encoding.glsl`)
- `shader_constants.glsl`, the `*_lanes.glsl` files, the `liquid_glass_final_render*.frag` stubs, the `gpu/tile_*_fragment.glsl` stubs and `liquid_glass_renderer.shaderbundle.json` are generated from `lib/src/painting/shader_constants.dart`, `FinalShaderVariant` and `AtlasShader`, where the numbers, uniform layouts and variants Dart and the shaders share live. Don't edit them: change the table and run `flutter test --enable-impeller --enable-flutter-gpu --dart-define=UPDATE_SHADER_CONSTANTS=true test/shader_constants_test.dart test/src/final_shader_variant_test.dart test/src/atlas_shaders_test.dart`
- Flutter GPU shaders are built by `hook/build.dart` from the shaderbundle json, whose bundles (`AtlasBundle`) it compiles side by side and an app reads as its glass first draws with them. The hook compiles again only where the shaders, itself or `impellerc` changed since `build/shaderbundles.json` was written, which CI keeps from one run to the next

The shaders `pubspec.yaml` lists (`fake_glass_surface.frag`, `fake_glass_field_surface.frag`, `bent_content.frag`) are compiled by the Flutter tool (they support SkSL for Skia/web). The `liquid_glass_final_render*` shaders are compiled by `hook/build.dart` into `build/shaderbundles/*.iplr` for all Impeller runtime stages and loaded via `FragmentProgram.fromAsset`. Edit `.frag` files and run `flutter run` to hot reload changes (though shaders typically require full restart).
