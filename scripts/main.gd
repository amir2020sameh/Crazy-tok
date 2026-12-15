extends Node3D
## Game root: builds the district, spawns the player's tuk-tuk, wires input -> vehicle -> camera -> HUD,
## and (Stage 2) fills the streets with traffic, traffic lights and pedestrians.

const KB_STEER_RATE := 3.2
const VEHICLE_LABELS := {
	"ape": "Tuk-tuk (Ape)", "tuk": "Tuk-tuk", "koko": "Tuk-tuk (Koko)", "moto": "Motorcycle", "scooter": "Scooter",
	"hatch": "Hatchback", "fiat": "Fiat 128", "sedan": "Sedan", "taxi": "Taxi", "suv": "SUV", "pickup": "Pickup", "microbus": "Microbus",
}

@onready var city: CityGenerator = $City
@onready var cam: ChaseCamera = $Camera
@onready var touch: TouchControls = $UI/Touch
@onready var hud: Hud = $UI/Hud
@onready var ui: CanvasLayer = $UI

var vehicle: ArcadeVehicle
var audio: VehicleAudio
var atmo: Atmosphere
var traffic: TrafficManager
var peds: PedestrianManager
var radio: RadioPlayer
var gameplay: Gameplay
var model_index := 0
var color_index := 0
var driver_index := 0
var night_on := false
var _kb_steer := 0.0
var _loading: Control
var _bar: ProgressBar
var _load_lbl: Label
var ready_to_drive := false


func _ready() -> void:
	_setup_input_map()
	_build_loading()
	atmo = Atmosphere.new()
	add_child(atmo)
	atmo.setup(self, city)
	atmo.night_changed.connect(_on_night_changed)
	touch.camera_drag.connect(func(d: Vector2): cam.orbit(-d.x * 0.006, d.y * 0.004))
	touch.reset_pressed.connect(func(): if vehicle: vehicle.request_reset())
	touch.debug_action.connect(_on_debug_action)
	city.progress.connect(func(f: float): _bar.value = f * 100.0)
	await get_tree().process_frame
	await city.generate(7)
	atmo.set_time(atmo.hour)                 # push the current time of day into the freshly built city materials
	_spawn_vehicle(Transform3D(Basis(Vector3.UP, city.spawn_yaw), city.spawn_point))
	# Stage 2: living city (traffic lights + AI traffic + pedestrians)
	_load_lbl.text = "Filling the streets..."
	_bar.value = 0.0
	var get_player := func(): return vehicle
	traffic = TrafficManager.new()
	traffic.name = "Traffic"
	add_child(traffic)
	traffic.setup(city, cam, get_player)
	await traffic.populate(func(f: float): _bar.value = f * 90.0)
	traffic.set_night_level(atmo.night)
	peds = PedestrianManager.new()
	peds.name = "Pedestrians"
	add_child(peds)
	peds.setup(city, cam, get_player)
	peds.populate()
	_bar.value = 100.0
	radio = RadioPlayer.new()
	radio.name = "Radio"
	add_child(radio)
	radio.station_changed.connect(func(_i: int, t: String): hud.show_radio(t))
	touch.radio_pressed.connect(radio.next_station)
	gameplay = Gameplay.new()
	gameplay.name = "Gameplay"
	add_child(gameplay)
	gameplay.setup(city, cam, get_player, hud, self)
	_loading.hide()
	ready_to_drive = true


func _build_loading() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.07, 0.06)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(bg)
	var lbl := Label.new()
	lbl.text = "Building the city..."
	lbl.add_theme_font_size_override("font_size", 34)
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.position = Vector2(-150, -50)
	bg.add_child(lbl)
	_load_lbl = lbl
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(420, 22)
	_bar.set_anchors_preset(Control.PRESET_CENTER)
	_bar.position = Vector2(-210, 10)
	_bar.show_percentage = false
	bg.add_child(_bar)
	_loading = bg


func _spawn_vehicle(xf: Transform3D) -> void:
	if vehicle:
		vehicle.queue_free()
		vehicle = null
	if audio:
		audio.queue_free()
	var m: Dictionary = VehicleDefs.stage1_models()[model_index]
	var drv: Dictionary = VehicleDefs.DRIVERS[driver_index]
	var tint: Color = VehicleDefs.argb(VehicleDefs.COLORS[color_index]["color"])
	vehicle = ArcadeVehicle.new()
	vehicle.name = "Player"
	add_child(vehicle)
	vehicle.setup(m, drv, tint)
	vehicle.global_transform = xf
	vehicle.visual.global_transform = xf
	cam.target = vehicle
	cam.snap()
	hud.vehicle = vehicle
	audio = VehicleAudio.new()
	add_child(audio)
	audio.connect_vehicle(vehicle)
	vehicle.visual.set_headlights(night_on)


func _on_debug_action(a: String) -> void:
	match a:
		"vehicle":
			model_index = (model_index + 1) % VehicleDefs.stage1_models().size()
			_respawn_in_place()
			var gid: String = VehicleDefs.stage1_models()[model_index]["glb"]
			hud.toast("%s  (%d/%d)" % [VEHICLE_LABELS.get(gid, gid), model_index + 1, VehicleDefs.stage1_models().size()], Color(1, 0.9, 0.5))
		"color":
			color_index = (color_index + 1) % VehicleDefs.COLORS.size()
			if vehicle:
				vehicle.visual.set_tint(VehicleDefs.argb(VehicleDefs.COLORS[color_index]["color"]))
		"night":
			atmo.set_night(not night_on)           # jumps to late evening / noon, the cycle then simply continues
		"driver":
			driver_index = (driver_index + 1) % VehicleDefs.DRIVERS.size()
			_respawn_in_place()


func _respawn_in_place() -> void:
	if vehicle == null:
		return
	var xf := vehicle.global_transform
	xf.origin.y += 0.3
	xf.basis = Basis(Vector3.UP, vehicle.get_heading_yaw())
	_spawn_vehicle(xf)


func _on_night_changed(n: float) -> void:
	var was := night_on
	if n > 0.5:
		night_on = true
	elif n < 0.35:
		night_on = false                        # hysteresis: headlights do not flicker around dusk
	if night_on != was and vehicle:
		vehicle.visual.set_headlights(night_on)
	if traffic:
		traffic.set_night_level(n)


func _process(_dt: float) -> void:
	if ready_to_drive:
		hud.clock_text = atmo.clock_text()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_M and radio:
		radio.next_station()
	if not GameConfig.DEBUG_KEYS or not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).keycode:
		KEY_N: _on_debug_action("night")
		KEY_C: _on_debug_action("color")
		KEY_V: _on_debug_action("vehicle")
		KEY_B: _on_debug_action("driver")
		KEY_BACKSPACE: if vehicle: vehicle.request_reset()
		KEY_R: touch.reverse_on = not touch.reverse_on


func _physics_process(delta: float) -> void:
	if vehicle == null:
		return
	var di := vehicle.controls
	touch.apply_to(di)
	# keyboard (desktop testing) is merged on top of touch
	var k_steer := Input.get_axis("steer_left", "steer_right")
	_kb_steer = move_toward(_kb_steer, k_steer, delta * KB_STEER_RATE * (2.0 if k_steer == 0.0 else 1.0))
	if absf(_kb_steer) > 0.001:
		di.steer = _kb_steer
	if Input.is_action_pressed("accelerate"):
		di.throttle = 1.0
	if Input.is_action_pressed("brake"):
		di.brake = 1.0
	if Input.is_action_pressed("horn"):
		di.horn = true
	di.reverse = touch.reverse_on
	hud.reverse_on = touch.reverse_on


func _setup_input_map() -> void:
	var binds := {
		"steer_left": [KEY_A, KEY_LEFT],
		"steer_right": [KEY_D, KEY_RIGHT],
		"accelerate": [KEY_W, KEY_UP],
		"brake": [KEY_S, KEY_DOWN, KEY_SPACE],
		"horn": [KEY_H],
	}
	for action in binds:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in binds[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
