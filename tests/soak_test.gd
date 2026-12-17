extends SceneTree
## Long headless drive: prints object/node/resource/memory counters every 20 game-seconds to spot leaks or runaway growth.
## godot --headless --fixed-fps 60 --path . --script res://tests/soak_test.gd -- sedan 600
var main: Node
var frames := 0
var t0 := -1
var secs := 600
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 1: secs = int(a[1])
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_dt: float) -> bool:
	frames += 1
	if frames == 5:
		var a := OS.get_cmdline_user_args()
		SaveData.data["vehicle"] = a[0] if a.size() > 0 else "sedan"
		main._on_play()
	if not main.ready_to_drive:
		return false
	if t0 < 0: t0 = frames
	var f := frames - t0
	var v: ArcadeVehicle = main.vehicle
	main.touch.auto_on = true
	var kd := Input.is_action_pressed("accelerate")
	if v.speed_kmh < 40.0 and not kd:
		Input.action_press("accelerate")
	elif v.speed_kmh >= 45.0 and kd:
		Input.action_release("accelerate")
	Input.action_press("steer_right" if sin(f * 0.004) > 0.35 else "steer_left", 0.0) if false else null
	if f % 1200 == 0:
		print("t=%4ds obj=%d nodes=%d res=%d mem=%.0fMB fuel=%.1f km/h=%.0f pos=(%.0f,%.0f)" % [f / 60, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, main.vehicle.get("fuel") if main.vehicle.get("fuel") != null else -1.0, v.speed_kmh, v.global_position.x, v.global_position.z])
	if f > secs * 60: return true
	return false
