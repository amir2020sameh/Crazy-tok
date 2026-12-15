extends SceneTree
## Two-wheeler lean direction check:  godot --headless --fixed-fps 60 --path . --script res://tests/lean_dir_test.gd -- moto
## Steers right then left at 12 m/s and prints yaw rate + lean angle (+ = leaning right). A correct bike
## leans the SAME way it turns: right turn -> lean > 0 and yaw rate < 0 (Godot yaw is + to the left).
var veh: ArcadeVehicle
var f := 0
func _initialize() -> void:
	var g := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4000, 2, 4000)
	cs.shape = bs
	cs.position = Vector3(0, -1, 0)
	g.add_child(cs)
	root.add_child(g)
	var args := OS.get_cmdline_user_args()
	veh = ArcadeVehicle.new()
	root.add_child(veh)
	veh.setup(VehicleDefs.model_by_id(args[0] if args.size() > 0 else "moto"), VehicleDefs.DRIVERS[0], Color.RED)
	veh.global_position = Vector3(0, 0.35, 0)
func _physics_process(_d: float) -> bool:
	f += 1
	if f < 90:
		return false
	if f == 90:
		veh.linear_velocity = -veh.global_transform.basis.z * 12.0
	veh.controls.throttle = 0.4
	veh.controls.steer = 0.7 if f < 300 else -0.7
	if f % 60 == 0 and f > 90:
		print("t=%.1f steer=%+.1f  yawrate=%+.2f  lean_deg=%+.1f  speed=%.1f up.y=%.2f" % [(f - 90) / 60.0, veh.controls.steer, veh.angular_velocity.y, rad_to_deg(veh.lean_angle), veh.speed_kmh / 3.6, veh.global_transform.basis.y.y])
	return f > 520
