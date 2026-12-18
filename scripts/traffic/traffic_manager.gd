class_name TrafficManager
extends Node3D
## Keeps a fixed number of AI vehicles alive AROUND THE PLAYER.  Vehicles that fall far behind (and are off screen)
## are teleported to a free lane ahead / beside the player, so the whole district always feels busy while only
## ~GameConfig.TRAFFIC_COUNT vehicles cost anything.  Also owns the traffic lights, 3D engine / horn sounds.

# glb, weight, kind, speed multiplier
const FLEET := [
	{"glb": "tuk", "w": 3.0, "type": "tuk", "speed": 0.85},
	{"glb": "ape", "w": 3.0, "type": "tuk", "speed": 0.85},
	{"glb": "koko", "w": 1.5, "type": "tuk", "speed": 0.85},
	{"glb": "taxi", "w": 5.0, "type": "car", "speed": 1.0},
	{"glb": "sedan", "w": 3.0, "type": "car", "speed": 1.0},
	{"glb": "hatch", "w": 3.0, "type": "car", "speed": 1.05},
	{"glb": "fiat", "w": 3.0, "type": "car", "speed": 0.9},
	{"glb": "suv", "w": 1.5, "type": "car", "speed": 1.05},
	{"glb": "pickup", "w": 2.0, "type": "car", "speed": 0.9},
	{"glb": "microbus", "w": 3.0, "type": "car", "speed": 0.95},
	{"glb": "bus", "w": 2.0, "type": "bus", "speed": 0.8},
	{"glb": "moto", "w": 3.0, "type": "moto", "speed": 1.1},
	{"glb": "scooter", "w": 2.0, "type": "moto", "speed": 0.95},
	{"glb": "bike", "w": 1.0, "type": "moto", "speed": 0.4},
]
const PAINTS := [
	Color("f2f2f0"), Color("c9ccd1"), Color("2b2e33"), Color("a62f2a"), Color("2a5d9f"), Color("d9b43a"),
	Color("3c7a4a"), Color("7a4a2c"), Color("e8e2d0"), Color("5b6770"),
]

var city: CityGenerator
var net: RoadNetwork
var lights: TrafficLights
var cam: Camera3D
var player_getter: Callable
var agents: Array[TrafficAgent] = []
var obstacles: Array[TrafficAgent.Obstacle] = []
var visible_range := 230.0
var honks := 0

var _player_obs := TrafficAgent.Obstacle.new()
var _night := false
var _night_level := 0.0
var _recycle_t := 0.0
var _recycle_i := 0
var _assign_t := 0.0
var _horns: Array[AudioStreamPlayer3D] = []
var _engines: Array[AudioStreamPlayer3D] = []
var _engine_owner: Array = []
var _horn_streams := {}
var _fleet_total := 0.0


func setup(city_node: CityGenerator, camera: Camera3D, getter: Callable) -> void:
	city = city_node
	cam = camera
	player_getter = getter
	_player_obs.is_player = true
	_player_obs.pos = Vector3(1.0e6, 0.0, 1.0e6)     # "not there" until a real player vehicle exists
	for f in FLEET:
		_fleet_total += f["w"]
	net = RoadNetwork.new()
	net.setup(city.road_segs)
	_horn_streams = {"bus": _load_snd("horn_bus", false), "car": _load_snd("horn_car", false), "moto": _load_snd("horn", false), "tuk": _load_snd("horn", false)}
	for i in 3:
		var p := _make_3d(null, -3.0, 70.0, 12.0)
		_horns.append(p)
	for i in 4:
		var p := _make_3d(_load_snd("engine_loop", true), -80.0, 45.0, 5.0)
		p.play()
		_engines.append(p)
		_engine_owner.append(null)


func populate(on_progress: Callable = Callable()) -> void:
	if GameConfig.TRAFFIC_LIGHTS:
		lights = TrafficLights.new()
		lights.name = "TrafficLights"
		add_child(lights)
		lights.build(net)
	await get_tree().process_frame
	for k in GameConfig.traffic_count():
		var a := _make_agent(k)
		agents.append(a)
		obstacles.append(a.obs)
		add_child(a)
		_spawn(a, true)
		if on_progress.is_valid():
			on_progress.call(float(k + 1) / float(GameConfig.traffic_count()))
		if k % 2 == 1:
			await get_tree().process_frame
	obstacles.append(_player_obs)


func set_night(on: bool) -> void:
	set_night_level(1.0 if on else 0.0)


## 0 = day .. 1 = night: head / tail lamps of all traffic fade in.
func set_night_level(n: float) -> void:
	_night_level = n
	_night = n > 0.5
	for a in agents:
		a.visual.set_glow(lerpf(1.0, 3.2, n))


func stats() -> Dictionary:
	var moving := 0
	for a in agents:
		if a.active and a.speed > 0.5:
			moving += 1
	return {"count": agents.size(), "moving": moving, "honks": honks}


# ---------------------------------------------------------------------------------------------------
func _make_agent(k: int) -> TrafficAgent:
	var pick := randf() * _fleet_total
	var def: Dictionary = FLEET[0]
	for f in FLEET:
		pick -= f["w"]
		if pick <= 0.0:
			def = f
			break
	var tint: Color
	if def["glb"] == "taxi":
		tint = Color(0.96, 0.96, 0.94)
	elif def["type"] == "tuk" and randf() < 0.55:
		tint = VehicleDefs.argb(VehicleDefs.COLORS[randi() % VehicleDefs.COLORS.size()]["color"])
	else:
		tint = PAINTS[randi() % PAINTS.size()]
	var drv: Dictionary = VehicleDefs.DRIVERS[randi() % VehicleDefs.DRIVERS.size()]
	var a := TrafficAgent.new()
	a.name = "Traffic%d_%s" % [k, def["glb"]]
	a.setup(self, def, tint, drv, k)
	a.visual.set_glow(lerpf(1.0, 3.2, _night_level))
	return a


func _player_pos() -> Vector3:
	var v: Variant = player_getter.call() if player_getter.is_valid() else null
	if v != null and is_instance_valid(v):
		return (v as Node3D).global_position
	return city.spawn_point


func _in_view(p: Vector3) -> bool:
	return cam != null and cam.is_position_in_frustum(p + Vector3(0, 1.0, 0))


## Teleport `a` to a random free lane position.  `initial` = first population (anywhere around, just not on top of
## the player); otherwise it must be out of sight and at a sensible distance so nobody sees it pop up.
func _spawn(a: TrafficAgent, initial: bool) -> bool:
	var pp := _player_pos()
	var hi := 210.0 if initial else 165.0
	var cand: Array = []
	for e in net.edges:                                # edges that pass within range of the player
		var f: Vector3 = e[3]
		var t: Vector3 = e[4]
		var qx := clampf(pp.x, minf(f.x, t.x), maxf(f.x, t.x))
		var qz := clampf(pp.z, minf(f.z, t.z), maxf(f.z, t.z))
		if Vector2(qx - pp.x, qz - pp.z).length() < hi:
			cand.append(e)
	if cand.is_empty():
		return false
	for attempt in 40:
		var e: Array = cand[randi() % cand.size()]
		var nd: Vector2i = e[1]
		var d: int = e[2]
		var from_pt: Vector3 = e[3]
		var edge_len := from_pt.distance_to(e[4])
		var along := Vector2(pp.x - from_pt.x, pp.z - from_pt.z).dot(Vector2((RoadNetwork.DIRS[d] as Vector3).x, (RoadNetwork.DIRS[d] as Vector3).z))
		var sd := clampf(along + randf_range(-hi, hi), 2.0, maxf(edge_len - 14.0, 3.0))
		var p := from_pt + (RoadNetwork.DIRS[d] as Vector3) * sd
		var dist := Vector2(p.x - pp.x, p.z - pp.z).length()
		if initial:
			if dist < 26.0 or dist > 210.0:
				continue
		else:
			if dist < 70.0 or dist > 165.0 or _in_view(p):
				continue
		var clear := true
		for o in agents:
			if o != a and o.active and Vector2(o.obs.pos.x - p.x, o.obs.pos.z - p.z).length() < 15.0:      # obs.pos is current; a kinematic body's global_position lags one physics step
				clear = false
				break
		if not clear:
			continue
		if a.place_on_edge(nd, d, sd):
			a.stuck_t = 0.0
			return true
	return false


func _physics_process(_dt: float) -> void:
	var v: Variant = player_getter.call() if player_getter.is_valid() else null
	if v != null and is_instance_valid(v):
		var pv := v as ArcadeVehicle
		var xf := pv.global_transform
		var f := -xf.basis.z
		f.y = 0.0
		f = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
		var meta: Dictionary = ModelMeta.DATA[pv.model["glb"]]
		var bmin: Vector3 = meta["bmin"]
		var bmax: Vector3 = meta["bmax"]
		_player_obs.fwd = f
		_player_obs.right = f.cross(Vector3.UP)
		_player_obs.hl = (bmax.z - bmin.z) * 0.5
		_player_obs.hw = (bmax.x - bmin.x) * 0.5
		_player_obs.pos = xf.origin - f * ((bmin.z + bmax.z) * 0.5)
		_player_obs.speed = pv.forward_speed
	else:
		_player_obs.pos = Vector3(1.0e6, 0.0, 1.0e6)


func _process(dt: float) -> void:
	# recycle one agent per tick
	_recycle_t += dt
	if _recycle_t >= 0.12 and not agents.is_empty():
		_recycle_t = 0.0
		_recycle_i = (_recycle_i + 1) % agents.size()
		var a := agents[_recycle_i]
		var pp := _player_pos()
		var dist := Vector2(a.global_position.x - pp.x, a.global_position.z - pp.z).length()
		a.stuck_t = a.stuck_t + 0.12 * agents.size() if a.speed < 0.2 else 0.0
		if (dist > 175.0 or a.stuck_t > 40.0) and not _in_view(a.global_position):
			_spawn(a, false)
	# 3D engine sounds on the 4 nearest vehicles
	_assign_t -= dt
	if _assign_t <= 0.0:
		_assign_t = 0.35
		_assign_engines()
	for i in _engines.size():
		var o: Variant = _engine_owner[i]
		var p := _engines[i]
		if o != null and is_instance_valid(o):
			var ag := o as TrafficAgent
			p.global_position = ag.global_position
			var f := clampf(ag.speed / maxf(ag.lane_speed, 1.0), 0.0, 1.3)
			p.pitch_scale = lerpf(0.7, 1.7, f)
			p.volume_db = lerpf(-22.0, -13.0, f)
		else:
			p.volume_db = -80.0


func _assign_engines() -> void:
	var pp := _player_pos()
	var sorted: Array = []
	for a in agents:
		var d := Vector2(a.global_position.x - pp.x, a.global_position.z - pp.z).length()
		if d < 42.0 and a.active:
			sorted.append([d, a])
	sorted.sort_custom(func(x, y): return x[0] < y[0])
	for i in _engines.size():
		_engine_owner[i] = sorted[i][1] if i < sorted.size() else null


## Is somebody coming straight at me through this junction (so a left turn would cut them off)?
## `tight` = I have already waited a long time: then I accept smaller gaps (but never cut across a vehicle that is
## already inside the junction).
func oncoming_threat(me: TrafficAgent, tight: bool = false) -> bool:
	var horizon := 2.5 if tight else 5.5          # seconds a left-turner needs to clear the oncoming lane (from the stop line)
	for a in agents:
		if a == me or not a.active:
			continue
		if a.node != me.node or a.dir_in != (me.dir_in + 2) % 4:
			continue
		if a.exit_dir == (a.dir_in + 3) % 4:
			continue                                    # it turns left too - we pass each other
		var total := a.cum[a.cum.size() - 1]
		var inside := a.s >= a.turn_s0 - 2.0 and a.s < total
		if inside or (a.speed > 0.8 and a.dist_to_entry() < a.speed * horizon + 4.0):
			return true
	return false


func honk(a: TrafficAgent) -> void:
	var pp := _player_pos()
	if Vector2(a.global_position.x - pp.x, a.global_position.z - pp.z).length() > 70.0:
		return
	for p in _horns:
		if not p.playing:
			p.stream = _horn_streams[a.kind] if _horn_streams.has(a.kind) else _horn_streams["car"]
			p.global_position = a.global_position
			p.pitch_scale = randf_range(0.92, 1.08)
			p.play()
			honks += 1
			return


func _load_snd(nm: String, loop: bool) -> AudioStream:
	var s: AudioStream = load("res://assets/audio/%s.wav" % nm)
	if loop and s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		var bytes := 2 if w.format == AudioStreamWAV.FORMAT_16_BITS else 1
		var frames := w.data.size() / (bytes * (2 if w.stereo else 1))
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = frames
	return s


func _make_3d(stream: AudioStream, db: float, max_dist: float, unit: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = db
	p.max_distance = max_dist
	p.unit_size = unit
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(p)
	return p
