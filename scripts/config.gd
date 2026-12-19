class_name GameConfig
## Central tuning knobs. Nothing here is required by the engine - it just keeps magic numbers in one place.

const SHOW_FPS := true               # small fps counter (top-left) - handy while testing on a phone
const DEBUG_KEYS := false            # N = day/night preview, C = next colour, V = next tuk-tuk, Backspace = reset

# --- world layout (metres) ---
const BLOCK := 64.0                  # building block size
const SIDEWALK := 3.0
const STREET_W := 24.0               # asphalt width of every street: 6 lanes
const AVENUE_W := 24.0               # asphalt width of the two main avenues / highways: 6 lanes (3 each way) + median
const GRID_HALF := 4                 # road lines -4..4 => 8 x 8 blocks
const CURB_H := 0.18
const CURB_BEVEL := 0.30             # curbs are bevelled so wheels roll up them instead of hitting a wall
const NEAR_DETAIL_RANGE := 140.0     # balconies / awnings / AC units are only drawn closer than this (m)
const HIGHWAY_LEN := 1000.0          # the two avenues continue this far to the satellite cities (Giza / Luxor / Alexandria / Aswan)
const TOWN_T0 := 610.0               # satellite cities start this far beyond the main city edge (along each highway)
const TOWN_LEN := 354.0              # 3 blocks of 86 m + 4 six-lane streets of 24 m
const BRANCH_LEN := 450.0            # branch highways to the four corner cities
const ROAD_STUB := 220.0             # roads keep going this far beyond the city into the open desert

# --- vehicle ---
const BASE_TOP_SPEED := 16.5         # m/s (~60 km/h) for a 1.0 speed multiplier - a medium, city-friendly top speed (was 24 m/s = 86 km/h)

# --- Stage 2: living city ---
const TRAFFIC_COUNT := 30            # AI vehicles alive at once (they are recycled around the player). Lower on weak phones.
const TRAFFIC_LANE_SPEED := 11.0     # m/s (~40 km/h) cruising speed of a normal car in the city
const TRAFFIC_LIGHTS := true         # traffic lights on the inner junctions
const PED_COUNT := 120                # pedestrians alive at once (recycled around the player)
const PEDESTRIANS_REACT := true      # a pedestrian hit by the player stumbles, falls and gets up again (no gore)

# --- Stage 3: day / night + radio ---
const DAY_NIGHT_CYCLE := true        # false = time stands still (use START_HOUR)
const DAY_LENGTH_SEC := 480.0        # real seconds for one full 24 h day (8 minutes)
const START_HOUR := 15.5             # game starts in the late afternoon
const RADIO_START_ON := true         # radio plays the first station when the game starts
const RADIO_VOLUME_DB := -11.0

# --- Stage 4: fuel, money, passengers ---
# Numbers are first guesses built from the vehicle / driver data of the Flutter game (tank, full_cost, tips, extra_time).
# Tune freely - nothing else depends on them.
const START_MONEY := 100.0           # EGP in the wallet at the start
const FUEL_L_PER_KM := 1.0           # litres per km for an 8 L tuk-tuk (bigger tanks burn more: x sqrt(tank / 8))
const FUEL_IDLE_L_PER_S := 0.004     # engine running, not moving
const REFUEL_L_PER_S := 4.0          # pump speed
const FARE_BASE := 10.0              # EGP per trip
const FARE_PER_M := 0.07             # EGP per metre of the trip (400 m -> 38 EGP)
const TIP_MAX_SHARE := 0.30          # extra tip (x driver "tips" factor) for arriving early
const TRIP_SPEED_ALLOWANCE := 7.0    # m/s used to compute the time limit of a trip
const TRIP_EXTRA_SECONDS := 25.0     # + driver extra_time
const CRASH_PENALTY := 2.0           # EGP deducted from the fare for every hard bump during the ride
const TOW_COST := 30.0               # EGP, when you run dry and nobody helps you
const PASSENGERS_ON := true
const HAIL_APP_NAME := "Yalla Ride"       # the in-game ride-hailing app used by private cars (sedan / hatchback / Fiat / SUV)
const HAIL_APP_NAME_AR := "يلا رايد"
const INTERCITY_BUS_SPEED := 11.0          # m/s used for the schedule of a bus / microbus line between cities


# --- chosen in the start menu (Settings page), see SaveData ---
static func traffic_count() -> int:
	var i := 0 if SaveData.safe_level() > 0 else clampi(int(SaveData.setting("traffic")), 0, 2)
	return [10, TRAFFIC_COUNT, 52][i]

static func ped_count() -> int:
	var i := 0 if SaveData.safe_level() > 0 else clampi(int(SaveData.setting("peds")), 0, 2)
	return [40, PED_COUNT, 200][i]
