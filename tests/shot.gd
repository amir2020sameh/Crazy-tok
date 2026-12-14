extends SceneTree
## Renders the real game headlessly (needs a display, e.g. xvfb) and saves screenshots to /tmp/shots.
##   xvfb-run -a godot --rendering-driver opengl3 --path . --script res://tests/shot.gd
var main: Node
var frames := 0
var t_ready := -1
var shots := []
var stage := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _save(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("/tmp/shots/%s.png" % name)
	print("saved ", name, " ", img.get_size())

func _process(_dt: float) -> bool:
	frames += 1
	if not main.ready_to_drive:
		return false
	if t_ready < 0:
		t_ready = frames
		print("ready after %d frames" % frames)
	var f := frames - t_ready
	var cam: ChaseCamera = main.cam
	if f == 20:
		_save("01_start")
		var rs := RenderingServer
		print("RENDER STATS (city view): draw_calls=%d  primitives=%d  objects=%d" % [
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
		print("nodes in tree: ", main.get_tree().get_node_count(), "  static mem MB: ", OS.get_static_memory_usage() / 1048576.0)
	if f == 21:
		main.touch._pressed["gas"] = true
	if f == 140:
		_save("02_driving")
		print("speed kmh ", main.vehicle.speed_kmh, " pos ", main.vehicle.global_position)
	if f == 141:
		main.touch._pressed["gas"] = false
		cam.target = null
		cam.global_position = Vector3(-60, 55, 120)
		cam.look_at(Vector3(0, 5, 0), Vector3.UP)
	if f == 150:
		_save("03_aerial")
	if f == 151:
		cam.global_position = Vector3(26, 5, 20)
		cam.look_at(Vector3(0, 6, 0), Vector3.UP)
	if f == 160:
		_save("04_roundabout")
	if f == 161:
		cam.global_position = Vector3(0, 40, -60)
		cam.look_at(Vector3(900, 40, -1900), Vector3.UP)
	if f == 170:
		_save("04b_hills")
	if f == 161:
		main.night_on = true
		main.atmo.set_night(true)
		main.vehicle.visual.set_headlights(true)
		cam.target = main.vehicle
		cam.snap()
	if f == 200:
		_save("05_night")
		quit()
		return true
	return false
