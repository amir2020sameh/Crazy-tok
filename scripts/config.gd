class_name GameConfig
## Central tuning knobs. Nothing here is required by the engine - it just keeps magic numbers in one place.

const SHOW_FPS := true               # small fps counter (top-left) - handy while testing on a phone
const DEBUG_KEYS := true             # N = day/night preview, C = next colour, V = next tuk-tuk, Backspace = reset

# --- world layout (metres) ---
const BLOCK := 64.0                  # building block size
const SIDEWALK := 3.0
const STREET_W := 10.0               # asphalt width of an ordinary street
const AVENUE_W := 16.0               # asphalt width of the two main avenues (x = 0 and z = 0)
const GRID_HALF := 3                 # road lines -3..3 => 6 x 6 blocks
const CURB_H := 0.18
const CURB_BEVEL := 0.30             # curbs are bevelled so wheels roll up them instead of hitting a wall
const NEAR_DETAIL_RANGE := 140.0     # balconies / awnings / AC units are only drawn closer than this (m)
const ROAD_STUB := 220.0             # roads keep going this far beyond the city into the open desert

# --- vehicle ---
const BASE_TOP_SPEED := 24.0         # m/s (~86 km/h) for a 1.0 speed multiplier, like baseMax in game.dart
