extends SceneTree
## Headless driving-physics regression test.
##   godot --headless --fixed-fps 60 --path . --script res://tests/physics_test.gd
## Prints acceleration / braking / turning numbers for the Stage 1 tuk-tuks so tuning changes are measurable.

var veh: ArcadeVehicle
var ground: StaticBody3D
var scen_i := 0
var frame := 0
var settle := 120
var rows := []
var model_id := "ape"
var cur_out := ""
var max_roll := 0.0
var min_up := 1.0
var start_pos := Vector3.ZERO
var samples := {}

var scenarios := [
	{"name": "settle", "dur": 60},
	{"name": "accel_straight", "dur": 900, "thr": 1.0, "report": [180, 360, 540, 900]},
	{"name": "brake_from_top", "pre_speed": 22.0, "dur": 240, "brake": 1.0, "report": [60, 120, 180, 240]},
	{"name": "circle_full_lock_slow", "pre_speed": 5.0, "dur": 300, "thr": 0.35, "steer": 1.0, "report": [150, 300]},
	{"name": "circle_full_lock_fast", "pre_speed": 20.0, "dur": 300, "thr": 1.0, "steer": 1.0, "report": [60, 150, 300]},
	{"name": "half_lock_fast", "pre_speed": 18.0, "dur": 240, "thr": 0.6, "steer": 0.5, "report": [120, 240]},
	{"name": "uturn_crawl", "pre_speed": 3.0, "dur": 240, "thr": 0.25, "steer": 1.0, "report": [120, 240]},
	{"name": "reverse", "dur": 360, "thr": 1.0, "rev": true, "report": [120, 240, 360]},
	{"name": "slalom_15ms", "pre_speed": 15.0, "dur": 420, "thr": 0.5, "slalom": true, "report": [210, 420]},
]
var s: Dictionary
var phase_frame := 0
var in_settle := true


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		model_id = args[0]
	ground = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4000, 2, 4000)
	cs.shape = bs
	cs.position = Vector3(0, -1, 0)
	ground.add_child(cs)
	root.add_child(ground)
	_start_scenario()


func _start_scenario() -> void:
	if veh:
		veh.queue_free()
	s = scenarios[scen_i]
	veh = ArcadeVehicle.new()
	root.add_child(veh)
	veh.setup(VehicleDefs.model_by_id(model_id), VehicleDefs.DRIVERS[0], Color(1, 0.76, 0.03))
	veh.global_position = Vector3(0, 0.35, 0)
	phase_frame = 0
	in_settle = true
	max_roll = 0.0
	min_up = 1.0
	print("\n== %s [%s]" % [s["name"], model_id])


func _physics_process(_dt: float) -> bool:
	phase_frame += 1
	var ctl := veh.controls
	if in_settle:
		ctl.throttle = 0.0
		ctl.brake = 0.0
		if phase_frame == settle:
			in_settle = false
			phase_frame = 0
			start_pos = veh.global_position
			if s.has("pre_speed"):
				veh.linear_velocity = -veh.global_transform.basis.z * s["pre_speed"]
			if s["name"] == "settle":
				var comp := []
				for w in veh.wheels:
					comp.append(snappedf(ArcadeVehicle.UPPER_TRAVEL - w.length, 0.001))
				print("  rest height y=%.3f  wheel travel offsets=%s  grounded=%d" % [veh.global_position.y, str(comp), veh.grounded_wheels])
		return false
	var steer: float = s.get("steer", 0.0)
	if s.get("slalom", false):
		steer = sin(phase_frame / 60.0 * TAU / 3.0)
	ctl.steer = steer
	ctl.throttle = s.get("thr", 0.0)
	ctl.brake = s.get("brake", 0.0)
	ctl.reverse = s.get("rev", false)
	var up := veh.global_transform.basis.y
	min_up = minf(min_up, up.y)
	var roll := rad_to_deg(asin(clampf(up.cross(Vector3.UP).dot(-veh.global_transform.basis.z), -1, 1)))
	max_roll = maxf(max_roll, absf(roll))
	if s.has("report") and phase_frame in s["report"]:
		var v := veh.linear_velocity
		var yaw_rate := veh.angular_velocity.y
		var radius := (Vector2(v.x, v.z).length() / absf(yaw_rate)) if absf(yaw_rate) > 0.01 else INF
		var dbg := ""
		for w in veh.wheels:
			dbg += " [%s a=%.3f fy=%.0f fx=%.0f N=%.0f]" % ["F" if w.steered else "R", w.dbg_alpha, w.dbg_fy, w.dbg_fx, w.load_n]
		print("    steer_angle=%.2f deg%s" % [rad_to_deg(veh.steer_angle), dbg])
		print("  t=%4.1fs  v=%5.1f m/s (%5.1f km/h)  fwd=%5.1f  yawrate=%5.2f  radius=%6.1f m  roll_now=%5.1f  max_roll=%5.1f  skid=%.2f  dist=%.1f  grounded=%d  up.y=%.2f" % [
			phase_frame / 60.0, Vector2(v.x, v.z).length(), Vector2(v.x, v.z).length() * 3.6, veh.forward_speed, yaw_rate, radius, roll, max_roll, veh.skid,
			(veh.global_position - start_pos).length(), veh.grounded_wheels, up.y])
	if phase_frame >= s.get("dur", 60):
		scen_i += 1
		if scen_i >= scenarios.size():
			quit()
			return true
		_start_scenario()
	return false
