extends SceneTree
## godot --headless --fixed-fps 60 --path . --script res://tests/gear_test.gd -- sedan
## Auto box must reach the top speed through all gears; manual box must stay limited until the driver shifts.
var veh: ArcadeVehicle
var f := 0
var mode := 0
func _initialize() -> void:
	var g := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = Vector3(4000, 2, 4000); cs.shape = bs; cs.position = Vector3(0, -1, 0)
	g.add_child(cs); root.add_child(g)
	_spawn(true)
func _spawn(auto: bool) -> void:
	if veh: veh.queue_free()
	veh = ArcadeVehicle.new()
	root.add_child(veh)
	var id := "sedan"
	if OS.get_cmdline_user_args().size() > 0: id = OS.get_cmdline_user_args()[0]
	veh.controls.auto_gear = auto
	veh.setup(VehicleDefs.model_by_id(id), VehicleDefs.DRIVERS[0], Color.WHITE)
	veh.global_position = Vector3(0, 0.35, 0)
	f = 0
func _physics_process(_d: float) -> bool:
	f += 1
	if f < 60: return false
	veh.controls.throttle = 1.0
	if mode == 1 and f % 120 == 0 and veh.gear < 5:
		veh.controls.shift_up = true       # manual driver shifts up every 2 s
	if f % 120 == 0:
		print("%s t=%4.1fs gear=%d rpm=%.2f v=%5.1f km/h top=%.0f" % ["AUTO" if mode == 0 else "MANUAL", (f - 60) / 60.0, veh.gear, veh.rpm_norm, veh.speed_kmh, veh.top_speed * 3.6])
	if f > 1260:
		mode += 1
		if mode == 2: return true
		_spawn(false)
	return false
