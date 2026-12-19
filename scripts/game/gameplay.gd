class_name Gameplay
extends Node
## Stage 4 game loop:  FUEL (burns with distance, refill at gas stations, tow when stranded), MONEY (EGP) and
## PASSENGERS (a waiting passenger shows as a yellow beacon -> stop next to him -> drive to the green beacon ->
## fare + tip, time limit, damage penalty).  Numbers live in GameConfig.  Driver "tips" / "extra_time" and the vehicle's
## tank / full_cost come from the original game's data (VehicleDefs).

enum { WAIT_PICKUP, ONBOARD, COOLDOWN, REQUESTED }
enum { T_IDLE, T_SELECT, T_BOARD, T_ROUTE }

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
var _figs: Array[MeshInstance3D] = []   # the waiting group (up to 4 people)
var role := "other"                      # see ServiceDefs
var cap := 1                             # seats
var party := 1                           # size of the current group
var quoted_fare := -1.0                  # ride-hailing: price agreed with the rider
var rider_name := ""
var rider_name_ar := ""
var rider_rating := 5.0
var driver_rating := 4.8
var rides_rated := 0
var outside_trip := false
var card: ServiceCard
var transit: Transit
var _req := {}
var t_state := T_IDLE
var t_term := 0
var t_targets: Array = []
var t_target_i := 0
var t_line := {}
var t_onboard := 0
var t_revenue := 0.0
var t_price := 4.0
var t_acc := 0.0
var t_wait := 0.0
var t_dwell := 0.0
var t_full_t := 0.0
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
	for i in 4:
		var fg := MeshInstance3D.new()
		fg.visible = false
		world_parent.add_child(fg)
		_figs.append(fg)
	card = ServiceCard.new()
	hud_node.add_child(card)
	card.picked.connect(_on_card)
	transit = Transit.new()
	world_parent.add_child(transit)
	transit.build(districts, _blocks, _bd, _bh)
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
		var mid := String(v.model["id"])
		role = ServiceDefs.role_of(mid)
		cap = ServiceDefs.seats_of(mid)
		if not first:
			_reset_service()
			toast("%s  •  %d seats  |  %s" % [ServiceDefs.ROLE_EN[role], cap, ServiceDefs.ROLE_AR[role]], Color(0.8, 0.95, 1.0))
		tank = float(v.model["tank"])
		price_per_l = float(v.model["full_cost"]) / maxf(tank, 1.0)
		fuel = tank if first else minf(fuel, tank)


func _on_impact(strength: float) -> void:
	if (state == ONBOARD or t_state == T_ROUTE) and strength >= 3.0:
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
	if t_state != T_IDLE:
		_transit_cancel("Line cancelled  |  الخط اتلغى")
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO
	v.global_transform = Transform3D(Basis(Vector3.UP, st["tow_yaw"]), st["tow_pos"])
	v.visual.global_transform = v.global_transform
	toast("Towed to the gas station   -%d EGP" % int(cost), Color(1.0, 0.8, 0.3))
	_play("click")


# ---- passengers --------------------------------------------------------------------------------------------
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


## A point on the road just outside a city, on the right-hand lane (tuk-tuk "out of town" trips).
func _outskirt_spot(di: int) -> Variant:
	var outs: Array = districts[di].get("outs", [])
	if outs.is_empty():
		return null
	var o: Dictionary = outs[randi() % outs.size()]
	var dir: Vector3 = o["dir"]
	var right := dir.cross(Vector3.UP)
	var p: Vector3 = (o["pos"] as Vector3) + dir * randf_range(140.0, 340.0) + right * 6.5
	p.y = 0.4
	return p


## Show `n` waiting people (a little group) at the kerb point p, facing the road.
func _show_party(p: Vector3, face_out: Vector3, n: int) -> void:
	var yaw := atan2(-face_out.x, -face_out.z)
	var side := face_out.cross(Vector3.UP).normalized()
	for i in _figs.size():
		var f := _figs[i]
		if i < n:
			f.mesh = PedestrianMeshes.build(randi() % 3, PedestrianMeshes.SKIN[randi() % PedestrianMeshes.SKIN.size()])
			var off := (i - (n - 1) * 0.5) * 0.85
			f.global_transform = Transform3D(Basis(Vector3.UP, yaw + randf_range(-0.25, 0.25)), p + side * off)
			f.visible = true
		else:
			f.visible = false


func _hide_party() -> void:
	for f in _figs:
		f.visible = false


func _spawn_passenger(v: ArcadeVehicle) -> void:
	var sp := _sidewalk_spot(v.global_position, 90.0, 300.0)
	_set_pickup(sp)
	party = ServiceDefs.party(role, cap)
	quoted_fare = -1.0
	rider_name = ""
	state = WAIT_PICKUP
	_hold = 0.0
	_show_waiting(int(sp[1]))
	var who := "A passenger is" if party == 1 else "A group of %d is" % party
	toast("%s waiting in %s  |  %s" % [who, districts[pickup_district]["name"], districts[pickup_district]["ar"]], Color(1.0, 0.9, 0.4))


func _set_pickup(sp: Array) -> void:
	pickup_pos = sp[0]
	pickup_district = _bd[int(sp[1])]


func _show_waiting(block_i: int) -> void:
	var out := (pickup_pos - _blocks[block_i])
	out.y = 0.0
	_show_party(pickup_pos, out.normalized(), party)
	_show_beacon(pickup_pos, Color(1.0, 0.85, 0.2, 0.28))


func _show_beacon(p: Vector3, col: Color) -> void:
	_beacon_mat.albedo_color = col
	_beacon.global_position = Vector3(p.x, 35.0, p.z)
	_beacon.visible = true


func _update_passenger(v: ArcadeVehicle, dt: float, spd: float, pos: Vector3) -> void:
	if ServiceDefs.is_transit(role):
		_update_transit(v, dt, spd, pos)
		_beacon_mat.albedo_color.a = 0.22 + 0.08 * sin(_t * 3.0)
		return
	match state:
		COOLDOWN:
			_cd -= dt
			if _cd <= 0.0:
				if role == "hail":
					_make_request(v)
				else:
					_spawn_passenger(v)
		REQUESTED:
			pass                                           # waiting for the card (accept / counter / decline / timeout)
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


## Where is this passenger going?  Fills dest_pos / dest_district / intercity / outside_trip / trip_dist / dest_name.
func _choose_destination() -> void:
	outside_trip = false
	intercity = districts.size() > 1 and randf() < ServiceDefs.intercity_chance(role)
	var sp: Array = []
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
	elif randf() < ServiceDefs.outskirts_chance(role) and _outskirt_spot(pickup_district) != null:
		outside_trip = true
		dest_pos = _outskirt_spot(pickup_district)
		dest_district = pickup_district
		trip_dist = Vector2(dest_pos.x - pickup_pos.x, dest_pos.z - pickup_pos.z).length()
		dest_name = "Out of town | خارج المدينة"
		return
	else:
		sp = _sidewalk_spot(pickup_pos, 180.0, 520.0, pickup_district)
	dest_pos = sp[0]
	dest_district = _bd[int(sp[1])]
	intercity = dest_district != pickup_district
	var d2 := Vector2(dest_pos.x - pickup_pos.x, dest_pos.z - pickup_pos.z)
	trip_dist = (absf(d2.x) + absf(d2.y)) * 0.95 if intercity else d2.length()
	dest_name = String(districts[dest_district]["name"])


func _begin_ride(v: ArcadeVehicle) -> void:
	var extra: float = float(v.driver["extra_time"])
	var speed_allow := GameConfig.TRIP_SPEED_ALLOWANCE + (1.2 if intercity else 0.0)
	allowed = trip_dist / speed_allow + GameConfig.TRIP_EXTRA_SECONDS + extra + (20.0 if intercity else 0.0)
	time_left = allowed
	ride_hits = 0
	_hold = 0.0
	_tick_sec = -1
	state = ONBOARD
	_hide_party()
	_show_beacon(dest_pos, Color(0.3, 1.0, 0.45, 0.28))
	_play("pickup")
	var who := "" if party == 1 else "  (%d pax)" % party
	if intercity:
		toast("Long trip to %s  |  %s   ~%d EGP%s" % [dest_name, districts[dest_district]["ar"], int(round(fare_estimate())), who], Color(0.7, 1.0, 0.7))
	elif outside_trip:
		toast("Out-of-town trip   ~%d EGP%s  |  مشوار برّه المدينة" % [int(round(fare_estimate())), who], Color(0.7, 1.0, 0.7))
	else:
		toast("%s on board - take %s to the green marker" % ["Passenger" if party == 1 else "%d passengers" % party, "him" if party == 1 else "them"], Color(0.7, 1.0, 0.7))


func _pickup(v: ArcadeVehicle) -> void:
	if quoted_fare <= 0.0:
		_choose_destination()                                # (ride-hailing already knows where the rider wants to go)
	_begin_ride(v)


func fare_estimate() -> float:
	if quoted_fare > 0.0:
		return quoted_fare
	var base := GameConfig.FARE_BASE + GameConfig.FARE_PER_M * trip_dist * (1.35 if intercity else (1.2 if outside_trip else 1.0))
	return base * (1.0 + 0.30 * float(party - 1))


func _dropoff(v: ArcadeVehicle) -> void:
	var base := fare_estimate()
	var fare := base
	var tip := 0.0
	var ratio := clampf(time_left / maxf(allowed, 1.0), -1.0, 1.0)
	var stars := 5.0
	if time_left >= 0.0:
		tip = base * GameConfig.TIP_MAX_SHARE * float(v.driver["tips"]) * ratio
	else:
		fare = base * clampf(1.0 + ratio, 0.4, 1.0)                       # late: up to 60 % off
		stars -= 1.5
	fare = maxf(fare - GameConfig.CRASH_PENALTY * ride_hits, base * 0.4)
	stars = clampf(stars - 0.5 * float(ride_hits), 1.0, 5.0)
	if role == "hail":
		tip *= stars / 5.0
		_rate_driver(stars)
	var total := float(int(round(fare + tip)))
	money += total
	earned_total += total
	trips_done += 1
	last_result = "Fare %d EGP%s" % [int(round(fare)), ("  +%d tip" % int(round(tip))) if tip >= 0.5 else ""]
	if role == "hail":
		last_result += "   %s rated you %s" % [rider_name, _stars_text(stars)]
	toast(last_result, Color(0.6, 1.0, 0.6))
	_play("cash")
	state = COOLDOWN
	_cd = 3.0
	quoted_fare = -1.0
	_beacon.visible = false


func _stars_text(s: float) -> String:
	var n := int(round(s))
	return "★".repeat(n) + "☆".repeat(5 - n)


func _rate_driver(stars: float) -> void:
	rides_rated += 1
	var w := minf(float(rides_rated), 12.0)
	driver_rating = (driver_rating * (w - 1.0) + stars) / w if rides_rated > 1 else (driver_rating + stars) * 0.5


func _end_ride_cancel() -> void:
	state = COOLDOWN
	_cd = 4.0
	quoted_fare = -1.0
	_beacon.visible = false
	_hide_party()


# ---- ride-hailing (private cars) ---------------------------------------------------------------------------------
## A request arrives: price, rider, distance.  Accept, counter-offer (inDrive style) or decline.
func _make_request(v: ArcadeVehicle) -> void:
	var sp := _sidewalk_spot(v.global_position, 120.0, 380.0)
	_set_pickup(sp)
	party = ServiceDefs.party(role, cap)
	_choose_destination()
	var ri := randi() % ServiceDefs.RIDER_NAMES.size()
	rider_name = ServiceDefs.RIDER_NAMES[ri]
	rider_name_ar = ServiceDefs.RIDER_NAMES_AR[ri]
	rider_rating = snappedf(randf_range(4.2, 5.0), 0.1)
	var saved := quoted_fare
	quoted_fare = -1.0
	var fair := fare_estimate()
	var surge := 1.0 if randf() > 0.3 else snappedf(randf_range(1.2, 1.8), 0.1)
	var offer := float(int(round(fair * surge * randf_range(0.84, 0.97))))
	_req = {"fair": fair * surge, "offer": offer, "surge": surge, "block": int(sp[1])}
	quoted_fare = saved
	var pick_d := Vector2(pickup_pos.x - v.global_position.x, pickup_pos.z - v.global_position.z).length()
	var dest_txt := ("%s | %s" % [dest_name, districts[dest_district]["ar"]]) if intercity else (dest_name if outside_trip else "%.0f m" % trip_dist)
	var sub := "%s | %s   ★%.1f   •   %d pax\nPickup %d m   •   %s%s" % [rider_name, rider_name_ar, rider_rating, party, int(pick_d), ("To " + dest_txt) if (intercity or outside_trip) else ("Trip " + dest_txt), ("\nSurge x%.1f | زحمة" % surge) if surge > 1.01 else ""]
	var items := [
		{"id": "accept", "text": "Accept  %d EGP  |  اقبل" % int(offer), "kind": "ok"},
		{"id": "c15", "text": "Counter  %d EGP  (+15%%)  |  عرض مقابل" % int(round(offer * 1.15)), "kind": "gold"},
		{"id": "c30", "text": "Counter  %d EGP  (+30%%)" % int(round(offer * 1.30)), "kind": "gold"},
		{"id": "decline", "text": "Decline  |  ارفض", "kind": "bad"},
	]
	state = REQUESTED
	card.show_card("%s  |  %s" % [GameConfig.HAIL_APP_NAME, GameConfig.HAIL_APP_NAME_AR], sub, items, 15.0)
	_play("pickup")


func _on_card(id: String) -> void:
	if state == REQUESTED:
		_answer_request(id)
		return
	if t_state == T_SELECT:
		_transit_selected(id)
		return
	if t_state == T_BOARD:
		if id == "depart":
			_depart()
		elif id == "cancel":
			_transit_cancel("Cancelled | اتلغى")
		return


func _answer_request(id: String) -> void:
	var offer: float = _req["offer"]
	match id:
		"accept":
			_accept_request(offer)
		"c15", "c30":
			var ratio := 1.15 if id == "c15" else 1.30
			var p := clampf(0.72 - (ratio - 1.15) * 2.13, 0.05, 0.95)
			if float(_req["surge"]) > 1.01:
				p += 0.1                                    # busy time: riders pay more easily
			if randf() < p:
				toast("%s accepted your price  |  وافق" % rider_name, Color(0.6, 1.0, 0.6))
				_accept_request(float(int(round(offer * ratio))))
			else:
				toast("%s declined your price  |  رفض السعر" % rider_name, Color(1.0, 0.6, 0.4))
				state = COOLDOWN
				_cd = 3.0
		"timeout":
			toast("Request expired  |  الطلب انتهى", Color(1.0, 0.7, 0.4))
			state = COOLDOWN
			_cd = 3.0
		_:
			state = COOLDOWN
			_cd = 2.5


func _accept_request(price: float) -> void:
	quoted_fare = price
	state = WAIT_PICKUP
	_hold = 0.0
	_show_waiting(int(_req["block"]))
	toast("Pick up %s  |  %s   %d EGP" % [rider_name, rider_name_ar, int(price)], Color(1.0, 0.9, 0.4))


# ---- bus / microbus lines ------------------------------------------------------------------------------------------
## Go to a terminal -> pick a line (city line with stops, or a line to another city) -> passengers board (one ticket each)
## -> drive the stops -> everybody gets off at the end.  Seats: microbus 14, bus 40.
func _update_transit(v: ArcadeVehicle, dt: float, spd: float, pos: Vector3) -> void:
	if transit == null or transit.terminals.is_empty():
		return
	match t_state:
		T_IDLE:
			var ti := transit.nearest_terminal(pos)
			var tp: Vector3 = transit.terminals[ti]["pos"]
			var d := Vector2(pos.x - tp.x, pos.z - tp.z).length()
			if d < 14.0 and spd < 3.0:
				_hold += dt
				if _hold > 0.6:
					_hold = 0.0
					_open_lines(ti)
			else:
				_hold = 0.0
		T_SELECT:
			var tp2: Vector3 = transit.terminals[t_term]["pos"]
			if Vector2(pos.x - tp2.x, pos.z - tp2.z).length() > 35.0:
				card.hide_card()
				t_state = T_IDLE
		T_BOARD:
			var term: Dictionary = transit.terminals[t_term]
			var tp3: Vector3 = term["pos"]
			var far := Vector2(pos.x - tp3.x, pos.z - tp3.z).length() > 40.0
			t_wait += dt
			var rate := 7.0 if role == "bus" else 3.0
			t_acc += rate * dt
			while t_acc >= 1.0 and t_onboard < cap and int(term["waiting"]) > 0:
				t_acc -= 1.0
				transit.take(term, 1)
				t_onboard += 1
				t_revenue += t_price
				money += t_price
				earned_total += t_price
				if t_onboard % 3 == 1:
					_play("click")
			card.set_sub("%d / %d   •   +%d EGP   |   %d منتظر" % [t_onboard, cap, int(t_revenue), int(term["waiting"])])
			var full := t_onboard >= cap
			var empty := int(term["waiting"]) <= 0
			if full or (empty and t_onboard > 0 and t_wait > 3.0):
				t_full_t += dt
				if t_full_t > (1.2 if full else 3.0):
					_depart()
			elif t_onboard == 0 and t_wait > 9.0:
				_transit_cancel("Nobody wants this line right now  |  مفيش ركاب")
			if far and t_state == T_BOARD:
				_depart()
		T_ROUTE:
			time_left -= dt
			var sec := int(ceil(time_left))
			if time_left > 0.0 and time_left < 10.0 and sec != _tick_sec:
				_tick_sec = sec
				_play("tick")
			var tgt: Dictionary = _t_target()
			var tpz: Vector3 = tgt["pos"]
			var dd := Vector2(pos.x - tpz.x, pos.z - tpz.z).length()
			if dd < 15.0 and spd < 3.5:
				t_dwell += dt
				if t_dwell > 1.6:
					t_dwell = 0.0
					_arrive_at_target(v)
			else:
				t_dwell = 0.0


func _t_target() -> Dictionary:
	var tg: Dictionary = t_targets[t_target_i]
	return transit.terminals[int(tg["idx"])] if tg["kind"] == "terminal" else transit.stops[int(tg["idx"])]


func _open_lines(ti: int) -> void:
	t_term = ti
	var di := int(transit.terminals[ti]["district"])
	var tp: Vector3 = transit.terminals[ti]["pos"]
	var items: Array = []
	var loop_n := mini(3, _count_stops(di))
	if loop_n > 0:
		items.append({"id": "loop", "text": "City line  •  %d stops  •  %d EGP  |  خط المدينة" % [loop_n, int(ServiceDefs.ticket_city(role))], "kind": "ok"})
	var others: Array = []
	for oi in districts.size():
		if oi == di or transit.nearest_terminal(tp, oi) < 0:
			continue
		var c: Vector3 = (districts[oi]["blocks"] as Array)[0]
		others.append([Vector2(c.x - tp.x, c.z - tp.z).length(), oi])
	others.sort_custom(func(a, b): return a[0] < b[0])
	for k in mini(3, others.size()):
		var oi: int = others[k][1]
		var dm: float = others[k][0]
		items.append({"id": "inter:%d" % oi, "text": "To %s | %s  •  %.1f km  •  %d EGP" % [districts[oi]["name"], districts[oi]["ar"], dm / 1000.0, int(ServiceDefs.ticket_inter(role, dm))], "kind": "gold"})
	items.append({"id": "cancel", "text": "Cancel  |  إلغاء", "kind": "bad"})
	var term: Dictionary = transit.terminals[ti]
	card.show_card("%s  |  %s" % [term["name_en"], term["name_ar"]], "%s   •   %d %s   •   %d waiting | منتظر" % [ServiceDefs.ROLE_EN[role], cap, "seats | كرسي", int(term["waiting"])], items)
	t_state = T_SELECT


func _count_stops(di: int) -> int:
	var n := 0
	for s in transit.stops:
		if int(s["district"]) == di:
			n += 1
	return n


func _transit_selected(id: String) -> void:
	if id == "cancel" or id == "timeout":
		t_state = T_IDLE
		_hold = -3.0
		return
	var di := int(transit.terminals[t_term]["district"])
	var tp: Vector3 = transit.terminals[t_term]["pos"]
	t_targets = []
	t_line = {}
	if id == "loop":
		var stops_i: Array = transit.pick_loop(di, tp, 3)
		for si in stops_i:
			t_targets.append({"kind": "stop", "idx": si})
		t_targets.append({"kind": "terminal", "idx": t_term})
		t_price = ServiceDefs.ticket_city(role)
		t_line = {"name": "City line | خط المدينة", "inter": false}
	else:
		var oi := int(id.get_slice(":", 1))
		var dti := transit.nearest_terminal(tp, oi)
		t_targets.append({"kind": "terminal", "idx": dti})
		var dp: Vector3 = transit.terminals[dti]["pos"]
		var dm := (absf(dp.x - tp.x) + absf(dp.z - tp.z))
		t_price = ServiceDefs.ticket_inter(role, dm)
		t_line = {"name": "%s | %s" % [districts[oi]["name"], districts[oi]["ar"]], "inter": true}
	t_onboard = 0
	t_revenue = 0.0
	t_acc = 0.0
	t_wait = 0.0
	t_full_t = 0.0
	t_state = T_BOARD
	var items := [{"id": "depart", "text": "Depart now  |  انطلق", "kind": "ok"}, {"id": "cancel", "text": "Cancel  |  إلغاء", "kind": "bad"}]
	card.show_card("Boarding  |  بيحمّل  -  %s" % t_line["name"], "0 / %d" % cap, items)


func _depart() -> void:
	card.hide_card()
	if t_onboard <= 0:
		_transit_cancel("Nobody on board  |  مفيش ركاب")
		return
	# time budget: straight legs * 1.25 at city / highway speed + 6 s per stop
	var total := 0.0
	var cur: Vector3 = transit.terminals[t_term]["pos"]
	for tg in t_targets:
		var item: Dictionary = transit.terminals[int(tg["idx"])] if tg["kind"] == "terminal" else transit.stops[int(tg["idx"])]
		var p: Vector3 = item["pos"]
		total += (absf(p.x - cur.x) + absf(p.z - cur.z)) * 0.85
		cur = p
	var v := _player()
	var extra := float(v.driver["extra_time"]) if v else 0.0
	var inter: bool = t_line["inter"]
	allowed = total / (GameConfig.INTERCITY_BUS_SPEED if inter else (GameConfig.TRIP_SPEED_ALLOWANCE - 1.5)) + 30.0 + 6.0 * t_targets.size() + extra
	time_left = allowed
	t_target_i = 0
	t_dwell = 0.0
	ride_hits = 0
	_tick_sec = -1
	t_state = T_ROUTE
	_show_beacon(_t_target()["pos"], Color(0.3, 0.9, 1.0, 0.28))
	_play("pickup")
	toast("%d on board  •  %s  |  انطلقنا" % [t_onboard, t_line["name"]], Color(0.7, 1.0, 0.7))


func _arrive_at_target(v: ArcadeVehicle) -> void:
	var tg: Dictionary = t_targets[t_target_i]
	var item: Dictionary = _t_target()
	var final := t_target_i >= t_targets.size() - 1
	var off := t_onboard if final else int(round(float(t_onboard) * randf_range(0.25, 0.55)))
	t_onboard -= off
	transit.give(item, 0)
	var on := 0
	if not final and not bool(t_line["inter"]):
		var free := cap - t_onboard
		on = transit.take(item, free)
		t_onboard += on
		var inc := t_price * on
		t_revenue += inc
		money += inc
		earned_total += inc
	if final:
		var bonus := 0.0
		var base := t_revenue
		if time_left >= 0.0 and ride_hits < 3:
			bonus = base * 0.12 * float(v.driver["tips"]) * clampf(time_left / maxf(allowed, 1.0) + 0.3, 0.3, 1.0)
		elif time_left < 0.0:
			bonus = -base * 0.10
		bonus -= float(ride_hits) * 3.0
		bonus = maxf(bonus, -base * 0.3)
		money += bonus
		earned_total += bonus
		trips_done += 1
		last_result = "Line done: %d EGP%s" % [int(round(t_revenue + bonus)), ("  (bonus %+d)" % int(round(bonus))) if absf(bonus) >= 1.0 else ""]
		toast(last_result, Color(0.6, 1.0, 0.6))
		_play("cash")
		transit.give(item, off)                                  # the people who got off may wait for the next ride
		t_state = T_IDLE
		t_onboard = 0
		_beacon.visible = false
		_hold = -2.0
		return
	toast("Stop: %d off, %d on  |  نزل %d وركب %d" % [off, on, off, on], Color(0.7, 0.95, 1.0))
	_play("click")
	t_target_i += 1
	_show_beacon(_t_target()["pos"], Color(0.3, 0.9, 1.0, 0.28) if t_targets[t_target_i]["kind"] == "stop" else Color(1.0, 0.85, 0.2, 0.28))


func _transit_cancel(msg: String) -> void:
	card.hide_card()
	t_state = T_IDLE
	t_onboard = 0
	_hold = -3.0
	_beacon.visible = false
	toast(msg, Color(1.0, 0.7, 0.4))


## Back to a clean state (vehicle changed, towed ...).
func _reset_service() -> void:
	if card:
		card.hide_card()
	state = COOLDOWN
	_cd = 1.5
	quoted_fare = -1.0
	t_state = T_IDLE
	t_onboard = 0
	_hold = 0.0
	if _beacon:
		_beacon.visible = false
	_hide_party()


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
	if ServiceDefs.is_transit(role) and transit != null and not transit.terminals.is_empty():
		match t_state:
			T_IDLE: return transit.terminals[transit.nearest_terminal(pos)]["pos"]
			T_SELECT, T_BOARD: return transit.terminals[t_term]["pos"]
			T_ROUTE: return _t_target()["pos"]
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
	hud.role_text = "%s  |  %s" % [ServiceDefs.ROLE_EN[role], ServiceDefs.ROLE_AR[role]]
	hud.rating = driver_rating if (role == "hail" and rides_rated > 0) else 0.0
	hud.mission_late = false
	if ServiceDefs.is_transit(role):
		hud.pax_cap = cap
		hud.pax = t_onboard
		match t_state:
			T_IDLE:
				hud.mission_title = "Go to the terminal  |  روح الموقف"
				hud.mission_sub = "Stop in the bay and pick a line"
			T_SELECT:
				hud.mission_title = "Choose your line  |  اختار الخط"
				hud.mission_sub = ""
			T_BOARD:
				hud.mission_title = "Boarding   %d / %d   |  بيحمّل" % [t_onboard, cap]
				hud.mission_sub = "+%d EGP" % int(t_revenue)
			T_ROUTE:
				var tl := maxf(time_left, 0.0)
				var nxt: Dictionary = _t_target()
				hud.mission_title = "%d / %d   %s" % [t_onboard, cap, t_line["name"]]
				hud.mission_sub = "Next: %s   %d:%02d%s" % [nxt["name_en"], int(tl) / 60, int(tl) % 60, "  LATE" if time_left < 0.0 else ""]
				hud.mission_late = time_left < 0.0
		return
	hud.pax_cap = cap if (state == ONBOARD or state == WAIT_PICKUP) and cap > 1 else 0
	hud.pax = party if state == ONBOARD else 0
	var who := "" if party <= 1 else "  (%d pax)" % party
	match state:
		REQUESTED:
			hud.mission_title = "New ride request  |  طلب جديد"
			hud.mission_sub = ""
		WAIT_PICKUP:
			hud.mission_title = ("Pick up %s" % rider_name) if rider_name != "" else ("Passenger waiting" if party <= 1 else "%d people waiting" % party)
			hud.mission_sub = "Stop next to %s" % ("him" if party <= 1 else "them")
		ONBOARD:
			var tl2 := maxf(time_left, 0.0)
			hud.mission_title = ("To %s   ~%d EGP%s" % [dest_name, int(round(fare_estimate())), who]) if (intercity or outside_trip) else ("Drop-off   ~%d EGP%s" % [int(round(fare_estimate())), who])
			hud.mission_sub = "%d:%02d%s" % [int(tl2) / 60, int(tl2) % 60, "  LATE" if time_left < 0.0 else ""]
			hud.mission_late = time_left < 0.0
		_:
			hud.mission_title = ""
			hud.mission_sub = ""
