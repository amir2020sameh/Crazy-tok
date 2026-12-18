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
	var spots := [
		["p_station", Vector3(1372, 0.6, 6.7), -PI/2], ["p_town", Vector3(1060, 0.6, 6.7), -PI/2], ["p_cross", Vector3(1112, 0.6, 60), PI],
		["p_cairo", Vector3(200, 0.6, 6.7), -PI/2], ["p_sharm", Vector3(1334, 0.6, 640), PI], ["p_high", Vector3(800, 0.6, 6.7), -PI/2]]
	var k := f / 400
	if k < spots.size():
		var sp = spots[k]
		if f % 400 == 1:
			main.vehicle.global_position = sp[1]
			main.vehicle.global_rotation = Vector3(0, sp[2], 0)
		main.vehicle.linear_velocity = Vector3.ZERO
		if f % 400 == 395:
			_save(sp[0])
		return false
	return true
