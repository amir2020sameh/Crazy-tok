# Crazy Tuk-Tuk 3D — Stages 1-4 (drive, living city, day/night + radio, fuel + passengers)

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
* `scripts/config.gd` — city layout, base top speed, debug UI, fps counter, traffic / pedestrian counts and lights.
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


## Stage 2 — the living city (new)
![traffic](docs/screenshots/s2_traffic.png)
![junction](docs/screenshots/s2_junction_lights.png)
![pedestrians](docs/screenshots/s2_pedestrians.png)

* **Traffic lights** on the 24 inner junctions (`scripts/traffic/traffic_lights.gd`): shared 26 s cycle (green 9.5 s, yellow 2 s, all-red 1.5 s), 7 draw calls for the whole city.
* **AI traffic** (`scripts/traffic/`): 22 vehicles using your ORIGINAL models - tuk-tuks, taxis, sedans, hatchbacks, Fiat 128, SUV, pickup, microbuses, buses, motorcycles, scooters, bread bikes. They drive on the **right**, follow the lane network (`scripts/world/road_network.gd`, built from the real roads), stop at red lights, keep a safe gap, slow for corners, yield before turning left, peel off right at the roundabout, and honk if you block them. Buses avoid tight street corners. They are physical: your tuk-tuk bumps into them.
* **Recycling**: only `GameConfig.TRAFFIC_COUNT` / `PED_COUNT` exist at any time; whoever is far behind and off screen is moved to a free spot ahead, so the whole district feels busy wherever you drive.
* **Pedestrians** (`scripts/pedestrians/`): 70 people (men, men in galabeya, women in abaya + headscarf, children) walk the real sidewalks, pause and turn around. One MultiMesh per type + a vertex-shader walk cycle = 3 draw calls. If you hit one they stumble, fall and get up again (no gore) and you lose a little speed (`GameConfig.PEDESTRIANS_REACT`).
* **Sound**: 3D engine loops on the 4 nearest vehicles, 3D horns (your horn.wav / horn_car.wav / horn_bus.wav). **Night**: traffic lamps glow (N button).

**Verified in the dev sandbox (Godot 4.3, headless)** - `tests/traffic_test.gd` (14 seeds x 90 s game time): no NaN, no red-light running, no overlapping vehicles, nobody permanently stuck (longest wait = one red phase + a left turn); `--crash`: the player bumps into a parked traffic car and does not drive through it; player physics unchanged (`tests/physics_test.gd`). Screenshots rendered with software OpenGL (`tests/shot_stage2.gd`): 350-600 draw calls, 170-250k triangles per frame.

**Not verified:** real phone fps. The busiest views are ~100-300 draw calls heavier than Stage 1. If your phone struggles, lower `TRAFFIC_COUNT` (22 -> 12) and `PED_COUNT` (70 -> 40) in `scripts/config.gd` first.

Stage 2 limits (by design): pedestrians stay on their block's sidewalks (no street crossing yet); traffic does not react to pedestrians or sirens; the garage / customisation, menus, voices and saved progress are the next stages.


## Stage 3 — day / night cycle + radio (new)
![day and night](docs/screenshots/s3_daynight.png)

* **Continuous 24 h cycle** (`scripts/world/atmosphere.gd`): the sun travels east -> west (sunrise 06:00, sunset 18:00), orange dawn / dusk sky, shadows follow the sun, lit windows and street lamps fade in at dusk. One game day = `GameConfig.DAY_LENGTH_SEC` = 8 real minutes; the game starts at 15:30 (`START_HOUR`); `DAY_NIGHT_CYCLE = false` freezes time. The clock is shown top-left under the fps counter.
* **Automatic lights**: your headlights switch on at dusk (with hysteresis, no flicker) and every traffic vehicle's lamps glow with the darkness.
* **Radio** (`scripts/audio/radio.gd`): your 7 original tracks as stations (Baladi, Nay, Yalla, Zaffa, Shaabi, Calm, Road Mix) + off. Tap the purple **♪** button (top right, under the reset button) or press **M** to switch; the station name appears on screen. Stations keep "playing" while you listen to another one, like real radio. `RADIO_START_ON` / `RADIO_VOLUME_DB` in `config.gd`.
* **N button / key**: now jumps between noon and late evening; the cycle simply continues from there.

Verified headless: `tests/daynight_test.gd` (night level / sun elevation / headlights at 14 times of day, radio sequence + looping, the clock advances 3 h in 60 s) and screenshots at dawn / noon / sunset / dusk / night (`tests/shot_stage3.gd`). Not verified: how the tracks sound on a phone speaker, and mobile fps (the cycle itself costs almost nothing: 5 light updates per second).


## Stage 4 — fuel, money, passengers (new)
![gameplay](docs/screenshots/s4_gameplay.png)

* **Fuel** (`scripts/game/gameplay.gd`): the tank size and refill price come from your vehicle data (`tank`, `full_cost` -> 11.25 EGP per litre for the 8 L tuk-tuk). It burns with distance (about 1-1.3 L/km, bigger vehicles burn more) and a little when idling. Bar + litres top-left; the bar blinks red under 15 % and the arrow then points to the nearest station. Empty = the engine dies; after 5 s standing still you are **towed** to a station with 2 L for 30 EGP.
* **Gas stations** (`scripts/game/gas_station.gd`): two stations on the main avenue (east of the roundabout on the south side, west of it on the north side, i.e. in the lane you drive in) with pump island, striped canopy and a tall FUEL sign. Stop in the marked lane below ~9 km/h: the tank fills automatically and you pay the pump price. The game starts right at the first station.
* **Passengers**: a yellow light column + a person at the kerb; stop within ~8 m (below 11 km/h) to pick him up, then follow the arrow to the **green** column. The arrow at the top centre always points to the current target (distance in metres). **Fare** = 10 EGP + 0.07 EGP per metre; there is a **time limit** (distance / 7 m/s + 25 s + the driver's `extra_time`); arriving early adds a **tip** (up to 30 % x the driver's `tips` factor, so Reem earns more); arriving late cuts the fare by up to 60 %; every hard bump during the ride costs 2 EGP. Money (EGP) is shown top-left, sounds are your pickup / cash / tick / gameover files.
* All numbers are in `GameConfig` (`START_MONEY`, `FARE_*`, `TIP_MAX_SHARE`, `FUEL_*`, `TOW_COST`, `PASSENGERS_ON`) - they are first guesses from your data, not copied from the Flutter rules (the Flutter source was not part of the upload). Send `game.dart` and I will port the real formulas.

Verified headless: `tests/gameplay_test.gd` (fresh game, fuel burn, refuelling cost = litres x price, pickup, on-time fare + tip, late fare >= 40 %, next passenger, tow when empty) and screenshots `tests/shot_stage4.gd`. Not verified on a phone: balance / feel of the economy.

## Start menu — choose everything, then play (new)

The game now opens on a menu with a rotating 3D showroom (`scripts/ui/start_menu.gd`, `showroom.gd`). Tabs (English + Arabic):

| Tab | What it does |
|---|---|
| Vehicle | pick any of the 12 vehicles + the driver, see speed / acceleration / handling / tank |
| Paint | body colour and accent colour (18 presets + a hue/saturation/brightness picker), finish gloss / matte / metallic. Glass, tyres and lamps are never painted. Changes the real 3D materials. |
| Accessories | window tint, rim colour, roof LED bar, spoiler, delivery box (bikes), underglow, Ramadan lantern, Egypt flag. They are real meshes mounted on the model's surface. Cosmetic for now. |
| Fuel | fill the tank with your money (+5 L, +10 L, full). Every vehicle keeps its own fuel level. |
| Music | the 7 built-in stations + **your own songs** (.mp3 / .ogg, any number of tracks, playlist, prev / play-pause / next, remove). They also play on the in-game radio. |
| Settings | master / music / effects volume, graphics quality, shadows, FPS counter, traffic and pedestrian density, start time of day, day/night cycle, camera distance and sensitivity, steering sensitivity, infinite fuel (testing), reset progress |

PLAY builds the city with these choices. The ☰ button (top right while driving) or the Android back button opens the same menu as a
pause menu; RESUME applies the new vehicle / paint / accessories / fuel. Everything is saved to `user://save.json`
(money, chosen vehicle, paint and accessories per vehicle, fuel per vehicle, settings) every 10 s, when the menu opens and when the app is paused.

**Music:** the game cannot ship commercial recordings (for example Umm Kulthum or Amr Khairat). Add your own copies with the
"Add my songs" button, or copy `.mp3` / `.ogg` files into the app's `user://music` folder (Android: `Music/TukTuk` is also scanned).
Android 13+ needs the audio permission for the file picker (already listed in `export_presets.cfg`).

**Bug fixed on the way:** the `.glb` scenes are `<name> -> Model -> Body / Wheel_n`, but `VehicleVisual` looked for `Body` directly under the
root, so colours and wheel animation never reached the meshes. It now finds the `Model` node.

New tests: `tests/shot_vehicles.gd` (renders every vehicle with accessories), `tests/shot_menu.gd` (every menu tab),
`tests/flow_test.gd` (menu -> PLAY -> drive -> pause -> change vehicle -> resume -> save). The screenshot tests need a display
(`xvfb-run -a godot --rendering-driver opengl3 ...`).

## Phase 1 of the vehicle brief — drivable car and motorcycle (new)

Twelve of the original vehicles are now selectable and drivable, with handling that depends on the vehicle type
(`ArcadeVehicle.kind`, derived from the wheel count in `ModelMeta`):

| kind | vehicles | how it drives |
|---|---|---|
| `three` | Ape, Tuk, Koko tuk-tuks | unchanged from Stage 1 (single front wheel, rear drive) |
| `four`  | hatch, fiat, sedan, taxi, suv, pickup, microbus | front steering, rear drive, ~25 % more engine pull than a tuk-tuk, weight transfer from the suspension |
| `two`   | moto, scooter | a roll controller leans the bike into corners (lean = atan(lateral accel / g), max 32°), keeps it upright when stopped; steering is limited at speed so the bike turns by leaning |

Switch vehicle in game with the debug **V** key / on-screen debug button; the vehicle name is shown as a toast.
Bus, trailer, tractor, bicycle, airliner and helicopter are intentionally still not selectable (later phases).

Tests (run with the Godot 4.3 editor binary, headless):
```
godot --headless --fixed-fps 60 --path . --script res://tests/physics_test.gd -- sedan      # any model id
godot --headless --fixed-fps 60 --path . --script res://tests/lean_dir_test.gd -- moto      # bike leans INTO the turn
godot --headless --fixed-fps 60 --path . --script res://tests/smoke_vehicles.gd             # all 12 in the real city scene
```
Verified in the sandbox: all 12 vehicles run the full physics suite and the city smoke test without script errors or
tipping over; bike lean direction matches turn direction. NOT verified: how it feels with a thumb on a phone screen,
the Android export of this version, frame rate on a real device, and the bike's handlebars (only the front wheel
turns visually, the fork/handlebar mesh is part of the body).

## Known limits of Stage 1 (by design)
* Cars/bikes/buses exist as models + stats but only the three tuk-tuks are tuned and selectable.
* Day/night is a static preview toggle; the animated cycle, traffic, pedestrians, fuel, garage, passengers, radio, voices, menus, saved progress are the next stages.
* Shop signs are colour bands, not Arabic text yet (needs a bundled Arabic font — comes with the menus stage).

## Update — realistic cars, real roads, medium speed, gearbox
* **Speed**: `GameConfig.BASE_TOP_SPEED` 24 -> 16.5 m/s: a sedan tops out at ~68 km/h, a tuk-tuk ~60 km/h (was ~100).
* **Gearbox** (`ArcadeVehicle`): 5 forward gears + R. Each gear has its own top speed (22 / 40 / 60 / 80 / 100 % of the vehicle's top speed) and pull
  (1st strong and short, 5th long and weak; pulling away in a tall gear lugs). Engine rpm / sound follow the gear.
  * **MAN** (default): you pick the gear - **+** / **−** buttons (left of the pedals), keys **E / Q** (or Shift / Ctrl). **−** in 1st at a standstill = reverse, **+** from reverse = 1st.
    The rev bar turns red and **SHIFT UP +** blinks at the limiter.
  * **AUTO**: tap the MAN/AUTO button or key **T** (also in Settings -> Controls -> Automatic gearbox). Touching +/− in AUTO takes over manually.
  * Tests: `tests/gear_test.gd`.
* **Cars**: `tools/legacy_models/models3.py` — new sedan, taxi, hatchback, SUV (roof rails, spare wheel), pickup (roof light bar, bull bar, fender flares, mud tyres),
  microbus and city bus (LED destination board, door bands) with smooth shells, tinted glasshouse + pillars, lamps, grilles, alloy wheels with tread.
  Re-export with `python3 tools/export_models.py`. Paint / rims / accessories still work.
* **Roads**: asphalt shader with grain, cracks, lane polish, sand creeping from the edges and retro-reflective paint at night; the four avenues leaving the city
  are now desert highways with steel guardrails (collidable), reflector posts, street lamps and date palms (`CityGenerator._make_highway_edges`).
* **Bus** is now a selectable vehicle (city bus, ~50 km/h top speed).
* **Car carrier** (ناقلة سيارات): two-deck lorry carrying 6 cars, selectable, top speed ~53 km/h (`build_carrier` in models3.py).
* **Classic tuk-tuk** rebuilt in the black + yellow livery (red visor, chrome round headlamp, open bench).
* City: bus shelters and speed-limit signs along the pavements; tuk-tuk visor/windscreen reworked.
* Stability: lighter models (halved triangles), simpler road shader, 16 traffic vehicles, 1024 shadow map; tests/soak_test.gd for long-run checks.

## Update v8 - Egypt, bigger city, four more cities
- Main city is now 8 x 8 blocks (GRID_HALF 4). Far blocks are culled beyond 620 m.
- The two avenues are now 1 km highways (GameConfig.HIGHWAY_LEN) with guardrails, ending in a turn-around plaza:
  - East: **Giza** - Khufu / Khafre / Menkaure pyramids, three queens' pyramids, the Great Sphinx, desert town, mosque minaret.
  - North: **Luxor** - avenue of ram sphinxes, obelisks, Karnak style pylon gate and columned hall you drive through, town.
  - West: **Alexandria** - corniche town, the sea, Pharos lighthouse (lantern glows at night).
  - South: **Aswan** - Nubian coloured houses, Nile crossed by a bridge with feluccas, Philae style temple island, Abu Simbel facade.
- Each town has a green name gantry (English + Arabic). Code: scripts/world/landmarks.gd. Hills pushed farther out.
- Everything is merged into 5 meshes, no shadows, towns have a visibility range, so cost stays low.
- Tests: tests/shot_cities.gd, tests/shot_cities2.gd (screenshots).

## Update v9 - 6-lane roads + crash guard
- Avenues/highways are now 24 m wide (6 lanes: 3 each way + median), streets 14 m (4 lanes). Lane markings, traffic lanes,
  gas stations, roundabout (r 8.5), highway rails and all the Egyptian landmarks were re-fitted to the new width.
- Crash guard (scripts/main.gd): the game marks "running" in the save file and clears it on a normal pause / close. If the next
  start finds it still set, the last session was killed (out of memory, GPU, overheating) -> safe_level +1:
  level 1 = low resolution scale, no shadows, light traffic / pedestrians, view distance 1800 m; level 2 = even lower, 1100 m.
- Frame-rate watchdog: on phones, 8 s below 20 fps while driving raises safe_level automatically (toast shown).
- On phones the whole game renders at 720p and is upscaled (Window content scale mode = viewport) - far less GPU load/heat.
- File logging enabled on Android (project.godot [debug]); logs are in the app's user:// logs folder.
- Test flags: `--lowres` simulates the phone resolution mode, `--nowatchdog` disables the watchdog.

## Update v10 - paved satellite cities, 4 more cities, 6-lane streets everywhere
- Every street in the main city is now 24 m / 6 lanes (STREET_W = AVENUE_W = 24). Shader draws 6 lanes everywhere.
- The four satellite cities (Giza, Luxor, Alexandria, Aswan) are now real paved cities: 3x2 blocks with raised sidewalks,
  six-lane cross streets and parallel streets, junctions, zebra crossings, palm courtyards, a mosque minaret and a name gantry.
  The highway guardrails open up inside the cities so the streets connect.
- Four new cities in the corners, on branch highways that leave the last street of a satellite city:
  Port Said (NE, from Luxor: striped lighthouse + cargo ship + sea), Sharm El Sheikh (SE, from Giza: Red Sea, boats, parasols),
  Siwa (SW, from Aswan: mud-brick Shali fortress + oasis lake), Marsa Matrouh (NW, from Alexandria: beach + parasols).
- Abu Simbel moved behind the Aswan turn-around plaza. Code: scripts/world/landmarks.gd (_city_grid, _branch).
- Test: tests/shot_towns.gd

## Update v11 - crowds, traffic and passengers in every city
- Traffic: the lane graph (scripts/world/road_network.gd) is now built from every registered road centre line
  (CityGenerator.road_segs), so cars drive in the main city, on the highways, in the 8 satellite / corner cities and on the branch
  highways. Junctions with 4 roads get traffic lights, plazas are dead ends where cars U-turn.
  GameConfig.TRAFFIC_COUNT 16 -> 30, PED_COUNT 70 -> 120 (settings tiers 10/30/52 and 40/120/200).
- Pedestrians walk on the sidewalks of all cities (blocks per district, bigger loops for the 86 m satellite blocks).
- Passengers: every city has pickup spots (CityGenerator.districts). 45 % of the trips go to ANOTHER city (distance based fare x1.35,
  more time), the rest stay in the same city. The HUD shows "To <city>".
- Small gas station on every turn-around plaza (8 extra stations) so long trips can refuel.
- Tests: tests/world_test.gd (traffic / peds / trips in every city), tests/traffic_test.gd fixed (calls _on_play).


## Menu makeover (v12)
Night-time Egyptian showroom (stars, moon, pyramids + palms on the horizon, swaying stage beams, golden sparkles, glowing turntable,
the car "breathes" on its suspension, a flash ring when you swap vehicles), glass panels with gradient buttons, sheen + pulse on PLAY,
hover / press pop on every button, staggered intro. Files: `scripts/ui/start_menu.gd`, `scripts/ui/showroom.gd`,
`shaders/menu_overlay.gdshader`, `shaders/shine.gdshader`, `shaders/beam.gdshader`.


## Passenger services by vehicle (v13)
| Vehicle | Seats | Job |
|---|---|---|
| Tuk-tuk (ape / classic / koko) | groups of 1-3 | inside the city; ~20 % of trips go out of town (tuk-tuks never take intercity trips) |
| Taxi (white) / pickup | groups of 1-4 / 1-2 | street hail, inside a city or between cities |
| Sedan / hatchback / Fiat / SUV ("malaky") | 4 / 3 / 3 / 4 | ride-hailing app "Yalla Ride": a request card with the rider, rating, price and surge; accept, counter (+15 % / +30 %, inDrive style) or decline; star rating after the ride |
| Microbus | 14 | terminal (mawqef) -> pick a line: city line with 3 stops, or a line to another city; tickets per passenger |
| Bus | 40 | same as the microbus, bigger |
Code: `scripts/data/service_defs.gd` (roles / seats / prices), `scripts/game/transit.gd` (terminals, bus stops, waiting crowds),
`scripts/ui/service_card.gd` (touch / keyboard card: 1-5, Y/N), `scripts/game/gameplay.gd` (all the flows). Test: `tests/service_test.gd`.
