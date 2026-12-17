class_name ArcadeVehicle
extends RigidBody3D
## Arcade-realistic raycast vehicle (works for 3- and 4-wheelers; tuned for the tuk-tuk).
##
## * Every wheel is a ray with its own spring + damper (real suspension travel, body roll & pitch).
## * Tyres use a slip-angle curve with a friction circle: grip, understeer, sliding, braking all emerge.
## * Rear-wheel drive, speed-sensitive steering, reverse gear toggle like the original game.
## * Tyre forces are applied close to the centre of mass height so the narrow 3-wheeler leans but does
##   not tip over from normal driving (it still can roll if you really abuse it; Backspace/reset button fixes it).
##
## Axes: forward = -Z, right = +X, up = +Y (Godot convention; the exported models follow it).

signal impact(strength: float)

const GRAVITY := 9.81
const UPPER_TRAVEL := 0.14       # how far a wheel can compress from its design position (m)
const LOWER_TRAVEL := 0.12       # how far it can droop below it (m)
const STATIC_SAG := 0.06         # spring compression under the vehicle's own weight (m)
const WORLD_MASK := 1
const TRAFFIC_LAYER := 4         # AI vehicles live on physics layer 3: the body collides with them, the wheel rays ignore them

class Wheel:
	extends RefCounted
	var pos: Vector3            # design position of the wheel centre (chassis space)
	var radius: float
	var width: float
	var steered: bool
	var driven: bool
	var share: float            # fraction of the vehicle weight carried at rest
	var k: float                # spring rate (N/m)
	var c: float                # damper (N s/m)
	var length: float           # current hardpoint -> wheel centre distance
	var prev_length: float
	var grounded: bool = false
	var contact: Vector3
	var load_n: float = 0.0
	var slip_lat: float = 0.0
	var spin: float = 0.0       # visual rolling angle
	var surface_grip: float = 1.0
	var dbg_alpha: float = 0.0
	var dbg_fy: float = 0.0
	var dbg_fx: float = 0.0

## "two" = motorcycle / scooter (balanced by a lean controller), "three" = tuk-tuk, "four" = car / van / pickup
var kind: String = "three"
var wheelbase: float = 2.0
var lean_max: float = deg_to_rad(32.0)
var lean_angle: float = 0.0      # + = leaning to the right (two-wheelers only; read by HUD / audio if wanted)

var model: Dictionary = {}
var driver: Dictionary = {}
var controls: DriveInput = DriveInput.new()
var visual: VehicleVisual

# ---- tuning, derived from model + driver in setup() ------------------------------------------------
var mass_kg: float = 420.0
var top_speed: float = 24.0      # m/s
var reverse_top: float = 6.5
var engine_accel: float = 3.4    # m/s^2 available at standstill (scaled by model/driver)
var brake_decel: float = 8.5     # m/s^2
var grip_front: float = 1.12
var grip_rear: float = 1.16
var steer_lock: float = deg_to_rad(38.0)
var steer_speed_ref: float = 6.0 # m/s at which max steering angle has halved
var roll_hack: float = 0.38      # 1 = tyre forces act at COM height (no body roll), 0 = at the ground
var com_height: float = 0.62
var upgrades := {"engine": 0, "tires": 0, "brakes": 0, "susp": 0}   # levels from the garage (later stage)

# ---- state (read by camera / audio / HUD) -------------------------------------------------------------
var wheels: Array[Wheel] = []
var forward_speed: float = 0.0   # signed, m/s along the vehicle's nose
var speed_kmh: float = 0.0
var steer_angle: float = 0.0     # current front wheel angle (rad, + = left)
var skid: float = 0.0            # 0..1 how much the tyres are sliding
var grounded_wheels: int = 0
var throttle_eff: float = 0.0
var rpm_norm: float = 0.0

# ---- gearbox: 5 forward gears + reverse.  Every gear has its own top speed (a fraction of the vehicle's top speed)
# and its own pulling power: 1st is short and strong, 5th is long and weak.  Below the gear's "comfortable" speed the
# engine lugs (very little torque), above its top speed the limiter cuts the power and the engine brakes.
const GEAR_COUNT := 5
const GEAR_SPEED := [0.0, 0.22, 0.40, 0.60, 0.80, 1.0]      # [gear] -> fraction of top_speed reachable in that gear
const GEAR_TORQUE := [0.0, 2.1, 1.4, 1.0, 0.78, 0.62]       # [gear] -> pulling power multiplier
const SHIFT_TIME_MANUAL := 0.18
const SHIFT_TIME_AUTO := 0.26
signal gear_changed(gear: int)
var gear: int = 1                # 1..5 forward, -1 reverse (read by HUD / audio)
var auto_gear: bool = false
var shift_cut: float = 0.0       # > 0 while the clutch is "in" after a shift: no drive torque
var over_rev: bool = false       # manual mode: the engine is at the limiter, time to shift up (HUD hint)
var _gear_prev: int = 1
var flipped_time: float = 0.0

var _steer_cur: float = 0.0
var _last_v: Vector3 = Vector3.ZERO
var _reset_request: bool = false
var _prev_xf: Transform3D
var _curr_xf: Transform3D
var _body_shape: CollisionShape3D


func setup(model_def: Dictionary, driver_def: Dictionary, tint: Color) -> void:
	model = model_def
	driver = driver_def
	var meta: Dictionary = ModelMeta.DATA[model["glb"]]
	var wl: Array = meta["wheels"]
	kind = "two" if wl.size() == 2 else ("three" if wl.size() == 3 else "four")

	mass_kg = model["mass"]
	mass = mass_kg
	auto_gear = controls.auto_gear
	gear = 1
	can_sleep = false
	continuous_cd = true
	# Godot adds the project's default damping (0.1) on top of the body's own unless we replace it.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.35
	collision_layer = 2
	collision_mask = WORLD_MASK | TRAFFIC_LAYER
	var pm := PhysicsMaterial.new()
	pm.friction = 0.08
	pm.bounce = 0.12
	physics_material_override = pm

	var d_top: float = driver["top_speed"]
	var d_acc: float = driver["accel"]
	var d_hnd: float = driver["handling"]
	var engine_k: float = 1.0 + 0.08 * upgrades["engine"]
	top_speed = GameConfig.BASE_TOP_SPEED * model["speed"] * d_top * engine_k
	engine_accel = 3.6 * model["accel"] * d_acc * engine_k
	brake_decel = 8.5 * (1.0 + 0.12 * upgrades["brakes"])
	var hnd: float = model["handling"] * d_hnd
	grip_front = 1.12 * (0.92 + 0.08 * hnd) * (1.0 + 0.06 * upgrades["tires"])
	grip_rear = 1.16 * (0.92 + 0.08 * hnd) * (1.0 + 0.06 * upgrades["tires"])
	steer_lock = deg_to_rad(38.0) * clampf(0.85 + 0.15 * hnd, 0.7, 1.25)
	match kind:
		"four":
			engine_accel *= 1.25                  # cars pull harder than a 3-wheeler
		"two":
			steer_lock = deg_to_rad(30.0) * clampf(0.85 + 0.15 * hnd, 0.7, 1.25)
			steer_speed_ref = 4.5                 # bikes steer very little at speed (the lean does the turning)
			roll_hack = 1.0                       # tyre forces act at COM height: the lean controller owns the roll axis

	# ---- wheels
	var min_z := 1e9
	var max_z := -1e9
	for w in wl:
		min_z = minf(min_z, w["pos"].z)
		max_z = maxf(max_z, w["pos"].z)
	var front_ids: Array[int] = []
	var rear_ids: Array[int] = []
	for i in wl.size():
		if wl[i]["pos"].z < min_z + 0.5 and max_z - min_z > 0.8:
			front_ids.append(i)
		else:
			rear_ids.append(i)
	if front_ids.is_empty() or rear_ids.is_empty():
		front_ids = [0]
		rear_ids = []
		for i in range(1, wl.size()):
			rear_ids.append(i)
	wheelbase = maxf(max_z - min_z, 0.5)
	var front_share := 0.45 if kind == "two" else (0.28 if front_ids.size() == 1 else 0.5)
	var com_z := 0.0
	for i in wl.size():
		var wd := Wheel.new()
		wd.pos = wl[i]["pos"]
		wd.radius = wl[i]["r"]
		wd.width = wl[i]["w"]
		wd.steered = i in front_ids
		wd.driven = i in rear_ids
		wd.share = (front_share / front_ids.size()) if wd.steered else ((1.0 - front_share) / rear_ids.size())
		var wm := mass_kg * wd.share
		var sag := STATIC_SAG
		wd.k = wm * GRAVITY / sag * (1.0 + 0.12 * upgrades["susp"])
		wd.c = 2.0 * 0.42 * sqrt(wd.k * wm)
		wd.length = UPPER_TRAVEL
		wd.prev_length = UPPER_TRAVEL
		wheels.append(wd)
		com_z += wd.share * wd.pos.z
	com_height = 0.62 if model["glb"] in ["ape", "tuk", "koko"] else (meta["bmax"].y * 0.36)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, com_height, com_z)

	# ---- collision box (simple on purpose: the wheels handle the ground)
	var bmin: Vector3 = meta["bmin"]
	var bmax: Vector3 = meta["bmax"]
	var box := BoxShape3D.new()
	var bw := (bmax.x - bmin.x) * 0.94
	if kind == "two":
		bw = 0.55                                 # handlebars are wide, the body is not: keeps the box off the ground when leaning
	var bl := (bmax.z - bmin.z) * 0.96
	var y0 := 0.34
	var y1 := minf(bmax.y, 1.55) if model["glb"] in ["ape", "tuk", "koko"] else bmax.y * 0.94
	box.size = Vector3(bw, y1 - y0, bl)
	_body_shape = CollisionShape3D.new()
	_body_shape.shape = box
	_body_shape.position = Vector3(0, (y0 + y1) * 0.5, (bmin.z + bmax.z) * 0.5)
	add_child(_body_shape)
	var h := y1 - y0
	inertia = Vector3(mass_kg / 12.0 * (h * h + bl * bl), mass_kg / 12.0 * (bw * bw + bl * bl), mass_kg / 12.0 * (bw * bw + h * h)) * 1.1

	# ---- visual (top level so we can render-interpolate it between physics ticks)
	visual = VehicleVisual.new()
	visual.top_level = true
	add_child(visual)
	visual.build(model["glb"], tint, driver)
	_prev_xf = global_transform
	_curr_xf = global_transform


# ------------------------------------------------------------------------------------------------------
## Manual:  +1 = shift up, -1 = shift down (clamped to 1..5).  Called by the touch buttons / keyboard.
func shift(dir: int) -> void:
	if controls.reverse:
		return
	auto_gear = false
	controls.auto_gear = false
	_set_gear(clampi(gear + dir, 1, GEAR_COUNT), SHIFT_TIME_MANUAL)


func _set_gear(g: int, cut: float) -> void:
	if g == gear:
		return
	gear = g
	shift_cut = cut
	gear_changed.emit(gear)


func _update_gearbox(dt: float, fwd_speed: float, thr: float) -> void:
	shift_cut = maxf(shift_cut - dt, 0.0)
	if controls.shift_up:
		controls.shift_up = false
		shift(1)
	if controls.shift_down:
		controls.shift_down = false
		shift(-1)
	if controls.auto_gear != auto_gear and not controls.reverse:
		auto_gear = controls.auto_gear
	if controls.reverse:
		if gear != -1:
			_gear_prev = maxi(gear, 1)
			gear = -1
			gear_changed.emit(gear)
		return
	if gear < 0:
		_set_gear(1, 0.0)
	if not auto_gear:
		return
	# automatic: shift up near the gear's limit, down when the speed falls well below the lower gear's limit
	var v := maxf(fwd_speed, 0.0)
	var vmax: float = top_speed * float(GEAR_SPEED[gear])
	if shift_cut > 0.0:
		return
	if gear < GEAR_COUNT and v > vmax * (0.90 if thr > 0.3 else 0.97):
		_set_gear(gear + 1, SHIFT_TIME_AUTO)
	elif gear > 1 and v < top_speed * float(GEAR_SPEED[gear - 1]) * (0.62 if thr > 0.3 else 0.5):
		_set_gear(gear - 1, SHIFT_TIME_AUTO * 0.5)


func request_reset() -> void:
	_reset_request = true


func get_render_transform() -> Transform3D:
	return visual.global_transform if visual else global_transform


func get_heading_yaw() -> float:
	var f := -global_transform.basis.z
	return atan2(-f.x, -f.z)


func _physics_process(delta: float) -> void:
	if not is_inside_tree():
		return
	_prev_xf = _curr_xf
	_curr_xf = global_transform
	_update_visual_wheels(delta, false)


func _process(_delta: float) -> void:
	if visual == null:
		return
	var f := Engine.get_physics_interpolation_fraction()
	visual.global_transform = _prev_xf.interpolate_with(_curr_xf, f)


func _update_visual_wheels(delta: float, _force: bool) -> void:
	if visual == null:
		return
	for i in wheels.size():
		var w := wheels[i]
		w.spin -= forward_speed / maxf(w.radius, 0.05) * delta
		w.spin = wrapf(w.spin, -TAU, TAU)
		visual.set_wheel(i, UPPER_TRAVEL - w.length, steer_angle if w.steered else 0.0, w.spin)


# ------------------------------------------------------------------------------------------------------
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt := state.step
	if _reset_request:
		_reset_request = false
		var yaw := get_heading_yaw()
		state.transform = Transform3D(Basis(Vector3.UP, yaw), state.transform.origin + Vector3(0, 1.0, 0))
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		_last_v = Vector3.ZERO
		flipped_time = 0.0
		return

	var xf := state.transform
	var b := xf.basis
	var up := b.y
	var fwd := -b.z
	var com_rel := b * center_of_mass
	var com_w := xf.origin + com_rel
	var v := state.linear_velocity
	var w_ang := state.angular_velocity
	var space := state.get_space_state()

	# ---- impacts (sudden velocity change that our own forces can't explain)
	var dv := (v - _last_v)
	dv.y = 0.0
	if dv.length() > 3.2 and _last_v.length() > 2.0:
		impact.emit(dv.length())

	forward_speed = v.dot(fwd)
	speed_kmh = absf(forward_speed) * 3.6
	var abs_fwd := absf(forward_speed)

	# ---- inputs
	var steer_in := clampf(controls.steer, -1.0, 1.0)
	var thr_target := clampf(controls.throttle, 0.0, 1.0)
	var brk := clampf(controls.brake, 0.0, 1.0)
	throttle_eff = move_toward(throttle_eff, thr_target, dt * (4.5 if thr_target > throttle_eff else 9.0))

	# speed sensitive steering: full lock when crawling, gentle when fast (keeps the 3-wheeler stable)
	var sr := abs_fwd / steer_speed_ref
	var lock := steer_lock / (1.0 + sr * sr)
	var steer_target := -steer_in * lock        # + angle = turn left (right-handed rotation about +Y)
	_steer_cur = move_toward(_steer_cur, steer_target, dt * deg_to_rad(240.0))
	steer_angle = _steer_cur

	# ---- gearbox + longitudinal request (vehicle level)
	_update_gearbox(dt, forward_speed, thr_target)
	var engine_force_total := 0.0
	var gear_vmax: float = top_speed * float(GEAR_SPEED[clampi(absi(gear), 1, GEAR_COUNT)])
	if gear < 0:
		if forward_speed < 2.0 and throttle_eff > 0.0:
			var rr := clampf(1.0 - maxf(-forward_speed, 0.0) / reverse_top, 0.0, 1.0)
			engine_force_total = -throttle_eff * mass_kg * engine_accel * 0.55 * rr
		gear_vmax = reverse_top
	else:
		var v_pos := maxf(forward_speed, 0.0)
		var ratio := clampf(v_pos / (gear_vmax * 1.02), 0.0, 1.0)
		# lugging: pulling away in a tall gear gives almost no torque
		var lug := clampf(v_pos / (gear_vmax * 0.2), 0.22, 1.0)
		if throttle_eff > 0.0 and shift_cut <= 0.0:
			engine_force_total = throttle_eff * mass_kg * engine_accel * float(GEAR_TORQUE[gear]) * lug * (1.0 - pow(ratio, 2.4))
		# above the gear's top speed (downshift at speed): the limiter cuts the power and the engine brakes
		if v_pos > gear_vmax * 1.02:
			engine_force_total = -minf((v_pos - gear_vmax) * 0.9, 4.5) * mass_kg
	over_rev = (not auto_gear) and gear > 0 and gear < GEAR_COUNT and maxf(forward_speed, 0.0) > gear_vmax * 0.93 and throttle_eff > 0.2
	# rpm: idle .18 -> redline 1.0 inside the current gear
	var rpm_target := 0.18 + 0.82 * clampf(absf(forward_speed) / maxf(gear_vmax, 0.5), 0.0, 1.0)
	if shift_cut > 0.0:
		rpm_target = maxf(0.18, rpm_target - 0.22)
	rpm_target = clampf(rpm_target + throttle_eff * 0.10 * (1.0 - rpm_target), 0.0, 1.0)
	rpm_norm = lerpf(rpm_norm, rpm_target, minf(1.0, dt * 8.0))

	grounded_wheels = 0
	var max_skid := 0.0
	var total_load := 0.0

	for w in wheels:
		var hard := xf * (w.pos + Vector3(0, UPPER_TRAVEL, 0))
		var ray_len := UPPER_TRAVEL + LOWER_TRAVEL + w.radius
		var q := PhysicsRayQueryParameters3D.create(hard, hard - up * ray_len, WORLD_MASK, [get_rid()])
		var hit := space.intersect_ray(q)
		w.prev_length = w.length
		if hit.is_empty():
			w.grounded = false
			w.length = minf(w.length + dt * 1.2, UPPER_TRAVEL + LOWER_TRAVEL)
			w.load_n = 0.0
			continue
		var dist: float = hard.distance_to(hit.position)
		w.length = clampf(dist - w.radius, 0.0, UPPER_TRAVEL + LOWER_TRAVEL)
		w.grounded = true
		w.contact = hit.position
		var n: Vector3 = hit.normal
		w.surface_grip = 1.0
		var col = hit.get("collider")
		if col != null and col is Node and (col as Node).has_meta("grip"):
			w.surface_grip = (col as Node).get_meta("grip")
		grounded_wheels += 1

		# ---- suspension
		var rest_len := UPPER_TRAVEL + STATIC_SAG
		var comp_speed := clampf((w.prev_length - w.length) / dt, -4.0, 4.0)
		var f_s := maxf(w.k * (rest_len - w.length) + w.c * comp_speed, 0.0)
		if w.length <= 0.001:
			f_s += w.k * 4.0 * 0.02          # bump stop
		w.load_n = f_s * clampf(up.dot(n), 0.0, 1.0)
		total_load += w.load_n
		state.apply_force(up * f_s, w.contact - xf.origin)

		# ---- tyre forces in the ground plane
		var fdir := fwd
		if w.steered:
			fdir = fwd.rotated(up, steer_angle)
		fdir = (fdir - n * fdir.dot(n)).normalized()
		var sdir := fdir.cross(n).normalized()          # right
		var vp := v + w_ang.cross(w.contact - com_w)
		var v_long := vp.dot(fdir)
		var v_lat := vp.dot(sdir)
		var m_i := mass_kg * w.share
		var mu := (grip_front if w.steered else grip_rear) * w.surface_grip
		var fmax := mu * w.load_n

		# longitudinal
		var fx := 0.0
		if w.driven:
			fx += engine_force_total * w.share / maxf(rear_share(), 0.01)
		# rolling resistance + engine braking
		var coast := (0.18 + 0.012 * absf(v_long)) * m_i
		fx -= clampf(v_long * 4.0, -1.0, 1.0) * coast
		# brakes (all wheels, proportional to carried weight)
		if brk > 0.0:
			var fb := brk * brake_decel * m_i
			fb = minf(fb, absf(v_long) * m_i / dt * 0.95)
			fx -= signf(v_long) * fb
		# parking hold: don't creep on slopes when nothing is pressed
		if thr_target < 0.02 and brk < 0.02 and absf(v_long) < 0.6:
			fx -= clampf(v_long * m_i / dt * 0.5, -fmax * 0.6, fmax * 0.6)

		# lateral: slip-angle curve (peak ~8 degrees, falls off when sliding), never over-corrects
		var alpha := atan2(v_lat, maxf(absf(v_long), 1.6))
		var curve := sin(1.5 * atan(11.0 * alpha))
		var fy := -curve * fmax
		var fy_cancel := m_i * absf(v_lat) / dt * 0.9
		fy = clampf(fy, -fy_cancel, fy_cancel)

		# friction circle
		var fl := Vector2(fx, fy).length()
		if fl > fmax and fl > 0.0:
			var s := fmax / fl
			fx *= s
			fy *= s
		w.slip_lat = absf(alpha) if absf(v_lat) > 0.5 else 0.0
		w.dbg_alpha = alpha
		w.dbg_fy = fy
		w.dbg_fx = fx
		if fl >= fmax * 0.98 and fmax > 1.0 and (absf(v_lat) > 1.2 or absf(fx) > fmax * 0.9):
			max_skid = maxf(max_skid, clampf(maxf(absf(v_lat) / 4.0, 0.4 if absf(fx) > fmax * 0.9 else 0.0), 0.0, 1.0))

		var force := fdir * fx + sdir * fy
		# apply near COM height so the narrow vehicle leans instead of tipping
		var app := w.contact + up * ((com_w - w.contact).dot(up) * roll_hack)
		state.apply_force(force, app - xf.origin)

	skid = move_toward(skid, max_skid, dt * 6.0)

	# ---- aerodynamic drag
	var spd := v.length()
	if spd > 0.1:
		state.apply_central_force(-v * spd * 0.30 * (mass_kg / 420.0) ** 0.7)

	# ---- two-wheelers: lean into corners, stay upright when standing still
	if kind == "two":
		if grounded_wheels >= 1:
			_balance_two_wheeler(state, b, fwd, w_ang, abs_fwd)
	# ---- anti-roll assist: gently pushes the body back upright once it leans a lot
	elif grounded_wheels >= 2:
		var roll_err := up.cross(Vector3.UP).dot(fwd)
		var pitch_err := up.cross(Vector3.UP).dot(b.x)
		var lean := absf(roll_err)
		if lean > 0.28:
			state.apply_torque(fwd * roll_err * mass_kg * GRAVITY * 0.45 * (lean - 0.28) * 3.0)
		state.apply_torque(b.x * pitch_err * mass_kg * GRAVITY * 0.08)

	# ---- flipped over for a while -> auto recover
	if up.y < 0.25 and spd < 2.5:
		flipped_time += dt
		if flipped_time > 3.0:
			_reset_request = true
	else:
		flipped_time = 0.0

	_last_v = v + state.total_gravity * dt


## Arcade motorcycle balance: a damped spring drives the roll angle towards the lean a real rider would use
## for the current steering angle and speed (lean = atan(lateral acceleration / g)), and cancels the gravity
## torque that would otherwise tip a standing bike over.  Steering itself still comes from the front tyre.
func _balance_two_wheeler(state: PhysicsDirectBodyState3D, b: Basis, fwd: Vector3, w_ang: Vector3, spd: float) -> void:
	lean_angle = asin(clampf(-b.x.y, -1.0, 1.0))                  # + = right
	var a_lat := spd * spd * tan(steer_angle) / wheelbase         # + = turning left
	var a_max := grip_front * GRAVITY * 0.9
	a_lat = clampf(a_lat, -a_max, a_max)
	var target := clampf(-atan(a_lat / GRAVITY), -lean_max, lean_max)
	var roll_rate := w_ang.dot(fwd)                               # + = rolling to the right
	var wn := 13.0                                                # rad/s: how fast the bike follows the lean target
	var torque := inertia.z * (wn * wn * (target - lean_angle) - 2.0 * 0.85 * wn * roll_rate)
	torque -= mass_kg * GRAVITY * com_height * sin(lean_angle)
	state.apply_torque(fwd * torque)


func rear_share() -> float:
	var s := 0.0
	for w in wheels:
		if w.driven:
			s += w.share
	return s
