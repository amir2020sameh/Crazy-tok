class_name TrafficAgent
extends AnimatableBody3D
## One AI vehicle: follows the right-hand lane of the road network, obeys traffic lights, keeps a safe gap to the
## vehicle in front (including the PLAYER), slows for corners and waits for oncoming traffic before turning left.
## It is a kinematic body (collision layer 3) - the player's tuk-tuk physically bumps into it, it never pushes through.
## The look is the ORIGINAL vehicle model (assets/models/*.glb) via VehicleVisual, so every traffic vehicle you
## see is one of your own Egyptian vehicles (tuk-tuks, taxis, microbuses, buses, motorcycles ...).

class Obstacle:
	extends RefCounted
	var pos := Vector3.ZERO          # centre of the vehicle (ground plane)
	var fwd := Vector3.FORWARD
	var right := Vector3.RIGHT
	var hl := 1.0                    # half length
	var hw := 0.5                    # half width
	var speed := 0.0
	var is_player := false
	var agent: TrafficAgent = null

const STOP_DIST := 5.0               # stop this far before the junction edge (keeps the zebra crossing free)
const COMFORT_DECEL := 3.5
const MAX_DECEL := 7.5

var mgr: TrafficManager
var net: RoadNetwork
var obs := Obstacle.new()
var kind := "car"
var glb := "sedan"
var hl := 2.2
var hw := 0.9
var cz := 0.0                        # model centre offset along local Z
var lane_speed := 11.0
var accel_up := 2.4
var turn_ok := true
var jitter := 0.0
var weave := 0.0

var speed := 0.0
var path := PackedVector3Array()
var cum := PackedFloat32Array()
var s := 0.0
var node := Vector2i.ZERO
var dir_in := 0
var exit_dir := 0
var turn_s0 := 0.0
var yaw := 0.0
var visual: VehicleVisual
var _wheel_info: Array = []          # [{r, steered}]
var _spin := 0.0
var _prev_speed := 0.0
var _prev_yaw := 0.0
var _pitch := 0.0
var _roll := 0.0
var _t := 0.0
var _block_player_t := 0.0
var _jam_t := 0.0
var _left_wait_t := 0.0
var horn_cd := 0.0
var active := false
var id := 0
var stuck_t := 0.0                   # seconds standing still (the manager recycles agents that stay stuck out of sight)


func setup(manager: TrafficManager, def: Dictionary, tint: Color, driver: Dictionary, agent_id: int) -> void:
	mgr = manager
	net = manager.net
	id = agent_id
	glb = def["glb"]
	kind = def["type"]
	var meta: Dictionary = ModelMeta.DATA[glb]
	var bmin: Vector3 = meta["bmin"]
	var bmax: Vector3 = meta["bmax"]
	hl = (bmax.z - bmin.z) * 0.5
	hw = (bmax.x - bmin.x) * 0.5
	cz = (bmin.z + bmax.z) * 0.5
	lane_speed = GameConfig.TRAFFIC_LANE_SPEED * def["speed"] * randf_range(0.9, 1.1)
	accel_up = 1.3 if kind == "bus" else (3.2 if kind == "moto" else 2.4)
	turn_ok = kind != "bus"
	jitter = randf_range(-0.3, 0.3) if kind == "moto" else randf_range(-0.15, 0.15)
	weave = randf() * TAU
	collision_layer = 4
	collision_mask = 0
	sync_to_physics = true
	# collision box (same recipe as the player's vehicle)
	var y0 := 0.34
	var y1 := minf(bmax.y, 1.55) if glb in ["ape", "tuk", "koko"] else bmax.y * 0.94
	var box := BoxShape3D.new()
	box.size = Vector3((bmax.x - bmin.x) * 0.94, y1 - y0, (bmax.z - bmin.z) * 0.96)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(0, (y0 + y1) * 0.5, cz)
	add_child(cs)
	visual = VehicleVisual.new()
	add_child(visual)
	visual.build(glb, tint, driver, false)
	visual.limit_range(mgr.visible_range)
	# wheel table (front = steered), same rule as ArcadeVehicle
	var wl: Array = meta["wheels"]
	var min_z := 1e9
	var max_z := -1e9
	for w in wl:
		min_z = minf(min_z, w["pos"].z)
		max_z = maxf(max_z, w["pos"].z)
	for w in wl:
		var front: bool = w["pos"].z < min_z + 0.5 and max_z - min_z > 0.8
		_wheel_info.append({"r": w["r"], "steered": front})
	obs.hl = hl
	obs.hw = hw * 0.95
	obs.agent = self


## Put the vehicle on the lane that leads INTO junction `nd` (travelling in direction `d`), `dist` metres before it.
func place_on_edge(nd: Vector2i, d: int, dist_from_start: float) -> bool:
	var prev: Vector2i = nd - (RoadNetwork.DI[d] as Vector2i)
	if not net.in_grid(prev):
		return false
	var from_pt := net.exit_point(prev, d)
	_plan(from_pt, nd, d)
	s = clampf(dist_from_start, 0.0, maxf(turn_s0 - 8.0, 0.0))
	speed = lane_speed * 0.7
	_prev_speed = speed
	_block_player_t = 0.0
	_jam_t = 0.0
	_left_wait_t = 0.0
	active = true
	_apply_pose(0.0, true)
	return true


func _plan(from_pt: Vector3, nd: Vector2i, d: int) -> void:
	node = nd
	dir_in = d
	var opts := net.exits(nd, d, turn_ok)
	# weights: mostly straight on, some turns
	var wts: Array[float] = []
	var total := 0.0
	for e in opts:
		var wv := 0.62 if e == d else 0.19
		if kind == "bus" and e == d:
			wv = 0.85
		wts.append(wv)
		total += wv
	var pick := randf() * total
	exit_dir = opts[0]
	for k in opts.size():
		pick -= wts[k]
		if pick <= 0.0:
			exit_dir = opts[k]
			break
	path = net.build_path(from_pt, nd, d, exit_dir)
	cum.resize(path.size())
	cum[0] = 0.0
	for k in range(1, path.size()):
		cum[k] = cum[k - 1] + path[k].distance_to(path[k - 1])
	turn_s0 = cum[1]


func _pos_at(sv: float) -> Vector3:
	var total := cum[cum.size() - 1]
	sv = clampf(sv, 0.0, total)
	var k := 0
	while k < cum.size() - 2 and cum[k + 1] < sv:
		k += 1
	var seg_len := maxf(cum[k + 1] - cum[k], 0.0001)
	return path[k].lerp(path[k + 1], (sv - cum[k]) / seg_len)


func _physics_process(dt: float) -> void:
	if not active:
		return
	_t += dt
	horn_cd = maxf(horn_cd - dt, 0.0)
	var total := cum[cum.size() - 1]
	# ---- what limits my speed? ------------------------------------------------------------------------
	var desired := lane_speed
	if exit_dir != dir_in and s > turn_s0 - 9.0 and s < total:
		desired = minf(desired, 3.6 if kind == "bus" else 5.0)          # slow for the corner
	var must_stop := false
	var gap_stop := turn_s0 - STOP_DIST - s - hl
	if gap_stop > -1.5 and s < turn_s0:
		if net.is_signalised(node):
			var st: int = mgr.lights.state(dir_in % 2) if mgr.lights != null else 0
			if st == 2:
				must_stop = true
			elif st == 1:
				must_stop = (speed * speed) / (2.0 * maxf(gap_stop, 0.2)) <= 5.0 and gap_stop > 0.3
		if not must_stop and exit_dir == (dir_in + 3) % 4:               # left turn: give way to oncoming traffic
			if mgr.oncoming_threat(self, _left_wait_t > 3.0):
				must_stop = true
				_left_wait_t += dt
	if must_stop:
		desired = minf(desired, sqrt(2.0 * COMFORT_DECEL * maxf(gap_stop - 0.4, 0.0)))
	# ---- vehicle / player in front ----------------------------------------------------------------------
	var lead: Variant = _find_lead()
	var blocked_player := false
	if lead != null:
		var gap: float = lead["gap"]
		var lead_v: float = maxf(lead["speed"], 0.0)
		var o: Obstacle = lead["obs"]
		var ignore := false
		if not o.is_player and gap < 6.0 and speed < 0.4 and o.fwd.dot(obs.fwd) < 0.5:
			_jam_t += dt                                                # two crossing vehicles blocking each other
			ignore = _jam_t > 3.0 + float(id % 4) * 1.2
		else:
			_jam_t = maxf(_jam_t - dt, 0.0)
		if not ignore:
			desired = minf(desired, lead_v + sqrt(2.0 * COMFORT_DECEL * maxf(gap - 1.6, 0.0)))
			blocked_player = o.is_player and gap < 8.0
	else:
		_jam_t = maxf(_jam_t - dt, 0.0)
	if blocked_player and speed < 1.0:
		_block_player_t += dt
		if _block_player_t > 2.5 and horn_cd <= 0.0:
			mgr.honk(self)
			horn_cd = randf_range(2.5, 4.5)
	else:
		_block_player_t = maxf(_block_player_t - dt * 2.0, 0.0)
	# ---- integrate speed + position --------------------------------------------------------------------
	var rate := accel_up if desired > speed else MAX_DECEL
	speed = move_toward(speed, maxf(desired, 0.0), rate * dt)
	s += speed * dt
	if s >= total:
		var nxt := node + (RoadNetwork.DI[exit_dir] as Vector2i)
		var last := path[path.size() - 1]
		var carry := s - total
		_plan(last, nxt, exit_dir)
		s = carry
		_left_wait_t = 0.0
	_apply_pose(dt, false)


func _apply_pose(dt: float, snap: bool) -> void:
	var rear := _pos_at(s - hl * 0.55)
	var front := _pos_at(s + hl * 0.55)
	var d := front - rear
	d.y = 0.0
	if d.length() > 0.01:
		d = d.normalized()
		var new_yaw := atan2(-d.x, -d.z)
		yaw = new_yaw if snap else lerp_angle(yaw, new_yaw, minf(dt * 14.0, 1.0))
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := fwd.cross(Vector3.UP)
	var lat := jitter
	if kind == "moto":
		lat += sin(_t * 0.7 + weave) * 0.15
	var p := _pos_at(s) + right * lat
	global_transform = Transform3D(Basis(Vector3.UP, yaw), p)
	# obstacle record for everybody else
	obs.fwd = fwd
	obs.right = right
	obs.pos = p - fwd * cz
	obs.speed = speed
	if dt <= 0.0:
		return
	# ---- cosmetic body motion + wheels --------------------------------------------------------------------
	var accel := (speed - _prev_speed) / dt
	var yaw_rate := wrapf(yaw - _prev_yaw, -PI, PI) / dt
	_prev_speed = speed
	_prev_yaw = yaw
	_pitch = lerpf(_pitch, clampf(accel * 0.009, -0.045, 0.03), minf(dt * 5.0, 1.0))
	_roll = lerpf(_roll, clampf(-yaw_rate * speed * 0.0045, -0.07, 0.07), minf(dt * 5.0, 1.0))
	visual.transform = Transform3D(Basis.from_euler(Vector3(_pitch, 0.0, _roll)), Vector3.ZERO)
	var steer := clampf(yaw_rate * 1.6 / maxf(speed, 2.0), -0.5, 0.5)
	for i in _wheel_info.size():
		var wi: Dictionary = _wheel_info[i]
		_spin = wrapf(_spin - speed / maxf(wi["r"], 0.05) * dt, -TAU, TAU)
		visual.set_wheel(i, 0.0, steer if wi["steered"] else 0.0, _spin)


## Nearest vehicle (or the player) inside my driving corridor.
func _find_lead() -> Variant:
	var best: Variant = null
	var best_gap := 1e9
	var look := 7.0 + speed * 1.6
	for o: Obstacle in mgr.obstacles:
		if o.agent == self:
			continue
		var dv: Vector3 = o.pos - obs.pos
		dv.y = 0.0
		if dv.length_squared() > (look + 8.0) * (look + 8.0):
			continue
		var along := dv.dot(obs.fwd)
		var lat := absf(dv.dot(obs.right))
		# half extents of the other vehicle projected on my axes
		var o_along := absf(o.fwd.dot(obs.fwd)) * o.hl + absf(o.right.dot(obs.fwd)) * o.hw
		var o_lat := absf(o.fwd.dot(obs.right)) * o.hl + absf(o.right.dot(obs.right)) * o.hw
		if lat > obs.hw + o_lat + 0.3:
			continue
		var gap := along - hl - o_along
		if gap < -0.5 or gap > look:
			continue
		# ignore a vehicle that is next to me and moving away to the side (overtaking motorcycles etc.)
		if gap < best_gap:
			best_gap = gap
			best = {"gap": gap, "speed": o.speed * o.fwd.dot(obs.fwd), "obs": o}
	return best


## Distance along my path to the junction entry (used by oncoming-traffic checks).
func dist_to_entry() -> float:
	return maxf(turn_s0 - s - hl, 0.0)


func set_night(on: bool) -> void:
	visual.set_glow(3.2 if on else 1.0)
