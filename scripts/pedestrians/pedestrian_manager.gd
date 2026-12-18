class_name PedestrianManager
extends Node3D
## Pedestrians walking on the real sidewalks (they follow the rounded perimeter of every building block, on one of two
## lanes that avoid the lamp posts and trees).  A fixed crowd is kept around the player: people far away and off screen
## are moved to a sidewalk near the player.  Rendered with 3 MultiMeshes (see shaders/pedestrian.gdshader).
## If the player's vehicle hits somebody they stumble, fall and get up again (no gore) and the vehicle is slowed a bit.

const HALF := 32.0
const LANES := [32.6, 34.45]                 # distance from the block centre: against the shop fronts / at the kerb
const CHAMFER := 1.4
const SPEED_MIN := 1.05
const SPEED_MAX := 1.65
const KIND_SPLIT := [0.40, 0.65]             # cumulative share: men, galabeya men, (rest) women

class Ped:
	extends RefCounted
	var kind := 0
	var scale := 1.0
	var seed_v := 0.0
	var block := 0
	var lane := 0
	var u := 0.0
	var dir := 1.0
	var speed := 1.3
	var amt := 1.0
	var phase := 0.0
	var pause_t := 0.0
	var pos := Vector3.ZERO
	var yaw := 0.0
	var state := 0                           # 0 walking, 1 knocked over
	var hit_t := 0.0
	var off := Vector3.ZERO
	var vel := Vector3.ZERO
	var fall := 0.0
	var slot := 0                            # instance index inside its multimesh

var city: CityGenerator
var cam: Camera3D
var player_getter: Callable
var peds: Array[Ped] = []
var hits := 0

var _blocks: Array[Vector3] = []
var _bsc: Array[float] = []                    # per block: sidewalk loop scale (satellite city blocks are bigger than the main city ones)
var _loops: Array = []                       # per lane: PackedVector2Array of loop vertices (relative to block centre)
var _cums: Array = []
var _lens: Array[float] = []
var _mm: Array[MultiMesh] = []
var _recycle_t := 0.0
var _recycle_i := 0


func setup(city_node: CityGenerator, camera: Camera3D, getter: Callable) -> void:
	city = city_node
	cam = camera
	player_getter = getter
	for dist in city.districts:
		var sc: float = (float(dist["half"]) - 0.55) / LANES[1]
		for b in dist["blocks"]:
			_blocks.append(b)
			_bsc.append(sc)
	for lane in LANES.size():
		var h: float = LANES[lane]
		var c := CHAMFER
		var pts := PackedVector2Array([
			Vector2(-h + c, -h), Vector2(h - c, -h), Vector2(h, -h + c), Vector2(h, h - c),
			Vector2(h - c, h), Vector2(-h + c, h), Vector2(-h, h - c), Vector2(-h, -h + c)])
		var cum := PackedFloat32Array()
		cum.append(0.0)
		for k in pts.size():
			cum.append(cum[k] + pts[k].distance_to(pts[(k + 1) % pts.size()]))
		_loops.append(pts)
		_cums.append(cum)
		_lens.append(cum[cum.size() - 1])
	# three multimeshes (one per pedestrian type)
	for k in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true                                  # vertex colours are multiplied by the instance colour: keep it white
		mm.mesh = PedestrianMeshes.build(k, PedestrianMeshes.SKIN[2])
		mm.instance_count = GameConfig.ped_count()          # upper bound per kind; visible_instance_count trims it
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.name = "Pedestrians_%d" % k
		mi.custom_aabb = AABB(Vector3(-600, -2, -600), Vector3(1200, 8, 1200))
		add_child(mi)
		_mm.append(mm)


func populate() -> void:
	var counts := [0, 0, 0]
	for i in GameConfig.ped_count():
		var p := Ped.new()
		var r := randf()
		p.kind = 0 if r < KIND_SPLIT[0] else (1 if r < KIND_SPLIT[1] else 2)
		p.scale = randf_range(0.66, 0.74) if randf() < 0.12 else randf_range(0.94, 1.06)
		p.seed_v = randf()
		p.speed = randf_range(SPEED_MIN, SPEED_MAX) * (1.15 if p.scale < 0.8 else 1.0)
		p.dir = 1.0 if randf() < 0.5 else -1.0
		p.phase = randf() * TAU
		p.slot = counts[p.kind]
		counts[p.kind] += 1
		peds.append(p)
		_place(p, true)
	for k in 3:
		_mm[k].visible_instance_count = counts[k]


func stats() -> Dictionary:
	var walking := 0
	for p in peds:
		if p.state == 0 and p.amt > 0.3:
			walking += 1
	return {"count": peds.size(), "walking": walking, "hits": hits}


# ---------------------------------------------------------------------------------------------------
func _player_pos() -> Vector3:
	var v: Variant = player_getter.call() if player_getter.is_valid() else null
	if v != null and is_instance_valid(v):
		return (v as Node3D).global_position
	return city.spawn_point


func _loop_point(lane: int, u: float) -> Array:
	var cum: PackedFloat32Array = _cums[lane]
	var pts: PackedVector2Array = _loops[lane]
	u = fposmod(u, _lens[lane])
	var k := 0
	while k < pts.size() - 1 and cum[k + 1] < u:
		k += 1
	var a := pts[k]
	var b := pts[(k + 1) % pts.size()]
	var t := (u - cum[k]) / maxf(cum[k + 1] - cum[k], 0.0001)
	return [a.lerp(b, t), (b - a).normalized()]


func _place(p: Ped, initial: bool) -> void:
	var pp := _player_pos()
	var near: Array[int] = []
	for bi in _blocks.size():
		var b := _blocks[bi]
		if Vector2(b.x - pp.x, b.z - pp.z).length() < 190.0 + 45.0:
			near.append(bi)
	for attempt in 30:
		if near.is_empty():
			break
		var bi: int = near[randi() % near.size()]
		var bc := _blocks[bi]
		var lane := randi() % LANES.size()
		var u := randf() * _lens[lane]
		var lp: Array = _loop_point(lane, u)
		var q2: Vector2 = (lp[0] as Vector2) * _bsc[bi]
		var q := Vector3(bc.x + q2.x, GameConfig.CURB_H, bc.z + q2.y)
		var dist := Vector2(q.x - pp.x, q.z - pp.z).length()
		if initial:
			if dist < 6.0 or dist > 190.0:
				continue
		else:
			if dist < 45.0 or dist > 140.0 or (cam != null and cam.is_position_in_frustum(q + Vector3(0, 1, 0))):
				continue
		p.block = bi
		p.lane = lane
		p.u = u
		p.off = Vector3.ZERO
		p.state = 0
		p.fall = 0.0
		p.pause_t = 0.0
		p.amt = 1.0
		_update_pose(p, 0.0, true)
		return
	# nothing found: park it far away under the ground-level (not visible); it retries next recycle tick
	p.pos = Vector3(0, -50, 0)


func _update_pose(p: Ped, dt: float, snap: bool) -> void:
	var bc := _blocks[p.block]
	var lp: Array = _loop_point(p.lane, p.u)
	var q2: Vector2 = (lp[0] as Vector2) * _bsc[p.block]
	var tang: Vector2 = lp[1]
	var d := Vector3(tang.x, 0, tang.y) * p.dir
	var target_yaw := atan2(-d.x, -d.z)
	p.yaw = target_yaw if snap else lerp_angle(p.yaw, target_yaw, minf(dt * 8.0, 1.0))
	p.pos = Vector3(bc.x + q2.x, GameConfig.CURB_H, bc.z + q2.y) + p.off


func _process(dt: float) -> void:
	var pv: ArcadeVehicle = null
	var v: Variant = player_getter.call() if player_getter.is_valid() else null
	if v != null and is_instance_valid(v):
		pv = v as ArcadeVehicle
	var pp := _player_pos()
	for p in peds:
		if p.pos.y < -10.0:
			continue
		if p.state == 0:
			if p.pause_t > 0.0:
				p.pause_t -= dt
				p.amt = move_toward(p.amt, 0.0, dt * 3.0)
			else:
				p.amt = move_toward(p.amt, 1.0, dt * 3.0)
				p.u += p.dir * p.speed * dt
				p.phase += p.speed * dt * 4.6
				if randf() < dt * 0.04:                              # now and then stop for a moment (window shopping, chat)
					p.pause_t = randf_range(1.5, 5.0)
				if randf() < dt * 0.006:                             # or turn around
					p.dir = -p.dir
			p.off = p.off.move_toward(Vector3.ZERO, dt * 1.5)
		else:
			p.hit_t += dt
			p.off += p.vel * dt
			p.vel *= exp(-3.2 * dt)
			p.amt = 0.0
			if p.hit_t < 0.3:
				p.fall = p.hit_t / 0.3
			elif p.hit_t < 2.4:
				p.fall = 1.0
			elif p.hit_t < 3.0:
				p.fall = 1.0 - (p.hit_t - 2.4) / 0.6
				p.off = p.off.move_toward(Vector3.ZERO, dt * 4.0)
			else:
				p.fall = 0.0
				p.state = 0
				p.off = p.off.move_toward(Vector3.ZERO, dt * 4.0)
		_update_pose(p, dt, false)
		_write(p)
	if pv != null and GameConfig.PEDESTRIANS_REACT:
		_check_hits(pv)
	_recycle_t += dt
	if _recycle_t >= 0.15 and not peds.is_empty():
		_recycle_t = 0.0
		_recycle_i = (_recycle_i + 1) % peds.size()
		var p := peds[_recycle_i]
		var dist := Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length()
		var seen := cam != null and cam.is_position_in_frustum(p.pos + Vector3(0, 1, 0))
		if (dist > 150.0 or p.pos.y < -10.0) and not seen:
			_place(p, false)


func _write(p: Ped) -> void:
	var bs := Basis(Vector3.UP, p.yaw).scaled(Vector3.ONE * p.scale)
	var mm := _mm[p.kind]
	mm.set_instance_transform(p.slot, Transform3D(bs, p.pos))
	mm.set_instance_custom_data(p.slot, Color(p.phase, p.seed_v, p.amt, p.fall))
	mm.set_instance_color(p.slot, Color.WHITE)


func _check_hits(v: ArcadeVehicle) -> void:
	var spd := v.linear_velocity.length()
	if spd < 2.5:
		return
	var inv := v.global_transform.affine_inverse()
	var meta: Dictionary = ModelMeta.DATA[v.model["glb"]]
	var bmin: Vector3 = meta["bmin"]
	var bmax: Vector3 = meta["bmax"]
	for p in peds:
		if p.state != 0 or p.pos.y < -10.0:
			continue
		var lp := inv * p.pos
		if lp.x > bmin.x - 0.3 and lp.x < bmax.x + 0.3 and lp.z > bmin.z - 0.3 and lp.z < bmax.z + 0.3 and lp.y > -1.0 and lp.y < 2.0:
			p.state = 1
			p.hit_t = 0.0
			var push := v.linear_velocity * 0.45
			push.y = 0.0
			p.vel = push.limit_length(7.0)
			hits += 1
			v.apply_central_impulse(-v.linear_velocity * 55.0)       # a 70 kg person takes a bit of momentum with them
			v.impact.emit(minf(spd * 0.4, 6.0))
