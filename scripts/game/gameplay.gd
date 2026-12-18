class_name Gameplay
extends Node
## Stage 4 game loop:  FUEL (burns with distance, refill at gas stations, tow when stranded), MONEY (EGP) and
## PASSENGERS (a waiting passenger shows as a yellow beacon -> stop next to him -> drive to the green beacon ->
## fare + tip, time limit, damage penalty).  Numbers live in GameConfig.  Driver "tips" / "extra_time" and the vehicle's
## tank / full_cost come from the original game's data (VehicleDefs).

enum { WAIT_PICKUP, ONBOARD, COOLDOWN }

var city: CityGenerator
var cam: Camera3D
var vehicle_getter: Callable
var hud: Hud

var money := GameConfig.START_MONEY
var fuel := 8.0
var tank := 8.0
var price_per_l := 11.25
var stations: Array = []
var state := COOLDOWN
var trips_done := 0
var earned_total := 0.0
var pickup_pos := Vector3.ZERO
var dest_pos := Vector3.ZERO
var trip_dist := 0.0
var allowed := 60.0
var time_left := 60.0
var ride_hits := 0
var last_result := ""

var _cd := 1.5
var _hold := 0.0
var _empty_t := 0.0
var _model_id := ""
var _veh: ArcadeVehicle
var _beacon: MeshInstance3D
var _beacon_mat: StandardMaterial3D
var _figure: MeshInstance3D
var _blocks: Array[Vector3] = []
var _bd: Array[int] = []                 # district index of every block
var _bh: Array[float] = []               # platform half size of every block
var districts: Array = []
var dest_name := ""
var intercity := false
var pickup_district := 0
var dest_district := 0
var _sfx := {}
var _refuelling := false
var _refuel_l := 0.0
var _refuel_cost := 0.0
var _tick_sec := -1
var _t := 0.0


func setup(city_node: CityGenerator, camera: Camera3D, getter: Callable, hud_node: Hud, world_parent: Node3D) -> void:
	city = city_node
	cam = camera
	vehicle_getter = getter
	hud = hud_node
	stations = GasStation.build(city, world_parent)
	stations.append_array(city.extra_stations)
	districts = city.districts
	for di in districts.size():
		for b in districts[di]["blocks"]:
			_blocks.append(b)
			_bd.append(di)
			_bh.append(float(districts[di]["half"]))
	# beacon (a tall translucent light column) + the waiting passenger
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beacon_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beacon_mat.albedo_color = Color(1.0, 0.85, 0.2, 0.28)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.1
	cyl.bottom_radius = 1.1
	cyl.height = 70.0
	cyl.radial_segments = 12
	cyl.rings = 1
	cyl.material = _beacon_mat
	_beacon = MeshInstance3D.new()
	_beacon.mesh = cyl
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.visible = false
	world_parent.add_child(_beacon)
	_figure = MeshInstance3D.new()
	_figure.visible = false
	world_parent.add_child(_figure)
	for nm in ["pickup", "cash", "tick", "gameover", "click"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/audio/%s.wav" % nm)
		p.volume_db = -4.0
		add_child(p)
		_sfx[nm] = p


func _player() -> ArcadeVehicle:
	var v: Variant = vehicle_getter.call() if vehicle_getter.is_valid() else null
	if v != null and is_instance_valid(v):
		return v as ArcadeVehicle
	return null


func _sync_vehicle(v: ArcadeVehicle) -> void:
	if v != _veh:
		_veh = v
		v.impact.connect(_on_impact)
	var id: String = v.model["glb"]
	if id != _model_id:
		var first := _model_id == ""
		_model_id = id
		tank = float(v.model["tank"])
		price_per_l = float(v.model["full_cost"]) / maxf(tank, 1.0)
		fuel = tank if first else minf(fuel, tank)


func _on_impact(strength: float) -> void:
	if state == ONBOARD and strength >= 3.0:
		ride_hits += 1


## Called by Main after the start menu: money and the fuel of the chosen vehicle come from the save.
func load_state(new_money: float, new_fuel: float) -> void:
	money = new_money
	var v := _player()
	if v:
		_sync_vehicle(v)
	fuel = clampf(new_fuel, 0.0, tank)
	_empty_t = 0.0


func fuel_frac() -> float:
	return clampf(fuel / maxf(tank, 0.01), 0.0, 1.0)


func _physics_process(dt: float) -> void:
	var v := _player()
	if v == null:
		return
	_sync_vehicle(v)
	_t += dt
	var pos := v.global_position
	var spd := v.linear_velocity.length()
	_update_fuel(v, dt, spd)
	_update_stations(v, dt, spd, pos)
	if GameConfig.PASSENGERS_ON:
		_update_passenger(v, dt, spd, pos)
	_update_hud(pos)


# ---- fuel ------------------------------------------------------------------------------------------------
func _update_fuel(v: ArcadeVehicle, dt: float, spd: float) -> void:
	if bool(SaveData.setting("infinite_fuel")):
		fuel = tank
	if fuel > 0.0:
		var l_per_km := GameConfig.FUEL_L_PER_KM * sqrt(tank / 8.0)
		var burn := GameConfig.FUEL_IDLE_L_PER_S * dt + l_per_km / 1000.0 * spd * dt * (0.7 + 0.6 * v.throttle_eff)
		fuel = maxf(fuel - burn, 0.0)
		_empty_t = 0.0
		if fuel <= 0.0:
			toast("Out of fuel!", Color(1, 0.4, 0.3))
			_play("gameover")
	else:
		v.controls.throttle = 0.0                      # the engine is dead
		if spd < 0.6:
			_empty_t += dt
			if _empty_t > 5.0:
				_tow(v)
		else:
			_empty_t = 0.0


func _update_stations(v: ArcadeVehicle, dt: float, spd: float, pos: Vector3) -> void:
	var inside := false
	for st in stations:
		if (st["zone"] as Rect2).has_point(Vector2(pos.x, pos.z)):
			inside = true
	if inside and spd < 2.5 and fuel < tank - 0.02 and money > 0.0:
		var l := minf(GameConfig.REFUEL_L_PER_S * dt, tank - fuel)
		l = minf(l, money / price_per_l)
		if l > 0.0:
			fuel += l
			money -= l * price_per_l
			_refuel_l += l
			_refuel_cost += l * price_per_l
			_refuelling = true
			return
	if _refuelling:
		_refuelling = false
		if _refuel_l > 0.05:
			toast("Refuelled %.1f L   -%d EGP" % [_refuel_l, int(round(_refuel_cost))], Color(0.6, 0.9, 1.0))
			_play("cash")
		_refuel_l = 0.0
		_refuel_cost = 0.0


func nearest_station(pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var bd := 1e9
	for st in stations:
		var d := Vector2(pos.x - (st["pos"] as Vector3).x, pos.z - (st["pos"] as Vector3).z).length()
		if d < bd:
			bd = d
			best = st
	return best


func _tow(v: ArcadeVehicle) -> void:
	var st := nearest_station(v.global_position)
	if st.is_empty():
		return
	var cost := minf(money, GameConfig.TOW_COST)
	money -= cost
	fuel = minf(2.0, tank)
	_empty_t = 0.0
	if state == ONBOARD:                              # the passenger gives up
		_end_ride_cancel()
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO
	v.global_transform = Transform3D(Basis(Vector3.UP, st["tow_yaw"]), st["tow_pos"])
	v.visual.global_transform = v.global_transform
	toast("Towed to the gas station   -%d EGP" % int(cost), Color(1.0, 0.8, 0.3))
	_play("click")


# ---- passengers ------------------------------------------------------------------------------------------
## A point on the pavement of block `bi` (a random side, away from the corners).
func _spot_on(bi: int) -> Vector3:
	var bc := _blocks[bi]
	var h := _bh[bi] - 0.55
	var span := _bh[bi] - 18.0
	var side := randi() % 4
	var t := randf_range(-span, span)
	var p: Vector3
	match side:
		0: p = bc + Vector3(t, 0, -h)
		1: p = bc + Vector3(t, 0, h)
		2: p = bc + Vector3(-h, 0, t)
		_: p = bc + Vector3(h, 0, t)
	p.y = GameConfig.CURB_H
	return p


## Random pavement spot between dmin and dmax from `from`.  `only` = restrict to one district (-1 = any); `except` = exclude one.
## If nothing fits the distance window, the closest suitable block wins (so a passenger always exists, even out on the highway).
func _sidewalk_spot(from: Vector3, dmin: float, dmax: float, only: int = -1, except: int = -1) -> Array:
	var ok: Array[int] = []
	for bi in _blocks.size():
		if (only >= 0 and _bd[bi] != only) or (except >= 0 and _bd[bi] == except):
			continue
		ok.append(bi)
	if ok.is_empty():
		ok.append(0)
	for attempt in 80:
		var bi: int = ok[randi() % ok.size()]
		var p := _spot_on(bi)
		var d := Vector2(p.x - from.x, p.z - from.z).length()
		if d >= dmin and d <= dmax:
			return [p, bi]
	var best: int = ok[0]
	var bd := 1e12
	for bi in ok:
		var d := Vector2(_blocks[bi].x - from.x, _blocks[bi].z - from.z).length()
		if d < bd and d > dmin * 0.5:
			bd = d
			best = bi
	return [_spot_on(best), best]


func _spawn_passenger(v: ArcadeVehicle) -> void:
	var sp := _sidewalk_spot(v.global_position, 90.0, 300.0)
	pickup_pos = sp[0]
	pickup_district = _bd[int(sp[1])]
	state = WAIT_PICKUP
	_hold = 0.0
	# the waiting figure faces the road
	var kind := randi() % 3
	_figure.mesh = PedestrianMeshes.build(kind, PedestrianMeshes.SKIN[randi() % PedestrianMeshes.SKIN.size()])
	var bc := _blocks[int(sp[1])]
	var out := (pickup_pos - bc)
	out.y = 0.0
	var yaw := atan2(-out.x, -out.z)
	_figure.global_transform = Transform3D(Basis(Vector3.UP, yaw), pickup_pos)
	_figure.visible = true
	_show_beacon(pickup_pos, Color(1.0, 0.85, 0.2, 0.28))
	toast("A passenger is waiting in %s  |  %s" % [districts[pickup_district]["name"], districts[pickup_district]["ar"]], Color(1.0, 0.9, 0.4))


func _show_beacon(p: Vector3, col: Color) -> void:
	_beacon_mat.albedo_color = col
	_beacon.global_position = Vector3(p.x, 35.0, p.z)
	_beacon.visible = true


func _update_passenger(v: ArcadeVehicle, dt: float, spd: float, pos: Vector3) -> void:
	match state:
		COOLDOWN:
			_cd -= dt
			if _cd <= 0.0:
				_spawn_passenger(v)
		WAIT_PICKUP:
			var d := Vector2(pos.x - pickup_pos.x, pos.z - pickup_pos.z).length()
			if d < 8.5 and spd < 3.0:
				_hold += dt
				if _hold > 0.5:
					_pickup(v)
			else:
				_hold = 0.0
		ONBOARD:
			time_left -= dt
			var sec := int(ceil(time_left))
			if time_left > 0.0 and time_left < 10.0 and sec != _tick_sec:
				_tick_sec = sec
				_play("tick")
			var d := Vector2(pos.x - dest_pos.x, pos.z - dest_pos.z).length()
			if d < 10.0 and spd < 3.5:
				_hold += dt
				if _hold > 0.5:
					_dropoff(v)
			else:
				_hold = 0.0
	_beacon_mat.albedo_color.a = 0.22 + 0.08 * sin(_t * 3.0)


func _pickup(v: ArcadeVehicle) -> void:
	intercity = districts.size() > 1 and randf() < 0.45
	var sp: Array
	if intercity:
		# another city: the nearer ones are more likely
		var wts: Array[float] = []
		var total := 0.0
		for di in districts.size():
			var w := 0.0
			if di != pickup_district:
				var c: Vector3 = (districts[di]["blocks"] as Array)[0]
				w = 1.0 / (1.0 + Vector2(c.x - pickup_pos.x, c.z - pickup_pos.z).length() / 900.0)
			wts.append(w)
			total += w
		var pick := randf() * total
		var tgt := 0
		for di in wts.size():
			pick -= wts[di]
			if pick <= 0.0 and wts[di] > 0.0:
				tgt = di
				break
		sp = _sidewalk_spot(pickup_pos, 0.0, 1.0e9, tgt)
	else:
		sp = _sidewalk_spot(pickup_pos, 180.0, 520.0, pickup_district)
	dest_pos = sp[0]
	dest_district = _bd[int(sp[1])]
	intercity = dest_district != pickup_district
	var d2 := Vector2(dest_pos.x - pickup_pos.x, dest_pos.z - pickup_pos.z)
	trip_dist = (absf(d2.x) + absf(d2.y)) * 0.95 if intercity else d2.length()
	dest_name = String(districts[dest_district]["name"])
	var extra: float = float(v.driver["extra_time"])
	var speed_allow := GameConfig.TRIP_SPEED_ALLOWANCE + (1.2 if intercity else 0.0)
	allowed = trip_dist / speed_allow + GameConfig.TRIP_EXTRA_SECONDS + extra + (20.0 if intercity else 0.0)
	time_left = allowed
	ride_hits = 0
	_hold = 0.0
	_tick_sec = -1
	state = ONBOARD
	_figure.visible = false
	_show_beacon(dest_pos, Color(0.3, 1.0, 0.45, 0.28))
	_play("pickup")
	if intercity:
		toast("Long trip to %s  |  %s   ~%d EGP" % [dest_name, districts[dest_district]["ar"], int(round(fare_estimate()))], Color(0.7, 1.0, 0.7))
	else:
		toast("Passenger on board - take him to the green marker", Color(0.7, 1.0, 0.7))


func fare_estimate() -> float:
	return GameConfig.FARE_BASE + GameConfig.FARE_PER_M * trip_dist * (1.35 if intercity else 1.0)


func _dropoff(v: ArcadeVehicle) -> void:
	var base := fare_estimate()
	var fare := base
	var tip := 0.0
	var ratio := clampf(time_left / maxf(allowed, 1.0), -1.0, 1.0)
	if time_left >= 0.0:
		tip = base * GameConfig.TIP_MAX_SHARE * float(v.driver["tips"]) * ratio
	else:
		fare = base * clampf(1.0 + ratio, 0.4, 1.0)                       # late: up to 60 % off
	fare = maxf(fare - GameConfig.CRASH_PENALTY * ride_hits, base * 0.4)
	var total := float(int(round(fare + tip)))
	money += total
	earned_total += total
	trips_done += 1
	last_result = "Fare %d EGP%s" % [int(round(fare)), ("  +%d tip" % int(round(tip))) if tip >= 0.5 else ""]
	toast(last_result, Color(0.6, 1.0, 0.6))
	_play("cash")
	state = COOLDOWN
	_cd = 3.0
	_beacon.visible = false


func _end_ride_cancel() -> void:
	state = COOLDOWN
	_cd = 4.0
	_beacon.visible = false
	_figure.visible = false


# ---- HUD ---------------------------------------------------------------------------------------------------
func toast(text: String, col: Color) -> void:
	if hud:
		hud.toast(text, col)


func _play(nm: String) -> void:
	if _sfx.has(nm):
		(_sfx[nm] as AudioStreamPlayer).play()


func target_position(pos: Vector3) -> Variant:
	if fuel_frac() < 0.15 or (fuel <= 0.0):
		var st := nearest_station(pos)
		if not st.is_empty():
			return st["pos"]
	match state:
		WAIT_PICKUP: return pickup_pos
		ONBOARD: return dest_pos
	return null


func _update_hud(pos: Vector3) -> void:
	if hud == null:
		return
	hud.money = money
	hud.fuel_frac = fuel_frac()
	hud.fuel_text = "%.1f / %.0f L" % [fuel, tank]
	hud.refuelling = _refuelling
	var tgt: Variant = target_position(pos)
	if tgt != null and cam != null:
		var t: Vector3 = tgt
		var fwd := -cam.global_transform.basis.z
		fwd.y = 0.0
		var dv := t - cam.global_position
		dv.y = 0.0
		if fwd.length() > 0.01 and dv.length() > 0.01:
			hud.arrow_angle = -fwd.normalized().signed_angle_to(dv.normalized(), Vector3.UP)
		hud.arrow_dist = Vector2(pos.x - t.x, pos.z - t.z).length()
		hud.arrow_on = true
		var low := fuel_frac() < 0.15
		hud.arrow_color = Color(0.4, 0.8, 1.0) if low else (Color(1.0, 0.85, 0.2) if state == WAIT_PICKUP else Color(0.4, 1.0, 0.5))
	else:
		hud.arrow_on = false
	match state:
		WAIT_PICKUP:
			hud.mission_title = "Passenger waiting"
			hud.mission_sub = "Stop next to him"
		ONBOARD:
			var tl := maxf(time_left, 0.0)
			hud.mission_title = ("To %s   ~%d EGP" % [dest_name, int(round(fare_estimate()))]) if intercity else ("Drop-off   ~%d EGP" % int(round(fare_estimate())))
			hud.mission_sub = "%d:%02d%s" % [int(tl) / 60, int(tl) % 60, "  LATE" if time_left < 0.0 else ""]
			hud.mission_late = time_left < 0.0
		_:
			hud.mission_title = ""
			hud.mission_sub = ""
