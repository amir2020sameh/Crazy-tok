# Crazy Tuk-Tuk 3D — Stage 1

The Godot 4 rebuild of *Crazy Tuk-Tuk*. Real 3D (no sprites): a drivable tuk-tuk with raycast-suspension physics,
an Egyptian city district built from real geometry, a GTA-style chase camera and Android touch controls.

![driving](docs/screenshots/driving_view.png)
![city](docs/screenshots/city_aerial.png)

## Open / run
* Godot **4.3** (newer 4.x should open it too). Open `project.godot`, press **F5**. First open imports assets (~1 min).
* Renderer: **Compatibility (OpenGL ES 3)** — the safest choice for Android phones of every class.

| Desktop test keys | |
|---|---|
| W / ↑ , S / ↓ / Space , A D / ← → | gas, brake, steer |
| R | reverse gear on/off (like the on-screen **R** button) |
| H | horn |
| Backspace | put the tuk-tuk back on its wheels |
| V / C / B / N | next tuk-tuk model / next paint colour / next driver / day-night preview (also on-screen buttons, top right) |

Touch: **steering wheel** (left, turn it with a finger — relative rotation, ±126°, springs back), **GAS**, **BRAKE**, **HORN**, **R** (reverse toggle),
**↺** reset. Drag with any free finger to look around; the camera recentres by itself.

## Android build
1. **GitHub Actions** (recommended, same flow as your Flutter project): push this folder to a repo → *Actions → Build Android APK (Godot 4)* → download the APK artifact.
   Uses your existing `signing/debug.keystore`; package id is `com.crazytuktuk.tuktuk3d`, so it installs **next to** the Flutter game.
2. **Godot editor**: *Editor → Manage Export Templates* (download 4.3), set Android SDK + JDK in *Editor Settings → Export → Android*, then *Project → Export → Android → Export Project*. `export_presets.cfg` is already filled in (arm64-v8a, landscape, immersive, GLES3).

## What is where
```
assets/models/*.glb      ALL 18 original vehicles, exported from your 3D kit (tools/legacy_models) – real meshes, separate wheel nodes
assets/audio/*           your original sounds + the 7 radio tracks (copied unchanged)
scripts/data/            vehicle_defs.gd = port of models.dart (drivers, colours, vehicle stats); model_meta.gd = generated wheel layouts
scripts/vehicle/         arcade_vehicle.gd (physics), vehicle_visual.gd (paint/driver colours, wheels), drive_input.gd
scripts/camera/          chase_camera.gd
scripts/world/           city_generator.gd (+ mesh_builder.gd), atmosphere.gd
scripts/ui/              touch_controls.gd, hud.gd          scripts/audio/vehicle_audio.gd
shaders/                 facade / road / pavement / ground (procedural – no texture files, so the APK stays small)
tools/export_models.py   re-exports the .glb files from the legacy Python models
tests/                   physics_test.gd, shot.gd, geom_stats.gd (headless checks, see below)
```

## Tuning (all in one place)
* `scripts/config.gd` — city layout, base top speed, debug UI, fps counter.
* `scripts/vehicle/arcade_vehicle.gd` — header constants: suspension travel, grip, steering lock, roll behaviour.
* Performance knobs if a phone struggles: `project.godot → rendering/lights_and_shadows/directional_shadow/size` (2048 → 1024),
  `Atmosphere.sun.directional_shadow_max_distance`, `GameConfig.NEAR_DETAIL_RANGE`, MSAA is off by default.

## What was verified in the dev sandbox — and what was not
Verified (Godot 4.3, headless + software OpenGL):
* project imports with no script errors; all 18 models import with materials and wheels;
* driving physics numbers (`tests/physics_test.gd`): 0→55 km/h ≈ 6 s, top ≈ 77 km/h, 22 m/s → stop in ≈ 29 m, U-turn radius ≈ 4 m (fits the 10 m streets), 3–4° body lean at full lock, no flipping in slalom/full-lock tests, identical for the three tuk-tuk models;
* the real scene renders (screenshots above), ≈ 120k triangles / ≈ 250 draw calls per frame in the busiest view;
* `--export-pack` for the Android preset works (6 MB pack).

**Not verified: an actual APK build and real-device performance/feel.** There is no Android SDK or phone in the sandbox.
The GitHub workflow follows the standard godot-ci recipe but has never been run. Please build, install, and tell me: fps, how the wheel/pedals feel, anything cut off on your screen.

## Known limits of Stage 1 (by design)
* Cars/bikes/buses exist as models + stats but only the three tuk-tuks are tuned and selectable.
* Day/night is a static preview toggle; the animated cycle, traffic, pedestrians, fuel, garage, passengers, radio, voices, menus, saved progress are the next stages.
* Shop signs are colour bands, not Arabic text yet (needs a bundled Arabic font — comes with the menus stage).
