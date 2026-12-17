extends SceneTree
## xvfb-run -a godot --rendering-driver opengl3 --path . --script res://tests/shot_final.gd -- pickup
var main: Node
var frames := 0
var t_ready := -1
var started := false
func _initialize() -> void:
	seed(5)
	DirAccess.make_dir_recursive_absolute("/tmp/shots3")
	root.size = Vector2i(1280, 720)
	SaveData.load_all()
	var a := OS.get_cmdline_user_args()
	SaveData.data["vehicle"] = a[0] if a.size() > 0 else "sedan"
	SaveData.data["settings"]["start_time"] = 1
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _save(nm: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/shots3/%s.png" % nm)
	print("saved ", nm)
func _process(_dt: float) -> bool:
	frames += 1
	if frames == 5 and not started:
		started = true
		var a := OS.get_cmdline_user_args()
		SaveData.data["vehicle"] = a[0] if a.size() > 0 else "sedan"
		main._on_play()
	if not main.ready_to_drive:
		return false
	if t_ready < 0:
		t_ready = frames
	var f := frames - t_ready
	var cam: ChaseCamera = main.cam
	if f == 2:
		main.vehicle.controls.auto_gear = true
	if f == 240:
		_save("a_follow")
	if f == 241:
		main.vehicle.global_position = Vector3(160, 1.0, 4.0)
		main.vehicle.global_rotation = Vector3(0, -PI / 2, 0)
		main.vehicle.linear_velocity = Vector3.ZERO
		main.vehicle.controls.throttle = 0.0
	if f == 270:
		_save("b_highway")
		main.vehicle.controls.throttle = 1.0
	if f == 271:
		cam.global_position = Vector3(88, 2.6, 41)
		cam.look_at(Vector3(88, 2.0, 120), Vector3.UP)
	if f == 300:
		_save("c_avenue")
		return true
	return false
