extends Node3D
## Game root.  Flow:  start menu (choose vehicle / paint / accessories / fuel / music / settings)  ->  PLAY  ->  the city is
## built with the chosen settings  ->  driving.  The on-screen menu button (or the Android back button) opens the same menu as a
## pause menu; RESUME applies the changes (new vehicle, paint, accessories, fuel) and continues.

const KB_STEER_RATE := 3.2
const AUTOSAVE_SEC := 10.0
const QUALITY_SCALE := [0.7, 0.85, 1.0]
const START_HOURS := [8.0, 13.0, 18.5, 22.0]
const CAM_DIST_MULT := [0.8, 1.0, 1.3]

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
var menu: StartMenu
var model_index := 0
var driver_index := 0
var night_on := false
var _kb_steer := 0.0
var _loading: Control
var _bar: ProgressBar
var _load_lbl: Label
var _autosave_t := 0.0
var _world_started := false
var ready_to_drive := false


func _ready() -> void:
	SaveData.load_all()
	_crash_guard_start()
	_setup_input_map()
	_ensure_buses()
	_build_loading()
	atmo = Atmosphere.new()
	add_child(atmo)
	atmo.setup(self, city)
	atmo.night_changed.connect(_on_night_changed)
	touch.camera_drag.connect(func(d: Vector2): cam.orbit(-d.x * 0.006 * float(SaveData.setting("cam_sens")), d.y * 0.004 * float(SaveData.setting("cam_sens"))))
	touch.reset_pressed.connect(func(): if vehicle: vehicle.request_reset())
	touch.debug_action.connect(_on_debug_action)
	touch.menu_pressed.connect(_open_pause_menu)
	touch.shift_pressed.connect(_on_shift)
	touch.gear_mode_toggled.connect(_toggle_gear_mode)
	touch.auto_on = bool(SaveData.setting("auto_gear"))
	city.progress.connect(func(f: float): _bar.value = f * 100.0)
	radio = RadioPlayer.new()
	radio.name = "Radio"
	add_child(radio)
	radio.station_changed.connect(func(_i: int, t: String): hud.show_radio(t))
	touch.radio_pressed.connect(radio.next_station)
	menu = StartMenu.new()
	menu.name = "StartMenu"
	menu.radio = radio
	ui.add_child(menu)
	menu.play_pressed.connect(_on_play)
	menu.settings_changed.connect(_apply_settings)
	hud.hide()
	touch.hide()
	get_viewport().disable_3d = true                 # the city is not drawn behind the menu (the showroom has its own world)
	_apply_settings()
	if bool(SaveData.data["music"]["radio_on"]):
		radio.set_station(int(SaveData.data["music"]["track"]) % radio.tracks.size())
	menu.open(false)


# ---- starting the world ------------------------------------------------------------------------------------------
func _on_play() -> void:
	if _world_started:
		_resume()
		return
	_world_started = true
	SaveData.data["music"]["track"] = maxi(radio.index, 0)
	menu.hide()
	_loading.show()
	get_viewport().disable_3d = false
	await _build_world()


func _build_world() -> void:
	_load_lbl.text = "Building the city...  |  بنبني المدينة"
	atmo.hour = START_HOURS[int(SaveData.setting("start_time"))]
	atmo.cycle_on = bool(SaveData.setting("day_cycle"))
	await get_tree().process_frame
	await city.generate(7)
	atmo.set_time(atmo.hour)                 # push the current time of day into the freshly built city materials
	model_index = _index_of(String(SaveData.data["vehicle"]))
	driver_index = int(SaveData.data["driver"])
	_spawn_vehicle(Transform3D(Basis(Vector3.UP, city.spawn_yaw), city.spawn_point))
	_load_lbl.text = "Filling the streets...  |  بنزوّد الزحمة"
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
	gameplay = Gameplay.new()
	gameplay.name = "Gameplay"
	add_child(gameplay)
	gameplay.setup(city, cam, get_player, hud, self)
	_load_vehicle_state()
	_route_buses(self)
	_apply_settings()
	_loading.hide()
	hud.show()
	touch.show()
	ready_to_drive = true
	_play_start_ms = Time.get_ticks_msec()


func _index_of(id: String) -> int:
	var ms := VehicleDefs.stage1_models()
	for i in ms.size():
		if ms[i]["id"] == id:
			return i
	return 0


## Money + the fuel of the vehicle that is now driving, from the save.
func _load_vehicle_state() -> void:
	if gameplay == null or vehicle == null:
		return
	var m: Dictionary = vehicle.model
	gameplay.load_state(float(SaveData.data["money"]), SaveData.fuel_for(String(m["id"]), float(m["tank"])))


func _sync_to_save() -> void:
	if gameplay == null or vehicle == null:
		return
	SaveData.data["money"] = gameplay.money
	SaveData.set_fuel(String(vehicle.model["id"]), gameplay.fuel)


# ---- pause menu -------------------------------------------------------------------------------------------------
func _open_pause_menu() -> void:
	if not ready_to_drive or menu.visible:
		return
	_sync_to_save()
	SaveData.save()
	get_tree().paused = true
	hud.hide()
	touch.hide()
	get_viewport().disable_3d = true
	menu.open(true)


func _resume() -> void:
	var id := String(SaveData.data["vehicle"])
	var drv := int(SaveData.data["driver"])
	var cur_id := String(vehicle.model["id"])
	menu.hide()
	get_viewport().disable_3d = false
	hud.show()
	touch.show()
	get_tree().paused = false
	if id != cur_id or drv != driver_index:
		model_index = _index_of(id)
		driver_index = drv
		_respawn_in_place()
	else:
		vehicle.visual.apply_look(SaveData.look_for(id))
	_load_vehicle_state()
	_apply_settings()


func _build_loading() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.07, 0.06)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.hide()
	ui.add_child(bg)
	var font := FontFile.new()
	font.load_dynamic_font("res://assets/ui/fonts/DejaVuSans.ttf")
	var lbl := Label.new()
	lbl.text = "Building the city..."
	lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", 34)
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.position = Vector2(-260, -60)
	lbl.size = Vector2(520, 50)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	var look := SaveData.look_for(String(m["id"]))
	vehicle = ArcadeVehicle.new()
	vehicle.name = "Player"
	add_child(vehicle)
	vehicle.setup(m, drv, look["body"])
	vehicle.visual.apply_look(look)
	vehicle.global_transform = xf
	vehicle.visual.global_transform = xf
	cam.target = vehicle
	cam.snap()
	hud.vehicle = vehicle
	audio = VehicleAudio.new()
	add_child(audio)
	audio.connect_vehicle(vehicle)
	vehicle.visual.set_headlights(night_on)
	_route_buses(audio)


func _on_debug_action(a: String) -> void:
	match a:
		"vehicle":
			SaveData.data["vehicle"] = VehicleDefs.stage1_models()[(model_index + 1) % VehicleDefs.stage1_models().size()]["id"]
			_sync_to_save()
			model_index = _index_of(String(SaveData.data["vehicle"]))
			_respawn_in_place()
			_load_vehicle_state()
		"night":
			atmo.set_night(not night_on)           # jumps to late evening / noon, the cycle then simply continues
		"driver":
			driver_index = (driver_index + 1) % VehicleDefs.DRIVERS.size()
			SaveData.data["driver"] = driver_index
			_respawn_in_place()


func _respawn_in_place() -> void:
	if vehicle == null:
		return
	var xf := vehicle.global_transform
	xf.origin.y += 0.3
	xf.basis = Basis(Vector3.UP, vehicle.get_heading_yaw())
	_spawn_vehicle(xf)


## Gearbox buttons / keys.  +1 = up, -1 = down.  From reverse, "up" goes back to 1st; "down" in 1st at a standstill selects reverse.
func _on_shift(dir: int) -> void:
	if vehicle == null or not ready_to_drive:
		return
	if touch.reverse_on:
		if dir > 0:
			touch.reverse_on = false
		return
	if dir < 0 and vehicle.gear == 1 and vehicle.speed_kmh < 4.0 and not touch.auto_on:
		touch.reverse_on = true
		return
	if touch.auto_on:
		touch.auto_on = false                    # touching the gear lever in AUTO takes over manually
		SaveData.data["settings"]["auto_gear"] = false
	if dir > 0:
		vehicle.controls.shift_up = true
	else:
		vehicle.controls.shift_down = true


func _toggle_gear_mode() -> void:
	touch.auto_on = not touch.auto_on
	SaveData.data["settings"]["auto_gear"] = touch.auto_on
	if hud:
		hud.toast("Automatic gearbox" if touch.auto_on else "Manual gearbox  |  اختار الغيار بنفسك", Color(0.7, 0.95, 1.0))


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


# ---- settings -----------------------------------------------------------------------------------------------------
func _ensure_buses() -> void:
	for nm in ["Music", "SFX"]:
		if AudioServer.get_bus_index(nm) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, nm)
			AudioServer.set_bus_send(i, "Master")


## Engine, horn, crash, traffic and effect sounds go on the "SFX" bus; the radio keeps the "Music" bus.
func _route_buses(n: Node) -> void:
	if n == radio:
		return
	if n is AudioStreamPlayer:
		(n as AudioStreamPlayer).bus = "SFX"
	elif n is AudioStreamPlayer3D:
		(n as AudioStreamPlayer3D).bus = "SFX"
	for c in n.get_children():
		_route_buses(c)


func _apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(SaveData.setting("master")), 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(float(SaveData.setting("music")), 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(float(SaveData.setting("sfx")), 0.0001)))
	var safe := SaveData.safe_level()
	var q := clampi(int(SaveData.setting("quality")), 0, 2)
	if safe > 0:
		q = 0
	get_viewport().scaling_3d_scale = QUALITY_SCALE[q] if safe < 2 else 0.55
	get_viewport().msaa_3d = Viewport.MSAA_2X if q == 2 else Viewport.MSAA_DISABLED
	_apply_render_res(safe)
	cam.far = [4600.0, 1800.0, 1100.0][safe]
	if atmo and atmo.sun:
		atmo.sun.shadow_enabled = bool(SaveData.setting("shadows")) and safe == 0
		atmo.cycle_on = bool(SaveData.setting("day_cycle"))
	var mult: float = CAM_DIST_MULT[clampi(int(SaveData.setting("cam_dist")), 0, 2)]
	cam.distance = 6.3 * mult
	cam.height = 2.7 * mult
	hud.show_fps = bool(SaveData.setting("fps"))


# ---- input / lifecycle -----------------------------------------------------------------------------------------------
func _process(_dt: float) -> void:
	if ready_to_drive:
		_watchdog(_dt)
		if _last_clean_msg != "" and gameplay:
			gameplay.toast(_last_clean_msg, Color(1.0, 0.8, 0.3))
			_last_clean_msg = ""
		hud.clock_text = atmo.clock_text()
		_autosave_t += _dt
		if _autosave_t >= AUTOSAVE_SEC and not get_tree().paused:
			_autosave_t = 0.0
			_sync_to_save()
			SaveData.save()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_back_pressed()
		NOTIFICATION_APPLICATION_RESUMED:
			SaveData.data["running"] = true
			SaveData.save()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			if ready_to_drive and not menu.visible:
				_sync_to_save()
			SaveData.data["running"] = false          # leaving normally (home button, back, close) is not a crash
			SaveData.save()
			if what == NOTIFICATION_WM_CLOSE_REQUEST:
				get_tree().quit()


# ---- crash guard -----------------------------------------------------------------------------------------------------
## If the previous session never reached a normal pause / close, the app was killed (out of memory, GPU reset, overheating...).
## Then the next start automatically uses a lighter mode: lower resolution, no shadows, fewer cars / pedestrians, shorter view.
## A frame-rate watchdog does the same while playing if the phone cannot keep up (throttling is a common reason for being killed).
var _slow_t := 0.0
var _play_start_ms := 0
var _last_clean_msg := ""


func _crash_guard_start() -> void:
	if bool(SaveData.data.get("running", false)):
		SaveData.data["crash_count"] = int(SaveData.data.get("crash_count", 0)) + 1
		SaveData.data["safe_level"] = mini(SaveData.safe_level() + 1, 2)
		_last_clean_msg = "Last session ended unexpectedly - lighter graphics enabled  |  الأداء اتخفف"
		print("CRASH GUARD: previous session did not exit cleanly -> safe_level=", SaveData.safe_level())
	SaveData.data["running"] = true
	SaveData.save()
	print("Crazy Tuk-Tuk start: safe_level=", SaveData.safe_level(), " crashes=", SaveData.data.get("crash_count", 0),
			" mobile=", OS.has_feature("mobile"), " gpu=", RenderingServer.get_video_adapter_name())


## Phones render the whole game at 720p (or lower in safe mode) and upscale: big saving of GPU fill rate, heat and memory.
func _apply_render_res(_safe: int) -> void:
	var lowres := OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--lowres")
	var win := get_window()
	if not lowres:
		return
	var h := 720                                   # the UI is laid out for 720 p, so the virtual size stays fixed in every mode
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	win.content_scale_size = Vector2i(int(h * 16.0 / 9.0), h)


func _watchdog(dt: float) -> void:
	if not (OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--lowres")):
		return
	if get_tree().paused or SaveData.safe_level() >= 2 or OS.get_cmdline_user_args().has("--nowatchdog"):
		return
	if Time.get_ticks_msec() < _play_start_ms + 20000:       # ignore the loading / first seconds
		return
	if Engine.get_frames_per_second() < 20:
		_slow_t += dt
	else:
		_slow_t = maxf(0.0, _slow_t - dt * 2.0)
	if _slow_t > 8.0:
		_slow_t = 0.0
		SaveData.data["safe_level"] = SaveData.safe_level() + 1
		SaveData.save()
		_apply_settings()
		print("WATCHDOG: low fps -> safe_level=", SaveData.safe_level())
		if gameplay:
			gameplay.toast("Game is running slow - graphics lowered  |  الأداء اتخفف", Color(1.0, 0.8, 0.3))


func _back_pressed() -> void:
	if not ready_to_drive:
		if not _world_started:
			SaveData.save()
			get_tree().quit()
		return
	if menu.visible:
		_on_play()
	else:
		_open_pause_menu()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := (event as InputEventKey).keycode
	if key == KEY_ESCAPE:
		_back_pressed()
		return
	if not ready_to_drive:
		return
	if key == KEY_M and radio:
		radio.next_station()
	if key == KEY_E or key == KEY_SHIFT:
		_on_shift(1)
	elif key == KEY_Q or key == KEY_CTRL:
		_on_shift(-1)
	elif key == KEY_T:
		_toggle_gear_mode()
	if not GameConfig.DEBUG_KEYS:
		return
	match key:
		KEY_N: _on_debug_action("night")
		KEY_V: _on_debug_action("vehicle")
		KEY_B: _on_debug_action("driver")
		KEY_BACKSPACE: if vehicle: vehicle.request_reset()
		KEY_R: touch.reverse_on = not touch.reverse_on


func _physics_process(delta: float) -> void:
	if vehicle == null or not ready_to_drive:
		return
	var di := vehicle.controls
	touch.apply_to(di)
	di.steer = clampf(di.steer * float(SaveData.setting("steer_sens")), -1.0, 1.0)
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
	di.auto_gear = touch.auto_on
	hud.auto_gear = vehicle.auto_gear
	hud.gear_label = str(maxi(vehicle.gear, 1))
	hud.rpm = vehicle.rpm_norm
	hud.over_rev = vehicle.over_rev
	touch.shift_hint = vehicle.over_rev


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
