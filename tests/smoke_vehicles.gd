extends SceneTree
## Full-game smoke test: loads the real main scene, then for every selectable vehicle respawns it at the spawn point
## and drives 5 s (full throttle, gentle weave) through the real input actions.  Prints max speed / distance / worst tilt.
##   godot --headless --fixed-fps 60 --path . --script res://tests/smoke_vehicles.gd
var main: Node
var f := 0
var idx := 0
var max_v := 0.0
var min_up := 1.0
var start := Vector3.ZERO
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _begin() -> void:
	main.model_index = idx
	SaveData.data["vehicle"] = VehicleDefs.stage1_models()[idx]["id"]
	main._spawn_vehicle(Transform3D(Basis(Vector3.UP, main.city.spawn_yaw), main.city.spawn_point))
	f = 0
	max_v = 0.0
	min_up = 1.0
	start = main.vehicle.global_position
func _physics_process(_d: float) -> bool:
	if not main._world_started and main.menu != null:
		main._on_play()                                   # the start menu comes first now
	if not main.ready_to_drive:
		return false
	if main.vehicle == null or f == 0 and idx == 0 and start == Vector3.ZERO:
		_begin()
	f += 1
	var v: ArcadeVehicle = main.vehicle
	Input.action_press("accelerate")
	var w := sin(f * 0.05)
	if w > 0.4:
		Input.action_press("steer_right")
		Input.action_release("steer_left")
	elif w < -0.4:
		Input.action_press("steer_left")
		Input.action_release("steer_right")
	else:
		Input.action_release("steer_left")
		Input.action_release("steer_right")
	max_v = maxf(max_v, v.speed_kmh)
	min_up = minf(min_up, v.global_transform.basis.y.y)
	if f == 300:
		print("%-9s kind=%-5s max=%5.1f km/h  dist=%5.1f m  min up.y=%.2f" % [v.model["glb"], v.kind, max_v, v.global_position.distance_to(start), min_up])
		idx += 1
		if idx >= VehicleDefs.stage1_models().size():
			print("SMOKE DONE: %d vehicles" % idx)
			return true
		_begin()
	return false
